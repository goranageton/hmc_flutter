import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gamepads/gamepads.dart';
import 'package:hmc_flutter/game/hmc_game.dart';
import 'package:hmc_flutter/models/game_models.dart';
import 'package:hmc_flutter/services/gamepad_service.dart';
import 'package:hmc_flutter/services/highscore_service.dart';
import 'package:hmc_flutter/widgets/game_hud.dart';
import 'package:hmc_flutter/widgets/overlays.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('HMC defines all 6 medical devices with correct portal rules', () {
    expect(deviceList.length, 6);
    expect(deviceMap[DeviceType.evondos]!.requiresPortalUnlink, isTrue);
    expect(deviceMap[DeviceType.dosell]!.requiresPortalUnlink, isTrue);
    expect(deviceMap[DeviceType.safetyAlarm]!.requiresPortalUnlink, isTrue);
    expect(deviceMap[DeviceType.camera]!.requiresPortalUnlink, isTrue);
    expect(deviceMap[DeviceType.bpMonitor]!.requiresPortalUnlink, isFalse);
    expect(deviceMap[DeviceType.scale]!.requiresPortalUnlink, isFalse);
  });

  test('Support calls and portal name groups match HMC specification', () {
    expect(supportCallCases.length, 3);
    for (final c in supportCallCases) {
      expect(c.options.length, 3);
      expect(c.options.where((o) => o.isCorrect).length, 1);
    }
    expect(portalNameGroups.length, 16);
    for (final group in portalNameGroups) {
      expect(group.length, greaterThanOrEqualTo(4));
    }
    expect(workBreaks.length, 3);
  });

  test('HighScoreService qualifies scores properly', () {
    expect(
      HighScoreService.isQualifyingScore(0, HighScoreService.defaultScores),
      isFalse,
    );
    expect(
      HighScoreService.isQualifyingScore(100, HighScoreService.defaultScores),
      isTrue,
    );
  });

  test('Tap-to-walk sets workstation target and cancels on joystick move', () {
    final game = HmcGame();
    game.phase = GamePhase.playing;

    // Tap on Rekondbänk -> snaps to reachable work zone spot
    game.handleBoardTap(rekondDrawRect.center);
    expect(game.tapMoveTarget, isNotNull);
    expect(
      game.stations[StationId.rekond]!.workZone.contains(game.tapMoveTarget!),
      isTrue,
    );

    // Moving virtual joystick cancels tap-to-walk immediately
    game.setVirtualMove(0.5, 0);
    expect(game.tapMoveTarget, isNull);
  });

  testWidgets('Overlays and GameHud fit without overflow on 800x360 landscape',
      (tester) async {
    tester.view.physicalSize = const Size(800, 360);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TitleOverlay(
            highScores: HighScoreService.defaultScores,
            shiftMode: ShiftMode.quick3Min,
            sfxEnabled: true,
            musicEnabled: true,
            onSelectShiftMode: (_) {},
            onStart: () {},
            onToggleSfx: () {},
            onToggleMusic: () {},
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameHud(
            hud: HudSnapshot.initial(),
            sfxEnabled: true,
            musicEnabled: true,
            touchControlsVisible: false,
            isMobile: true,
            onToggleSfx: () {},
            onToggleMusic: () {},
            onToggleTouchControls: () {},
            onPause: () {},
            onSkipBreak: () {},
            onAnswerPhone: () {},
            onDrinkCoffee: () {},
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.textContaining('WASD'), findsNothing);
  });

  test('ShiftMode quick3Min uses 3-minute shift, combo & energy/fatigue rules',
      () {
    final game = HmcGame();
    game.shiftMode = ShiftMode.quick3Min;
    game.startNewGame();
    expect(game.timeExact, quickShiftTimeSeconds);
    expect(game.energy, 100.0);
    expect(game.isTired, isFalse);

    // Drop energy below 25% -> critically tired
    game.energy = 20.0;
    expect(game.isTired, isTrue);

    // Request coffee -> walks to Fika table coffee spot
    game.requestCoffeeAction();
    expect(game.tapMoveTarget, coffeePotStandPos);

    expect(game.comboMultiplier, 1.0);
    game.comboStreak = 2;
    expect(game.comboMultiplier, 1.5);
    game.comboStreak = 4;
    expect(game.comboMultiplier, 2.0);
    game.comboStreak = 6;
    expect(game.comboMultiplier, 3.0);

    // Emergency stop helper routes player to E-stop pedestal
    game.requestEmergencyStopAction();
    expect(game.tapMoveTarget, const Offset(357, 244));

    // Conveyor belt runs at 0.1625x speed (+30% over 0.125x) with empty-belt safeguard
    expect(beltSpeedMultiplier, 0.1625);
    expect(emptyBeltMaxWaitSeconds, 3.0);
    expect(game.spawnTimer, closeTo(14.77, 0.01));
  });

  test('8BitDo Zero gamepad maps buttons and controls menus and shortcuts', () {
    expect(
      GamepadService.mapNormalizedButton(GamepadButton.a),
      HmcGamepadAction.workConfirm,
    );
    expect(
      GamepadService.mapNormalizedButton(GamepadButton.b),
      HmcGamepadAction.interactBack,
    );
    expect(
      GamepadService.mapNormalizedButton(GamepadButton.leftBumper),
      HmcGamepadAction.emergencyStop,
    );
    expect(
      GamepadService.mapNormalizedButton(GamepadButton.rightBumper),
      HmcGamepadAction.drinkCoffee,
    );
    // Raw Android Zero 1 fallback (KEYCODE_BUTTON_1..10) & Android Keyboard Mode (Start + R)
    expect(
      GamepadService.mapRawAndroidKey('KEYCODE_BUTTON_1'),
      HmcGamepadAction.workConfirm,
    );
    expect(
      GamepadService.mapRawAndroidKey('KEYCODE_BUTTON_10'),
      HmcGamepadAction.startPause,
    );
    expect(
      GamepadService.mapRawAndroidKey('KEYCODE_DPAD_RIGHT'),
      HmcGamepadAction.dpadRight,
    );
    expect(
      GamepadService.mapRawAndroidKey(
        'KEYCODE_C',
        includeMobileKeyboardMode: true,
      ),
      HmcGamepadAction.dpadUp,
    );
    expect(
      GamepadService.mapLogicalGamepadKey(
        LogicalKeyboardKey.keyC,
        includeMobileKeyboardMode: true,
      ),
      HmcGamepadAction.dpadUp,
    );
    expect(
      GamepadService.mapLogicalGamepadKey(
        LogicalKeyboardKey.keyO,
        includeMobileKeyboardMode: true,
      ),
      HmcGamepadAction.startPause,
    );
    expect(
      GamepadService.mapLogicalGamepadKey(
        LogicalKeyboardKey.keyC,
        includeMobileKeyboardMode: false,
      ),
      isNull,
    );

    final game = HmcGame();
    expect(game.gamepadActiveNotifier.value, isFalse);

    // Title menu: Select switches shift mode, Start begins the shift
    game.handleGamepadAction(HmcGamepadAction.selectMode, isDown: true);
    expect(game.gamepadActiveNotifier.value, isTrue);
    expect(game.shiftMode, ShiftMode.quick3Min);
    game.handleGamepadAction(HmcGamepadAction.startPause, isDown: true);
    expect(game.phase, GamePhase.playing);

    // In-game shortcuts: L -> Nödstopp, R -> Kaffe
    game.handleGamepadAction(HmcGamepadAction.emergencyStop, isDown: true);
    expect(game.tapMoveTarget, const Offset(357, 244));
    game.handleGamepadAction(HmcGamepadAction.drinkCoffee, isDown: true);
    expect(game.tapMoveTarget, coffeePotStandPos);

    // Pause menu navigation with D-pad + B resume
    game.handleGamepadAction(HmcGamepadAction.startPause, isDown: true);
    expect(game.phase, GamePhase.paused);
    expect(game.menuFocusNotifier.value, 0);
    game.handleGamepadAction(HmcGamepadAction.dpadDown, isDown: true);
    expect(game.menuFocusNotifier.value, 1);
    game.handleGamepadAction(HmcGamepadAction.interactBack, isDown: true);
    expect(game.phase, GamePhase.playing);

    // Analog stick deadzone (0.2) filters drift and rescales smoothly
    expect(GamepadService.applyDeadzone(0.1, -0.1), (0.0, 0.0));
    final (ax, ay) = GamepadService.applyDeadzone(0.6, 0.0);
    expect(ax, closeTo(0.5, 0.01));
    expect(ay, closeTo(0.0, 0.01));
    game.handleGamepadAnalogMove(ax, ay);
    expect(game.tapMoveTarget, isNull);
  });
}
