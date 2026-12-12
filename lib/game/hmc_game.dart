import 'dart:math';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/game_models.dart';
import '../services/gamepad_service.dart';
import '../services/highscore_service.dart';
import '../services/sound_service.dart';
import 'technician_sprites.dart';

// 960 x 540 Workshop Geometry matching HMC exactly
const Rect conveyorDrawRect = Rect.fromLTWH(10, 138, 320, 112);
const Rect beltRect = Rect.fromLTWH(16, 172, 304, 62);
const List<Offset> beltSlots = [
  Offset(96, 184),
  Offset(134, 184),
  Offset(172, 184),
  Offset(210, 184),
  Offset(248, 184),
];

const Rect estopRect = Rect.fromLTWH(340, 184, 34, 42);
const Rect estopZone = Rect.fromLTWH(304, 164, 104, 108);

const Rect rekondDrawRect = Rect.fromLTWH(546, 196, 176, 94);
const Rect packingDrawRect = Rect.fromLTWH(602, 334, 216, 116);
const Rect computerDrawRect = Rect.fromLTWH(148, 322, 224, 116);

const Rect phoneRect = Rect.fromLTWH(152, 334, 30, 28);
const Rect phoneClickRect = Rect.fromLTWH(136, 302, 68, 74);
const Rect phoneZone = Rect.fromLTWH(108, 296, 134, 168);

const Rect shelfVisualRect = Rect.fromLTWH(762, 44, 192, 184);
const Rect shelfClickRect = Rect.fromLTWH(754, 16, 206, 220);
const Rect shelfZone = Rect.fromLTWH(718, 174, 242, 114);

const Offset wallClockCenter = Offset(480, 43);
const double wallClockRadius = 15.5;

const Offset fikaSeat = Offset(408, 230);
const Rect coffeePotClickRect = Rect.fromLTWH(462, 148, 72, 62);
const Offset coffeePotStandPos = Offset(408, 256);
const double breakClockMultiplier = 4.5;

const double playerRadius = 15.0;
const double playerSpeed = 248.0;
const double pickupRange = 96.0;
const double beltSpeedMultiplier = 0.1625; // +30% over 0.125x (16.25% of original speed)
const double emptyBeltMaxWaitSeconds = 3.0; // Max wait when belt is completely empty

const double rekondDuration = 1.9;
const double packingDuration = 2.1;
const double computerDuration = 1.55;

const List<Rect> bgPropSolids = [
  Rect.fromLTWH(422, 184, 120, 64),
  Rect.fromLTWH(8, 292, 112, 120),
  Rect.fromLTWH(8, 444, 68, 90),
  Rect.fromLTWH(108, 444, 78, 90),
  Rect.fromLTWH(204, 446, 80, 88),
  Rect.fromLTWH(396, 448, 168, 88),
  Rect.fromLTWH(576, 472, 48, 62),
  Rect.fromLTWH(716, 174, 36, 38),
  Rect.fromLTWH(762, 170, 194, 52),
  Rect.fromLTWH(774, 266, 86, 52),
  Rect.fromLTWH(862, 218, 86, 96),
  Rect.fromLTWH(830, 344, 62, 78),
  Rect.fromLTWH(904, 332, 52, 112),
  Rect.fromLTWH(894, 454, 60, 82),
];

Map<StationId, Station> _createStations() => {
      StationId.rekond: Station(
        id: StationId.rekond,
        label: 'REKONDBÄNK',
        rect: const Rect.fromLTWH(550, 222, 168, 64),
        itemSpots: const [
          Offset(599, 226),
          Offset(634, 226),
          Offset(669, 226),
        ],
        workZone: const Rect.fromLTWH(534, 204, 192, 114),
        itemIds: [null, null, null],
      ),
      StationId.packing: Station(
        id: StationId.packing,
        label: 'PACKNINGSBÄNK',
        rect: const Rect.fromLTWH(608, 368, 204, 78),
        itemSpots: const [
          Offset(662, 380),
          Offset(710, 380),
          Offset(758, 380),
        ],
        workZone: const Rect.fromLTWH(580, 314, 252, 158),
        itemIds: [null, null, null],
      ),
      StationId.computer: Station(
        id: StationId.computer,
        label: 'DATORN',
        rect: const Rect.fromLTWH(156, 364, 208, 72),
        itemSpots: const [Offset(304, 372)],
        workZone: const Rect.fromLTWH(128, 304, 266, 158),
        itemIds: [null],
      ),
    };

class _ScheduledCall {
  _ScheduledCall({
    required this.triggerMin,
    required this.callDef,
  });

  final double triggerMin;
  final SupportCallDef callDef;
  bool triggered = false;
}

class _DrawableEntry {
  _DrawableEntry(this.sortY, this.draw);
  final double sortY;
  final void Function(Canvas) draw;
}

enum _TapActionKind {
  pickUpItem,
  dropAtStation,
  workAtStation,
  toggleEstop,
  interactShelf,
  grabCoffee,
}

class _PendingTapAction {
  const _PendingTapAction(this.kind, {this.itemId, this.stationId});

  final _TapActionKind kind;
  final int? itemId;
  final StationId? stationId;
}

class HmcGame extends FlameGame with KeyboardEvents {
  HmcGame()
      : super(
          camera: CameraComponent.withFixedResolution(
            width: worldW,
            height: worldH,
          ),
        );

  final Random _rng = Random();
  final SoundService _sound = SoundService.instance;
  late final GamepadService _gamepad = GamepadService(
    onAction: (action, isDown) => handleGamepadAction(action, isDown: isDown),
    onAnalogMove: handleGamepadAnalogMove,
  );

  final ValueNotifier<HudSnapshot> hudNotifier =
      ValueNotifier<HudSnapshot>(HudSnapshot.initial());
  final ValueNotifier<List<HighScoreEntry>> highScoresNotifier =
      ValueNotifier<List<HighScoreEntry>>(HighScoreService.defaultScores);
  final ValueNotifier<bool> sfxEnabledNotifier = ValueNotifier<bool>(true);
  final ValueNotifier<bool> musicEnabledNotifier = ValueNotifier<bool>(true);
  final ValueNotifier<bool> gamepadActiveNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<int> menuFocusNotifier = ValueNotifier<int>(0);

  // Loaded HD Images & Generated 16-bit Technician Sprites
  ui.Image? workshopBgImg;
  ui.Image? conveyorImg;
  ui.Image? rekondImg;
  ui.Image? packingImg;
  ui.Image? computerImg;
  ui.Image? packedParcelImg;
  final Map<DeviceType, ui.Image> deviceImgs = {};
  TechnicianSpriteSet? techSprites;

  // Game State
  GamePhase phase = GamePhase.titleMenu;
  double timeExact = initialTimeSeconds;
  int score = 0;
  int completedItems = 0;
  int completedOrders = 0;
  int beltPauseCount = 0;
  bool beltPaused = false;
  bool beltEmergencyStopped = false;
  double beltPauseElapsed = 0;
  int beltPauseWarnSecond = 0;
  double beltScroll = 0;
  double spawnTimer = 2.6;
  int nextItemId = 1;

  Map<StationId, Station> stations = _createStations();
  List<DeviceItem> items = [];
  PlayerState player = PlayerState();
  OrderQueue orderQueue = OrderQueue(
    items: [DeviceType.evondos, DeviceType.bpMonitor, DeviceType.scale],
  );

  // Effects
  final List<Particle> particles = List.generate(240, (_) => Particle());
  final List<FloatingText> floatingTexts = [];
  double shakeTime = 0;
  double shakeIntensity = 0;
  double hitstopTimer = 0;
  Color? screenFlashColor;
  double screenFlashAlpha = 0;
  TimeFlashKind timeFlash = TimeFlashKind.none;
  double timeFlashTimer = 0;
  double workSoundTimer = 0;
  double stepDustTimer = 0;
  double worldClock = 0;

  // Input State (Keyboard + Mobile Virtual Controls + Smart Touch + Gamepad)
  final Set<LogicalKeyboardKey> _keysHeld = {};
  double _virtualMoveX = 0;
  double _virtualMoveY = 0;
  bool _gpLeft = false;
  bool _gpRight = false;
  bool _gpUp = false;
  bool _gpDown = false;
  double _gpAnalogX = 0;
  double _gpAnalogY = 0;
  bool _spaceHeld = false;
  bool _touchWorkHeld = false;
  bool _spaceJustPressed = false;
  bool _interactJustPressed = false;
  Offset? tapMoveTarget;
  double _tapStuckTimer = 0;
  _PendingTapAction? _pendingTapAction;
  StationId? autoWorkStation;
  double turboTapTimer = 0;

  // Shift Mode, Verkstadsflyt (Combo), Energi, Kaffe-boost & Akut-utryckning
  ShiftMode shiftMode = ShiftMode.full10Min;
  int comboStreak = 0;
  double energy = 100.0;
  double coffeeDrinkTimer = 0.0;
  bool _coffeeSipHadEnergy = true;
  bool _warnedTired = false;
  double coffeeBoostLeft = 0;
  bool coffeePotReady = true;
  double _coffeeTrailTimer = 0;
  int _spawnsSinceUrgent = 0;

  bool get isTired => energy < criticalEnergyThreshold;
  bool get drinkingCoffee => coffeeDrinkTimer > 0;

  double get _energyDrainPerSecond =>
      shiftMode == ShiftMode.quick3Min ? (75.0 / 45.0) : (75.0 / 75.0);

  double get _shiftDuration =>
      shiftMode == ShiftMode.quick3Min ? quickShiftTimeSeconds : initialTimeSeconds;

  double get comboMultiplier {
    if (comboStreak >= 6) return 3.0;
    if (comboStreak >= 4) return 2.0;
    if (comboStreak >= 2) return 1.5;
    return 1.0;
  }

  void _hapticLight() {
    try {
      HapticFeedback.lightImpact();
    } catch (_) {}
  }

  void _hapticMedium() {
    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  void _hapticHeavy() {
    try {
      HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  // Interactive Overlays State
  bool portalOpen = false;
  String? portalWrongChoice;
  double portalErrorTimer = 0;

  bool shelfOpen = false;

  // Scheduled Fika / Lunch Breaks
  WorkBreakDef? activeBreak;
  String breakPhase = 'walking'; // 'walking' | 'sitting'
  double breakElapsedReal = 0;
  final Set<BreakId> completedBreaks = {};

  // Felrapporter & Support Telephone
  int incidentReports = 0;
  GameOverReason? gameOverReason;
  List<_ScheduledCall> _scheduledCalls = [];
  int _callsTriggeredCount = 0;
  bool phoneRinging = false;
  bool phoneDialogOpen = false;
  double phoneRingTimeLeft = 0;
  double phoneRingSoundTimer = 0;
  SupportCallState? activePhoneCall;

  String _lastHudHash = '';

  @override
  Color backgroundColor() => const Color(0xFF0D2240);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    camera.viewfinder.anchor = Anchor.topLeft;

    await _sound.init();
    highScoresNotifier.value = await HighScoreService.load();

    // Load HD images in parallel
    workshopBgImg = await images.load('workshop_bg.jpg');
    conveyorImg = await images.load('conveyor.png');
    rekondImg = await images.load('rekond.png');
    packingImg = await images.load('packing.png');
    computerImg = await images.load('computer.png');
    packedParcelImg = await images.load('packed_parcel.png');

    for (final def in deviceList) {
      deviceImgs[def.type] = await images.load(def.assetName);
    }

    techSprites = await TechnicianSpriteSet.generate();

    world.add(_WorkshopRendererComponent(this));
    _gamepad.start();
    _setupAttractScene();
    _emitHud(true);
  }

  @override
  void onRemove() {
    _gamepad.dispose();
    super.onRemove();
  }

  // --- Public Controls for Flutter Overlays & Mobile Touch ---

  void setVirtualMove(double dx, double dy) {
    _virtualMoveX = dx.clamp(-1.0, 1.0);
    _virtualMoveY = dy.clamp(-1.0, 1.0);
    if (_virtualMoveX.abs() > 0.08 || _virtualMoveY.abs() > 0.08) {
      cancelTapMove();
      autoWorkStation = null;
    }
  }

  void cancelTapMove() {
    tapMoveTarget = null;
    _tapStuckTimer = 0;
    _pendingTapAction = null;
  }

  Future<void> setShiftMode(ShiftMode mode) async {
    if (shiftMode == mode) return;
    _sound.playButtonClick();
    shiftMode = mode;
    if (phase == GamePhase.titleMenu) {
      timeExact = _shiftDuration;
    }
    highScoresNotifier.value = await HighScoreService.load(mode: shiftMode);
    _emitHud(true);
  }

  void requestEmergencyStopAction() {
    if (phase != GamePhase.playing ||
        portalOpen ||
        shelfOpen ||
        phoneDialogOpen ||
        activeBreak != null) {
      return;
    }
    autoWorkStation = null;
    coffeeDrinkTimer = 0;
    if (_isNearEmergencyStop()) {
      cancelTapMove();
      _toggleEmergencyStop();
    } else {
      tapMoveTarget = const Offset(357, 244);
      _tapStuckTimer = 0;
      _pendingTapAction = const _PendingTapAction(_TapActionKind.toggleEstop);
      _hapticLight();
    }
  }

  void requestCoffeeAction() {
    if (phase != GamePhase.playing ||
        portalOpen ||
        shelfOpen ||
        phoneDialogOpen ||
        activeBreak != null ||
        drinkingCoffee) {
      return;
    }
    autoWorkStation = null;
    final dist = sqrt(
      pow(player.x - coffeePotStandPos.dx, 2) +
          pow(player.y - coffeePotStandPos.dy, 2),
    );
    if (dist <= 80) {
      cancelTapMove();
      _startDrinkingCoffee();
    } else {
      tapMoveTarget = coffeePotStandPos;
      _tapStuckTimer = 0;
      _pendingTapAction = const _PendingTapAction(_TapActionKind.grabCoffee);
      _hapticLight();
    }
  }

  void triggerInteract() {
    if (phase != GamePhase.playing) return;
    if (portalOpen || shelfOpen || phoneDialogOpen || activeBreak != null) {
      return;
    }
    cancelTapMove();
    autoWorkStation = null;
    _interactJustPressed = true;
    _hapticLight();
  }

  void setTouchWorkHeld(bool held) {
    if (held && !_touchWorkHeld) {
      if (phase == GamePhase.playing &&
          activeBreak != null &&
          breakElapsedReal >= 0.6) {
        skipActiveBreak();
        return;
      }
      _spaceJustPressed = true;
    }
    _touchWorkHeld = held;
  }

  void toggleMusic() {
    final next = !musicEnabledNotifier.value;
    musicEnabledNotifier.value = next;
    _sound.setMusicEnabled(next);
  }

  void toggleSfx() {
    final next = !sfxEnabledNotifier.value;
    sfxEnabledNotifier.value = next;
    _sound.setSfxEnabled(next);
    if (next) _sound.playButtonClick();
  }

  Future<void> saveHighScore(String name) async {
    _sound.playButtonClick();
    final updated = await HighScoreService.save(
      name: name,
      score: score,
      completedItems: completedItems,
      completedOrders: completedOrders,
      mode: shiftMode,
    );
    highScoresNotifier.value = updated;
  }

  void startNewGame() {
    _sound.playButtonClick();
    phase = GamePhase.playing;
    timeExact = _shiftDuration;
    score = 0;
    completedItems = 0;
    completedOrders = 0;
    comboStreak = 0;
    energy = 100.0;
    coffeeDrinkTimer = 0.0;
    _warnedTired = false;
    coffeeBoostLeft = 0;
    coffeePotReady = true;
    _coffeeTrailTimer = 0;
    _spawnsSinceUrgent = 0;
    autoWorkStation = null;
    turboTapTimer = 0;
    beltPauseCount = 0;
    beltPaused = false;
    beltEmergencyStopped = false;
    beltPauseElapsed = 0;
    beltPauseWarnSecond = 0;
    spawnTimer =
        (shiftMode == ShiftMode.quick3Min ? 2.4 : 3.2) / beltSpeedMultiplier;
    nextItemId = 1;
    stations = _createStations();
    items = [];
    floatingTexts.clear();
    for (final p in particles) {
      p.active = false;
    }

    player = PlayerState();
    orderQueue = OrderQueue(items: _generateOrderList());

    timeFlash = TimeFlashKind.none;
    timeFlashTimer = 0;
    shakeTime = 0;
    shakeIntensity = 0;
    hitstopTimer = 0;
    screenFlashAlpha = 0;
    _keysHeld.clear();
    _virtualMoveX = 0;
    _virtualMoveY = 0;
    cancelTapMove();
    _spaceHeld = false;
    _touchWorkHeld = false;
    _spaceJustPressed = false;
    _interactJustPressed = false;
    portalOpen = false;
    portalWrongChoice = null;
    portalErrorTimer = 0;
    shelfOpen = false;
    activeBreak = null;
    breakPhase = 'walking';
    breakElapsedReal = 0;
    completedBreaks.clear();

    incidentReports = 0;
    gameOverReason = null;
    _callsTriggeredCount = 0;
    phoneRinging = false;
    phoneDialogOpen = false;
    phoneRingTimeLeft = 0;
    phoneRingSoundTimer = 0;
    activePhoneCall = null;
    _scheduleSupportCalls();

    _spawnDeviceAtBeltSlot(4, orderQueue.items[0]);
    _spawnDeviceAtBeltSlot(3, orderQueue.items[1]);

    _sound.startMusic();
    _emitHud(true);
  }

  void setPaused(bool paused) {
    if (phase != GamePhase.playing && phase != GamePhase.paused) return;
    phase = paused ? GamePhase.paused : GamePhase.playing;
    _keysHeld.clear();
    _virtualMoveX = 0;
    _virtualMoveY = 0;
    _clearGamepadDirections();
    cancelTapMove();
    _spaceHeld = false;
    _touchWorkHeld = false;
    _spaceJustPressed = false;
    _interactJustPressed = false;
    if (paused) {
      menuFocusNotifier.value = 0;
      _sound.stopMusic();
    } else {
      _sound.startMusic();
    }
    _emitHud(true);
  }

  void returnToTitle() {
    phase = GamePhase.titleMenu;
    _keysHeld.clear();
    _virtualMoveX = 0;
    _virtualMoveY = 0;
    _clearGamepadDirections();
    menuFocusNotifier.value = 0;
    cancelTapMove();
    _spaceHeld = false;
    _touchWorkHeld = false;
    _spaceJustPressed = false;
    _interactJustPressed = false;
    portalOpen = false;
    portalWrongChoice = null;
    portalErrorTimer = 0;
    shelfOpen = false;
    activeBreak = null;
    breakPhase = 'walking';
    breakElapsedReal = 0;
    completedBreaks.clear();
    incidentReports = 0;
    gameOverReason = null;
    _scheduledCalls = [];
    _callsTriggeredCount = 0;
    phoneRinging = false;
    phoneDialogOpen = false;
    phoneRingTimeLeft = 0;
    phoneRingSoundTimer = 0;
    activePhoneCall = null;
    timeExact = _shiftDuration;
    comboStreak = 0;
    energy = 100.0;
    coffeeDrinkTimer = 0.0;
    _warnedTired = false;
    coffeeBoostLeft = 0;
    coffeePotReady = true;
    autoWorkStation = null;
    turboTapTimer = 0;
    _sound.stopMusic();
    _setupAttractScene();
    _emitHud(true);
  }

  void _setupAttractScene() {
    stations = _createStations();
    items = [];
    nextItemId = 1;
    beltPaused = false;
    beltEmergencyStopped = false;
    beltPauseElapsed = 0;
    beltPauseWarnSecond = 0;
    player = PlayerState();
    _spawnDeviceAtBeltSlot(4, DeviceType.evondos);
    _spawnDeviceAtBeltSlot(3, DeviceType.bpMonitor);
    _spawnDeviceAtBeltSlot(2, DeviceType.dosell);
    _spawnDeviceAtBeltSlot(1, DeviceType.camera);
  }

  // --- Smart Touch on Game Board (Auto-walk + Auto-act + Turbo-tap) ---

  void handleBoardTap(Offset pt) {
    if (phase != GamePhase.playing ||
        portalOpen ||
        shelfOpen ||
        phoneDialogOpen ||
        activeBreak != null) {
      return;
    }

    // 1. Ringing Support Telephone -> answer immediately
    if (phoneRinging && phoneClickRect.contains(pt)) {
      cancelTapMove();
      autoWorkStation = null;
      _hapticLight();
      answerSupportPhone();
      return;
    }

    // 2. Coffee pot on Fika table -> always available to refill energy / Kaffe-boost!
    if (coffeePotClickRect.contains(pt)) {
      requestCoffeeAction();
      return;
    }

    // 3. Emergency Stop pedestal -> walk there & toggle
    if (estopRect.inflate(14).contains(pt)) {
      requestEmergencyStopAction();
      return;
    }

    // 4. Mellanlager Shelf -> walk there & store/open
    if (shelfClickRect.contains(pt)) {
      autoWorkStation = null;
      if (_isNearShelf()) {
        cancelTapMove();
        _interactWithShelfNow();
      } else {
        tapMoveTarget = const Offset(810, 232);
        _tapStuckTimer = 0;
        _pendingTapAction = const _PendingTapAction(_TapActionKind.interactShelf);
        _hapticLight();
      }
      return;
    }

    final carried = _getCarriedItem();

    // 5. Direct tap on a visible DeviceItem (belt, floor, or finished on bench)
    if (carried == null) {
      final tappedItem = _findItemAtPoint(pt);
      if (tappedItem != null) {
        // Q7 Option A: if tapped item is on a bench & still needs work, start working!
        if (tappedItem.locationKind == DeviceLocationKind.station &&
            tappedItem.stationId != null &&
            _itemNeedsWorkAtStation(tappedItem, tappedItem.stationId!)) {
          _tapStationAction(tappedItem.stationId!, pt);
          return;
        }
        // Otherwise pick up this specific item (immediately if in range, else walk there)
        autoWorkStation = null;
        final d =
            sqrt(pow(player.x - tappedItem.x, 2) + pow(player.y - tappedItem.y, 2));
        if (d <= pickupRange) {
          cancelTapMove();
          _pickUpItem(tappedItem);
        } else {
          tapMoveTarget = _standSpotForItem(tappedItem);
          _tapStuckTimer = 0;
          _pendingTapAction = _PendingTapAction(
            _TapActionKind.pickUpItem,
            itemId: tappedItem.id,
          );
          _hapticLight();
        }
        return;
      }
    }

    // 6. Tap on one of the 3 workstations
    final tappedStation = _stationAtPoint(pt);
    if (tappedStation != null) {
      _tapStationAction(tappedStation, pt);
      return;
    }

    // 7. Tap on conveyor belt while empty-handed -> walk & pick closest belt item
    if (carried == null && conveyorDrawRect.contains(pt)) {
      final beltItems = _getBeltItems();
      if (beltItems.isNotEmpty) {
        beltItems.sort(
          (a, b) => (Offset(a.x, a.y) - pt)
              .distance
              .compareTo((Offset(b.x, b.y) - pt).distance),
        );
        final target = beltItems.first;
        autoWorkStation = null;
        final d = sqrt(pow(player.x - target.x, 2) + pow(player.y - target.y, 2));
        if (d <= pickupRange) {
          cancelTapMove();
          _pickUpItem(target);
        } else {
          tapMoveTarget = _standSpotForItem(target);
          _tapStuckTimer = 0;
          _pendingTapAction = _PendingTapAction(
            _TapActionKind.pickUpItem,
            itemId: target.id,
          );
          _hapticLight();
        }
        return;
      }
    }

    // 8. Open floor -> simply walk there
    autoWorkStation = null;
    _pendingTapAction = null;
    tapMoveTarget = _resolveTapDestination(pt);
    _tapStuckTimer = 0;
  }

  void _tapStationAction(StationId stationId, Offset pt) {
    final carried = _getCarriedItem();
    final st = stations[stationId]!;
    final atStation = _getStationUnderPlayer()?.id == stationId;

    if (carried != null) {
      autoWorkStation = null;
      if (atStation) {
        cancelTapMove();
        _handleInteract();
      } else {
        tapMoveTarget = _resolveTapDestination(pt);
        _tapStuckTimer = 0;
        _pendingTapAction = _PendingTapAction(
          _TapActionKind.dropAtStation,
          stationId: stationId,
        );
        _hapticLight();
      }
      return;
    }

    // Empty-handed tap on station
    final benchItems = _getStationItems(st);
    final hasWorkable = benchItems.any((it) => _itemNeedsWorkAtStation(it, stationId));

    if (hasWorkable) {
      if (atStation) {
        cancelTapMove();
        if (autoWorkStation == stationId) {
          // Turbo-tap boost while already auto-working!
          turboTapTimer = 0.45;
          _hapticLight();
          _spawnBurst(
            st.rect.center.dx,
            st.rect.top - 4,
            const Color(0xFFFDE047),
            5,
            70,
          );
        } else {
          autoWorkStation = stationId;
          _spaceJustPressed = true;
          _hapticLight();
        }
      } else {
        autoWorkStation = null;
        tapMoveTarget = _resolveTapDestination(pt);
        _tapStuckTimer = 0;
        _pendingTapAction = _PendingTapAction(
          _TapActionKind.workAtStation,
          stationId: stationId,
        );
        _hapticLight();
      }
    } else if (benchItems.isNotEmpty) {
      // Only finished items left -> walk & pick up first finished item
      final target = benchItems.first;
      autoWorkStation = null;
      if (atStation) {
        cancelTapMove();
        _pickUpItem(target);
      } else {
        tapMoveTarget = _resolveTapDestination(pt);
        _tapStuckTimer = 0;
        _pendingTapAction = _PendingTapAction(
          _TapActionKind.pickUpItem,
          itemId: target.id,
        );
        _hapticLight();
      }
    } else {
      // Empty bench -> just walk there
      autoWorkStation = null;
      _pendingTapAction = null;
      tapMoveTarget = _resolveTapDestination(pt);
      _tapStuckTimer = 0;
    }
  }

  StationId? _stationAtPoint(Offset pt) {
    if (rekondDrawRect.inflate(8).contains(pt)) return StationId.rekond;
    if (packingDrawRect.inflate(8).contains(pt)) return StationId.packing;
    if (computerDrawRect.inflate(8).contains(pt)) return StationId.computer;
    return null;
  }

  bool _itemNeedsWorkAtStation(DeviceItem item, StationId st) {
    if (st == StationId.rekond) return item.stage == DeviceStage.raw;
    if (st == StationId.packing) return item.stage == DeviceStage.cleaned;
    if (st == StationId.computer) {
      return item.stage == DeviceStage.packed ||
          item.stage == DeviceStage.portalPending;
    }
    return false;
  }

  DeviceItem? _findItemAtPoint(Offset pt) {
    DeviceItem? best;
    var bestDist = 30.0;
    for (final it in items) {
      if (it.locationKind == DeviceLocationKind.carried ||
          it.locationKind == DeviceLocationKind.shelf) {
        continue;
      }
      final d = (Offset(it.x, it.y) - pt).distance;
      if (d < bestDist) {
        bestDist = d;
        best = it;
      }
    }
    return best;
  }

  Offset _standSpotForItem(DeviceItem item) {
    if (item.locationKind == DeviceLocationKind.belt) {
      return Offset(item.x.clamp(96.0, 260.0), 252.0);
    }
    if (item.locationKind == DeviceLocationKind.station &&
        item.stationId != null) {
      return _resolveTapDestination(Offset(item.x, item.y));
    }
    return Offset(
      item.x.clamp(34.0, worldW - 34.0),
      item.y.clamp(194.0, worldH - 28.0),
    );
  }

  void _interactWithShelfNow() {
    final carried = _getCarriedItem();
    if (carried != null) {
      _storeCarriedItemInShelf(carried);
    } else {
      _openShelfStorage();
    }
  }

  void _executePendingTapAction() {
    final action = _pendingTapAction;
    _pendingTapAction = null;
    if (action == null) return;

    switch (action.kind) {
      case _TapActionKind.toggleEstop:
        if (_isNearEmergencyStop()) _toggleEmergencyStop();
      case _TapActionKind.interactShelf:
        if (_isNearShelf()) _interactWithShelfNow();
      case _TapActionKind.grabCoffee:
        _startDrinkingCoffee();
      case _TapActionKind.pickUpItem:
        if (player.carriedItemId == null && action.itemId != null) {
          for (final it in items) {
            if (it.id == action.itemId &&
                it.locationKind != DeviceLocationKind.carried &&
                it.locationKind != DeviceLocationKind.shelf) {
              _pickUpItem(it);
              break;
            }
          }
        }
      case _TapActionKind.dropAtStation:
        if (player.carriedItemId != null) {
          _handleInteract();
        }
      case _TapActionKind.workAtStation:
        if (action.stationId != null &&
            _getStationUnderPlayer()?.id == action.stationId) {
          autoWorkStation = action.stationId;
          _spaceJustPressed = true;
        }
    }
  }

  void _activateCoffeeBoost({
    required String label,
    double duration = coffeeBoostDurationSeconds,
  }) {
    coffeeBoostLeft = max(coffeeBoostLeft, duration);
    _sound.playStepComplete();
    _hapticMedium();
    _spawnBurst(player.x, player.y - 16, const Color(0xFFFDE047), 16, 110);
    _addFloatingText(
      player.x,
      player.y - 44,
      label,
      const Color(0xFFFDE047),
      big: true,
    );
    _emitHud(true);
  }

  void _startDrinkingCoffee() {
    if (drinkingCoffee) return;
    _coffeeSipHadEnergy = energy >= criticalEnergyThreshold;
    coffeeDrinkTimer = coffeeDrinkDurationSeconds;
    player.facing = FacingDir.right;
    player.animState = PlayerAnimState.idle;
    autoWorkStation = null;
    _sound.playBreakStart();
    _hapticLight();
    _emitHud(true);
  }

  void _finishDrinkingCoffee() {
    coffeeDrinkTimer = 0;
    energy = 100.0;
    _warnedTired = false;
    if (_coffeeSipHadEnergy) {
      _activateCoffeeBoost(
        label: '100% ENERGI + KAFFE-BOOST!',
        duration: coffeeSipBoostSeconds,
      );
    } else {
      _sound.playStepComplete();
      _hapticMedium();
      _spawnBurst(player.x, player.y - 16, const Color(0xFF34D399), 14, 95);
      _addFloatingText(
        player.x,
        player.y - 44,
        'PIGG IGEN! 100% ENERGI!',
        const Color(0xFF4ADE80),
        big: true,
      );
      _emitHud(true);
    }
  }

  Offset _resolveTapDestination(Offset pt) {
    if (estopRect.inflate(10).contains(pt)) {
      return const Offset(357, 244);
    }
    if (conveyorDrawRect.contains(pt)) {
      return Offset(pt.dx.clamp(96.0, 260.0), 252.0);
    }
    if (rekondDrawRect.inflate(8).contains(pt)) {
      return Offset(pt.dx.clamp(576.0, 686.0), 302.0);
    }
    if (packingDrawRect.inflate(8).contains(pt)) {
      return Offset(pt.dx.clamp(620.0, 760.0), 348.0);
    }
    if (computerDrawRect.inflate(8).contains(pt)) {
      return Offset(pt.dx.clamp(190.0, 340.0), 346.0);
    }
    return Offset(
      pt.dx.clamp(34.0, worldW - 34.0),
      pt.dy.clamp(194.0, worldH - 28.0),
    );
  }

  // --- Keyboard Handling (Windows Desktop) ---

  bool _isInteractKey(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.keyE ||
        key == LogicalKeyboardKey.keyF ||
        key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight ||
        key == LogicalKeyboardKey.enter;
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    if (_gamepad.handleHardwareKey(event)) {
      return KeyEventResult.handled;
    }

    final key = event.logicalKey;
    final isDown = event is KeyDownEvent;
    final isUp = event is KeyUpEvent;

    if (isUp) {
      _keysHeld.remove(key);
      if (key == LogicalKeyboardKey.space) {
        _spaceHeld = false;
      }
      return KeyEventResult.handled;
    }

    if (!isDown) return KeyEventResult.handled;

    // Global M / L shortcuts when dialogs are closed
    final isDialogLocked = portalOpen || phoneDialogOpen;
    if (!isDialogLocked && phase != GamePhase.gameOver) {
      if (key == LogicalKeyboardKey.keyM) {
        toggleMusic();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyL) {
        toggleSfx();
        return KeyEventResult.handled;
      }
    }

    if (phase == GamePhase.titleMenu) {
      if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
        startNewGame();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (phase == GamePhase.paused) {
      if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.keyP) {
        setPaused(false);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyR) {
        startNewGame();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (phase == GamePhase.gameOver) {
      return KeyEventResult.ignored;
    }

    // Playing: Support Telephone dialog (1-3)
    if (phoneDialogOpen && activePhoneCall != null) {
      final idx = _digitKeyIndex(key);
      if (idx != null && idx < activePhoneCall!.options.length) {
        selectSupportAnswer(activePhoneCall!.options[idx].id);
      }
      return KeyEventResult.handled;
    }

    // Playing: Leverantörsportal (1-4, Esc)
    if (portalOpen) {
      if (key == LogicalKeyboardKey.escape) {
        closePortal();
        return KeyEventResult.handled;
      }
      final item = _getPortalPendingComputerItem();
      final idx = _digitKeyIndex(key);
      if (item != null && idx != null && idx < item.portalOptions.length) {
        selectPortalOption(item.portalOptions[idx]);
      }
      return KeyEventResult.handled;
    }

    // Playing: Mellanlager shelf (Esc)
    if (shelfOpen) {
      if (key == LogicalKeyboardKey.escape) {
        closeShelfStorage();
      }
      return KeyEventResult.handled;
    }

    // Playing: Active Break (Esc/P pause, Space skip after 0.6s)
    if (activeBreak != null) {
      if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.keyP) {
        setPaused(true);
      } else if (key == LogicalKeyboardKey.space && breakElapsedReal >= 0.6) {
        skipActiveBreak();
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.keyP) {
      setPaused(true);
      return KeyEventResult.handled;
    }

    if (_isInteractKey(key)) {
      _interactJustPressed = true;
    }

    _keysHeld.add(key);
    if (key == LogicalKeyboardKey.space) {
      if (!_spaceHeld) _spaceJustPressed = true;
      _spaceHeld = true;
    }

    return KeyEventResult.handled;
  }

  int? _digitKeyIndex(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.digit1 || key == LogicalKeyboardKey.numpad1) {
      return 0;
    }
    if (key == LogicalKeyboardKey.digit2 || key == LogicalKeyboardKey.numpad2) {
      return 1;
    }
    if (key == LogicalKeyboardKey.digit3 || key == LogicalKeyboardKey.numpad3) {
      return 2;
    }
    if (key == LogicalKeyboardKey.digit4 || key == LogicalKeyboardKey.numpad4) {
      return 3;
    }
    return null;
  }

  // --- Physical Gamepad Handling (8BitDo Zero & Standard Controllers) ---

  void _clearGamepadDirections() {
    _gpLeft = false;
    _gpRight = false;
    _gpUp = false;
    _gpDown = false;
    _gpAnalogX = 0;
    _gpAnalogY = 0;
  }

  void handleGamepadAnalogMove(double dx, double dy) {
    _gpAnalogX = dx.clamp(-1.0, 1.0);
    _gpAnalogY = dy.clamp(-1.0, 1.0);
    if (_gpAnalogX.abs() > 0.05 || _gpAnalogY.abs() > 0.05) {
      if (!gamepadActiveNotifier.value) {
        gamepadActiveNotifier.value = true;
      }
      cancelTapMove();
      autoWorkStation = null;
    }
  }

  void handleGamepadAction(HmcGamepadAction action, {required bool isDown}) {
    if (isDown && !gamepadActiveNotifier.value) {
      gamepadActiveNotifier.value = true;
    }

    // Release events: stop held movement & work button
    if (!isDown) {
      switch (action) {
        case HmcGamepadAction.dpadLeft:
          _gpLeft = false;
          break;
        case HmcGamepadAction.dpadRight:
          _gpRight = false;
          break;
        case HmcGamepadAction.dpadUp:
          _gpUp = false;
          break;
        case HmcGamepadAction.dpadDown:
          _gpDown = false;
          break;
        case HmcGamepadAction.workConfirm:
          _touchWorkHeld = false;
          break;
        default:
          break;
      }
      return;
    }

    // Title Menu
    if (phase == GamePhase.titleMenu) {
      if (action == HmcGamepadAction.dpadLeft ||
          action == HmcGamepadAction.dpadRight ||
          action == HmcGamepadAction.selectMode) {
        setShiftMode(
          shiftMode == ShiftMode.quick3Min
              ? ShiftMode.full10Min
              : ShiftMode.quick3Min,
        );
      } else if (action == HmcGamepadAction.workConfirm ||
          action == HmcGamepadAction.startPause) {
        startNewGame();
      }
      return;
    }

    // Pause Menu (0: Fortsätt, 1: Starta om, 2: Musik, 3: Ljud, 4: Startskärm)
    if (phase == GamePhase.paused) {
      const pauseItemCount = 5;
      if (action == HmcGamepadAction.dpadUp) {
        menuFocusNotifier.value =
            (menuFocusNotifier.value - 1 + pauseItemCount) % pauseItemCount;
        _sound.playButtonClick();
      } else if (action == HmcGamepadAction.dpadDown) {
        menuFocusNotifier.value =
            (menuFocusNotifier.value + 1) % pauseItemCount;
        _sound.playButtonClick();
      } else if (action == HmcGamepadAction.interactBack ||
          action == HmcGamepadAction.startPause) {
        setPaused(false);
      } else if (action == HmcGamepadAction.workConfirm) {
        switch (menuFocusNotifier.value) {
          case 0:
            setPaused(false);
            break;
          case 1:
            startNewGame();
            break;
          case 2:
            toggleMusic();
            break;
          case 3:
            toggleSfx();
            break;
          case 4:
            returnToTitle();
            break;
        }
      }
      return;
    }

    // Game Over Menu (0: Spela igen, 1: Startskärm)
    if (phase == GamePhase.gameOver) {
      if (action == HmcGamepadAction.dpadLeft ||
          action == HmcGamepadAction.dpadRight ||
          action == HmcGamepadAction.dpadUp ||
          action == HmcGamepadAction.dpadDown) {
        menuFocusNotifier.value = menuFocusNotifier.value == 0 ? 1 : 0;
        _sound.playButtonClick();
      } else if (action == HmcGamepadAction.interactBack) {
        returnToTitle();
      } else if (action == HmcGamepadAction.workConfirm ||
          action == HmcGamepadAction.startPause) {
        if (menuFocusNotifier.value == 0) {
          startNewGame();
        } else {
          returnToTitle();
        }
      }
      return;
    }

    // Playing: Support Telephone Dialog (3 options)
    if (phoneDialogOpen && activePhoneCall != null) {
      final count = activePhoneCall!.options.length;
      if (count == 0) return;
      if (action == HmcGamepadAction.dpadUp) {
        menuFocusNotifier.value = (menuFocusNotifier.value - 1 + count) % count;
        _sound.playButtonClick();
      } else if (action == HmcGamepadAction.dpadDown) {
        menuFocusNotifier.value = (menuFocusNotifier.value + 1) % count;
        _sound.playButtonClick();
      } else if (action == HmcGamepadAction.workConfirm) {
        final idx = menuFocusNotifier.value.clamp(0, count - 1);
        selectSupportAnswer(activePhoneCall!.options[idx].id);
      }
      return;
    }

    // Playing: Leverantörsportal (2x2 grid of 4 look-alike names)
    if (portalOpen) {
      final item = _getPortalPendingComputerItem();
      if (action == HmcGamepadAction.interactBack) {
        closePortal();
        return;
      }
      if (item == null || item.portalOptions.isEmpty) return;
      final count = item.portalOptions.length;
      final cur = menuFocusNotifier.value.clamp(0, count - 1);
      if (action == HmcGamepadAction.dpadLeft ||
          action == HmcGamepadAction.dpadRight) {
        menuFocusNotifier.value = (cur ^ 1).clamp(0, count - 1);
        _sound.playButtonClick();
      } else if (action == HmcGamepadAction.dpadUp ||
          action == HmcGamepadAction.dpadDown) {
        menuFocusNotifier.value = (cur ^ 2).clamp(0, count - 1);
        _sound.playButtonClick();
      } else if (action == HmcGamepadAction.workConfirm) {
        selectPortalOption(item.portalOptions[cur]);
      }
      return;
    }

    // Playing: Mellanlager Shelf Overlay
    if (shelfOpen) {
      if (action == HmcGamepadAction.interactBack) {
        closeShelfStorage();
        return;
      }
      final shelfItems = items
          .where((it) => it.locationKind == DeviceLocationKind.shelf)
          .toList();
      if (shelfItems.isEmpty) {
        if (action == HmcGamepadAction.workConfirm) {
          closeShelfStorage();
        }
        return;
      }
      final count = shelfItems.length;
      if (action == HmcGamepadAction.dpadUp) {
        menuFocusNotifier.value = (menuFocusNotifier.value - 1 + count) % count;
        _sound.playButtonClick();
      } else if (action == HmcGamepadAction.dpadDown) {
        menuFocusNotifier.value = (menuFocusNotifier.value + 1) % count;
        _sound.playButtonClick();
      } else if (action == HmcGamepadAction.workConfirm) {
        final idx = menuFocusNotifier.value.clamp(0, count - 1);
        takeItemFromShelf(shelfItems[idx].id);
      }
      return;
    }

    // Playing: Active Break
    if (activeBreak != null) {
      if (action == HmcGamepadAction.startPause) {
        setPaused(true);
      } else if (action == HmcGamepadAction.workConfirm &&
          breakElapsedReal >= 0.6) {
        skipActiveBreak();
      }
      return;
    }

    // Normal Workshop Gameplay
    switch (action) {
      case HmcGamepadAction.dpadLeft:
        _gpLeft = true;
        cancelTapMove();
        autoWorkStation = null;
        break;
      case HmcGamepadAction.dpadRight:
        _gpRight = true;
        cancelTapMove();
        autoWorkStation = null;
        break;
      case HmcGamepadAction.dpadUp:
        _gpUp = true;
        cancelTapMove();
        autoWorkStation = null;
        break;
      case HmcGamepadAction.dpadDown:
        _gpDown = true;
        cancelTapMove();
        autoWorkStation = null;
        break;
      case HmcGamepadAction.workConfirm:
        setTouchWorkHeld(true);
        break;
      case HmcGamepadAction.interactBack:
        triggerInteract();
        break;
      case HmcGamepadAction.emergencyStop:
        requestEmergencyStopAction();
        break;
      case HmcGamepadAction.drinkCoffee:
        requestCoffeeAction();
        break;
      case HmcGamepadAction.answerPhone:
        if (phoneRinging) {
          answerSupportPhone();
        }
        break;
      case HmcGamepadAction.startPause:
        setPaused(true);
        break;
      case HmcGamepadAction.selectMode:
        break;
    }
  }

  // --- Portal, Shelf, Phone, Break Public Actions ---

  void closePortal() {
    if (!portalOpen) return;
    _sound.playButtonClick();
    portalOpen = false;
    portalWrongChoice = null;
    portalErrorTimer = 0;
    _emitHud(true);
  }

  void selectPortalOption(String chosenName) {
    if (phase != GamePhase.playing || !portalOpen) return;
    final item = _getPortalPendingComputerItem();
    if (item == null || item.patientName == null) {
      portalOpen = false;
      _emitHud(true);
      return;
    }

    if (chosenName == item.patientName) {
      portalOpen = false;
      portalWrongChoice = null;
      portalErrorTimer = 0;
      player.animState = PlayerAnimState.computer;
      _sound.playPortalUnlink();
      final comp = stations[StationId.computer]!;
      _spawnBurst(
        comp.rect.left + 56,
        comp.rect.top + 2,
        const Color(0xFF38BDF8),
        20,
        135,
      );
      _addFloatingText(
        comp.rect.left + 110,
        comp.rect.top - 46,
        '${item.patientName!.toUpperCase()} AVREGISTRERAD!',
        const Color(0xFF38BDF8),
        big: true,
      );
      _completeRegistration(item, comp, portalBonus: true);
    } else {
      timeExact = max(0, timeExact - portalWrongPenaltySeconds);
      comboStreak = 0;
      portalWrongChoice = chosenName;
      portalErrorTimer = 0.85;
      timeFlash = TimeFlashKind.penalty5;
      timeFlashTimer = 1.4;
      _triggerShake(8, 0.25);
      _triggerScreenFlash(const Color(0xFFEF4444), 0.28);
      _sound.playPenalty();
      _hapticHeavy();
      final comp = stations[StationId.computer]!;
      _spawnBurst(
        comp.rect.left + 90,
        comp.rect.top + 8,
        const Color(0xFFEF4444),
        16,
        130,
      );
      _addFloatingText(
        comp.rect.left + 110,
        comp.rect.top - 46,
        '-${portalWrongPenaltySeconds.toInt()}s! FEL NAMN!',
        const Color(0xFFF87171),
        big: true,
      );
      if (timeExact <= 0) {
        _triggerGameOver(GameOverReason.time);
        return;
      }
      _emitHud(true);
    }
  }

  void closeShelfStorage() {
    if (!shelfOpen) return;
    _sound.playButtonClick();
    shelfOpen = false;
    _emitHud(true);
  }

  void takeItemFromShelf(int itemId) {
    if (phase != GamePhase.playing || !shelfOpen) return;
    if (player.carriedItemId != null) {
      shelfOpen = false;
      _emitHud(true);
      return;
    }

    final idx = items.indexWhere(
      (it) => it.id == itemId && it.locationKind == DeviceLocationKind.shelf,
    );
    if (idx == -1) {
      shelfOpen = false;
      _emitHud(true);
      return;
    }

    final item = items[idx];
    item.locationKind = DeviceLocationKind.carried;
    item.beltSlot = null;
    item.stationId = null;
    item.x = player.x;
    item.y = player.y - 48;
    item.scaleX = 1.24;
    item.scaleY = 0.8;
    player.carriedItemId = item.id;
    player.scaleX = 1.16;
    player.scaleY = 0.86;
    shelfOpen = false;
    _sound.playShelfTake();
    _spawnBurst(player.x, player.y - 24, const Color(0xFFFDE047), 10, 80);
    _emitHud(true);
  }

  void answerSupportPhone() {
    if (phase != GamePhase.playing ||
        !phoneRinging ||
        activePhoneCall == null ||
        phoneDialogOpen ||
        activeBreak != null) {
      return;
    }
    _sound.playButtonClick();
    portalOpen = false;
    portalWrongChoice = null;
    portalErrorTimer = 0;
    shelfOpen = false;
    phoneDialogOpen = true;
    menuFocusNotifier.value = 0;
    _keysHeld.clear();
    _spaceHeld = false;
    _touchWorkHeld = false;
    _spaceJustPressed = false;
    _interactJustPressed = false;
    _emitHud(true);
  }

  void selectSupportAnswer(String optionId) {
    if (phase != GamePhase.playing ||
        !phoneDialogOpen ||
        activePhoneCall == null) {
      return;
    }

    SupportCallOption? chosen;
    for (final o in activePhoneCall!.options) {
      if (o.id == optionId) {
        chosen = o;
        break;
      }
    }

    phoneDialogOpen = false;
    phoneRinging = false;
    phoneRingTimeLeft = 0;
    activePhoneCall = null;

    if (chosen == null) {
      _emitHud(true);
      return;
    }

    if (chosen.isCorrect) {
      score += 100;
      _sound.playPortalUnlink();
      _spawnBurst(
        phoneRect.left + 15,
        phoneRect.top + 8,
        const Color(0xFF34D399),
        18,
        120,
      );
      _addFloatingText(
        phoneRect.left + 48,
        phoneRect.top - 26,
        'RÄTT SVAR! +100 P',
        const Color(0xFF4ADE80),
        big: true,
      );
      _emitHud(true);
    } else {
      timeExact = max(0, timeExact - supportWrongPenaltySeconds);
      comboStreak = 0;
      incidentReports += 1;
      timeFlash = TimeFlashKind.penalty20;
      timeFlashTimer = 1.8;
      _triggerShake(10, 0.32);
      _triggerScreenFlash(const Color(0xFFEF4444), 0.34);
      _sound.playPenalty();
      _hapticHeavy();
      _spawnBurst(
        phoneRect.left + 15,
        phoneRect.top + 8,
        const Color(0xFFEF4444),
        22,
        145,
      );
      _addFloatingText(
        phoneRect.left + 68,
        phoneRect.top - 30,
        '-${supportWrongPenaltySeconds.toInt()}s! FELRAPPORT $incidentReports/$maxIncidentReports',
        const Color(0xFFF87171),
        big: true,
      );
      if (incidentReports >= maxIncidentReports) {
        _triggerGameOver(GameOverReason.incidents);
        return;
      }
      if (timeExact <= 0) {
        _triggerGameOver(GameOverReason.time);
        return;
      }
      _emitHud(true);
    }
  }

  void skipActiveBreak() {
    if (phase != GamePhase.playing || activeBreak == null) return;
    final endTime = _shiftMinutesToTimeExact(activeBreak!.endMin);
    timeExact = min(timeExact, endTime);
    _finishWorkBreak();
  }

  // --- Simulation Loop ---

  @override
  void update(double dt) {
    super.update(dt);
    final safeDt = dt.clamp(0.0, 0.05);
    worldClock += safeDt;

    if (phase == GamePhase.titleMenu) {
      beltScroll = (beltScroll + safeDt * 42 * beltSpeedMultiplier) % 32;
      player.animTimer += safeDt;
      return;
    }

    if (phase == GamePhase.paused || phase == GamePhase.gameOver) {
      return;
    }

    if (hitstopTimer > 0) {
      hitstopTimer = max(0, hitstopTimer - safeDt);
      _updateParticlesAndText(safeDt * 0.35);
      _spaceJustPressed = false;
      _interactJustPressed = false;
      return;
    }

    if (activeBreak != null) {
      if (shakeTime > 0) {
        shakeTime = max(0, shakeTime - safeDt);
        if (shakeTime <= 0) shakeIntensity = 0;
      }
      if (screenFlashAlpha > 0) {
        screenFlashAlpha = max(0, screenFlashAlpha - safeDt * 1.1);
      }
      _interactJustPressed = false;
      _spaceJustPressed = false;
      _updateActiveBreak(safeDt);
      return;
    }

    timeExact = max(0, timeExact - safeDt);
    if (timeExact <= 0) {
      _triggerGameOver(GameOverReason.time);
      return;
    }

    final nowShiftMin = _getShiftMinutes();
    final breaksToCheck = shiftMode == ShiftMode.quick3Min
        ? workBreaks.where((b) => b.id == BreakId.lunch)
        : workBreaks;
    for (final brk in breaksToCheck) {
      if (!completedBreaks.contains(brk.id) && nowShiftMin >= brk.startMin) {
        _startWorkBreak(brk);
        return;
      }
    }

    // Tick Kaffe-boost, Energi/Trötthet, Coffee drinking, Turbo-tap & Akut-utryckning
    if (coffeeBoostLeft > 0) {
      coffeeBoostLeft = max(0, coffeeBoostLeft - safeDt);
      _coffeeTrailTimer -= safeDt;
      if (_coffeeTrailTimer <= 0) {
        _coffeeTrailTimer = 0.14;
        _spawnBurst(player.x, player.y - 6, const Color(0xFFFDE047), 2, 34);
      }
    }
    if (turboTapTimer > 0) {
      turboTapTimer = max(0, turboTapTimer - safeDt);
    }
    if (coffeeDrinkTimer > 0) {
      coffeeDrinkTimer = max(0, coffeeDrinkTimer - safeDt);
      if (coffeeDrinkTimer <= 0) {
        _finishDrinkingCoffee();
      }
    } else if (!phoneDialogOpen && !portalOpen && !shelfOpen) {
      // Drain energy steadily (slower while Kaffe-boost is active)
      final drainMult = coffeeBoostLeft > 0 ? 0.35 : 1.0;
      energy = max(0.0, energy - _energyDrainPerSecond * drainMult * safeDt);
      if (isTired && !_warnedTired) {
        _warnedTired = true;
        _sound.playBeltWarning();
        _hapticMedium();
        _addFloatingText(
          player.x,
          player.y - 44,
          'TRÖTT! DRICK KAFFE!',
          const Color(0xFFF87171),
          big: true,
        );
        _emitHud(true);
      }
    }
    for (final it in items) {
      if (it.isUrgent) {
        it.urgentTimeLeft = max(0, it.urgentTimeLeft - safeDt);
        if (it.urgentTimeLeft <= 0) {
          it.isUrgent = false;
          _addFloatingText(
            it.x,
            it.y - 24,
            'AKUT-BONUS UTGICK',
            const Color(0xFF94A3B8),
          );
          _emitHud(true);
        }
      }
    }

    // Trigger scheduled Support Telephone calls
    if (!phoneRinging && !phoneDialogOpen) {
      for (final sc in _scheduledCalls) {
        if (!sc.triggered && nowShiftMin >= sc.triggerMin) {
          sc.triggered = true;
          _callsTriggeredCount += 1;
          final opts = List<SupportCallOption>.from(sc.callDef.options)
            ..shuffle(_rng);
          activePhoneCall = SupportCallState(
            caseId: sc.callDef.id,
            callNumber: _callsTriggeredCount,
            totalCalls: 3,
            title: sc.callDef.title,
            caller: sc.callDef.caller,
            question: sc.callDef.question,
            options: opts,
          );
          phoneRinging = true;
          phoneRingTimeLeft = supportRingTimeoutSeconds;
          phoneRingSoundTimer = 0;
          _addFloatingText(
            phoneRect.left + 48,
            phoneRect.top - 32,
            'TELEFONEN RINGER! (15s)',
            const Color(0xFFFDE047),
            big: true,
          );
          _emitHud(true);
          break;
        }
      }
    }

    // Ringing countdown
    if (phoneRinging && !phoneDialogOpen) {
      phoneRingSoundTimer -= safeDt;
      if (phoneRingSoundTimer <= 0) {
        _sound.playPhoneRing();
        phoneRingSoundTimer = 2.5;
      }
      phoneRingTimeLeft = max(0, phoneRingTimeLeft - safeDt);
      if (phoneRingTimeLeft <= 0) {
        if (_handleMissedSupportCall()) return;
      }
    }

    if (orderQueue.flashTimer > 0) {
      orderQueue.flashTimer = max(0, orderQueue.flashTimer - safeDt);
    }
    if (orderQueue.resetFlashTimer > 0) {
      orderQueue.resetFlashTimer = max(0, orderQueue.resetFlashTimer - safeDt);
    }
    if (timeFlashTimer > 0) {
      timeFlashTimer = max(0, timeFlashTimer - safeDt);
      if (timeFlashTimer <= 0) timeFlash = TimeFlashKind.none;
    }
    if (shakeTime > 0) {
      shakeTime = max(0, shakeTime - safeDt);
      if (shakeTime <= 0) shakeIntensity = 0;
    }
    if (screenFlashAlpha > 0) {
      screenFlashAlpha = max(0, screenFlashAlpha - safeDt * 1.1);
    }
    if (portalErrorTimer > 0) {
      portalErrorTimer = max(0, portalErrorTimer - safeDt);
      if (portalErrorTimer <= 0) portalWrongChoice = null;
    }

    if (phoneDialogOpen) {
      _interactJustPressed = false;
      _spaceJustPressed = false;
      _updateConveyor(safeDt);
      player.animState = PlayerAnimState.idle;
      player.animTimer += safeDt * 2.5;
      _updateItems(safeDt);
      _updateParticlesAndText(safeDt);
      _emitHud(false);
      return;
    }

    if (portalOpen) {
      if (_getPortalPendingComputerItem() == null) {
        portalOpen = false;
        _emitHud(true);
      }
      _interactJustPressed = false;
      _spaceJustPressed = false;
      _updateConveyor(safeDt);
      player.animState = PlayerAnimState.computer;
      player.animTimer += safeDt * 7;
      _updateItems(safeDt);
      _updateParticlesAndText(safeDt);
      _emitHud(false);
      return;
    }

    if (shelfOpen) {
      _interactJustPressed = false;
      _spaceJustPressed = false;
      _updateConveyor(safeDt);
      player.animState = PlayerAnimState.idle;
      player.animTimer += safeDt * 2.5;
      _updateItems(safeDt);
      _updateParticlesAndText(safeDt);
      _emitHud(false);
      return;
    }

    if (_interactJustPressed) {
      _handleInteract();
      _interactJustPressed = false;
    }

    _updateConveyor(safeDt);
    _updatePlayerAndWork(safeDt);
    _updateItems(safeDt);
    _updateParticlesAndText(safeDt);

    _spaceJustPressed = false;
    _emitHud(false);
  }

  // --- Internal Gameplay Helpers ---

  DeviceItem? _getCarriedItem() {
    final cid = player.carriedItemId;
    if (cid == null) return null;
    for (final it in items) {
      if (it.id == cid) return it;
    }
    return null;
  }

  DeviceItem? _getPortalPendingComputerItem() {
    final id = stations[StationId.computer]!.itemIds[0];
    if (id == null) return null;
    for (final it in items) {
      if (it.id == id &&
          it.stage == DeviceStage.portalPending &&
          it.patientName != null) {
        return it;
      }
    }
    return null;
  }

  bool _isNearEmergencyStop() => estopZone.contains(Offset(player.x, player.y));
  bool _isNearShelf() => shelfZone.contains(Offset(player.x, player.y));
  bool _isNearPhone() =>
      phoneZone.contains(Offset(player.x, player.y)) ||
      _getStationUnderPlayer()?.id == StationId.computer;

  List<Rect> _getSolidRects() => [
        beltRect,
        estopRect,
        stations[StationId.rekond]!.rect,
        stations[StationId.packing]!.rect,
        stations[StationId.computer]!.rect,
        ...bgPropSolids,
      ];

  bool _circleIntersectsRect(double cx, double cy, double r, Rect rect) {
    final nx = cx.clamp(rect.left, rect.right);
    final ny = cy.clamp(rect.top, rect.bottom);
    final dx = cx - nx;
    final dy = cy - ny;
    return dx * dx + dy * dy < r * r;
  }

  void _scheduleSupportCalls() {
    final shuffled = List<SupportCallDef>.from(supportCallCases)..shuffle(_rng);
    final windows = shiftMode == ShiftMode.quick3Min
        ? const [
            [8 * 60 + 15, 11 * 60 + 10],
            [13 * 60 + 15, 15 * 60 + 5],
          ]
        : const [
            [7 * 60 + 35, 8 * 60 + 35],
            [10 * 60 + 5, 11 * 60 + 32],
            [13 * 60 + 15, 14 * 60 + 32],
          ];
    _scheduledCalls = List.generate(windows.length, (i) {
      final minM = windows[i][0].toDouble();
      final maxM = windows[i][1].toDouble();
      return _ScheduledCall(
        triggerMin: minM + _rng.nextDouble() * (maxM - minM),
        callDef: shuffled[i],
      );
    });
  }

  void _triggerGameOver(GameOverReason reason) {
    phase = GamePhase.gameOver;
    _clearGamepadDirections();
    menuFocusNotifier.value = 0;
    gameOverReason = reason;
    _keysHeld.clear();
    _virtualMoveX = 0;
    _virtualMoveY = 0;
    cancelTapMove();
    _spaceHeld = false;
    _touchWorkHeld = false;
    _spaceJustPressed = false;
    _interactJustPressed = false;
    portalOpen = false;
    portalWrongChoice = null;
    portalErrorTimer = 0;
    shelfOpen = false;
    activeBreak = null;
    phoneRinging = false;
    phoneDialogOpen = false;
    phoneRingTimeLeft = 0;
    activePhoneCall = null;
    _sound.stopMusic();
    _sound.playGameOver();
    _emitHud(true);
  }

  bool _handleMissedSupportCall() {
    phoneRinging = false;
    phoneDialogOpen = false;
    phoneRingTimeLeft = 0;
    activePhoneCall = null;
    comboStreak = 0;
    incidentReports += 1;
    timeFlash = TimeFlashKind.missed;
    timeFlashTimer = 1.8;
    _triggerShake(10, 0.32);
    _triggerScreenFlash(const Color(0xFFEF4444), 0.34);
    _sound.playPenalty();
    _hapticHeavy();
    _spawnBurst(
      phoneRect.left + 15,
      phoneRect.top + 8,
      const Color(0xFFEF4444),
      22,
      145,
    );
    _addFloatingText(
      phoneRect.left + 76,
      phoneRect.top - 30,
      'MISSAT SAMTAL! FELRAPPORT $incidentReports/$maxIncidentReports',
      const Color(0xFFF87171),
      big: true,
    );
    if (incidentReports >= maxIncidentReports) {
      _triggerGameOver(GameOverReason.incidents);
      return true;
    }
    _emitHud(true);
    return false;
  }

  List<DeviceItem> _getShelfItems() =>
      items.where((it) => it.locationKind == DeviceLocationKind.shelf).toList();

  void _storeCarriedItemInShelf(DeviceItem carried) {
    carried.locationKind = DeviceLocationKind.shelf;
    carried.beltSlot = null;
    carried.stationId = null;
    carried.x = shelfVisualRect.center.dx;
    carried.y = shelfVisualRect.center.dy;
    player.carriedItemId = null;
    player.scaleX = 0.9;
    player.scaleY = 1.1;
    _sound.playShelfStore();
    _spawnBurst(856, 152, const Color(0xFFFBBF24), 10, 75);
    _addFloatingText(
      850,
      144,
      '${deviceMap[carried.type]!.shortName.toUpperCase()} I HYLLAN',
      const Color(0xFFFDE047),
    );
    _emitHud(true);
  }

  void _openShelfStorage() {
    shelfOpen = true;
    menuFocusNotifier.value = 0;
    _keysHeld.clear();
    _spaceHeld = false;
    _touchWorkHeld = false;
    _spaceJustPressed = false;
    _interactJustPressed = false;
    _sound.playShelfOpen();
    _emitHud(true);
  }

  void _toggleEmergencyStop() {
    beltEmergencyStopped = !beltEmergencyStopped;
    _sound.playEmergencyStop(beltEmergencyStopped);
    _hapticMedium();
    final cx = estopRect.center.dx;
    final cy = estopRect.top + 8;

    if (beltEmergencyStopped) {
      beltPaused = false;
      beltPauseElapsed = 0;
      beltPauseWarnSecond = 0;
      player.scaleX = 1.15;
      player.scaleY = 0.86;
      _triggerShake(4, 0.14);
      _spawnBurst(cx, cy, const Color(0xFFFACC15), 14, 95);
      _spawnBurst(cx, cy, const Color(0xFFEF4444), 8, 70);
      _addFloatingText(
        245,
        142,
        'NÖDSTOPP AKTIV! INGEN STRAFFTID',
        const Color(0xFFFDE047),
      );
    } else {
      spawnTimer = max(spawnTimer, 1.4 / beltSpeedMultiplier);
      player.scaleX = 0.92;
      player.scaleY = 1.1;
      _spawnBurst(cx, cy, const Color(0xFF34D399), 14, 95);
      _addFloatingText(245, 142, 'BANDET STARTAT!', const Color(0xFF4ADE80));
    }
    _emitHud(true);
  }

  List<DeviceType> _generateOrderList() {
    final pool = deviceList.map((d) => d.type).toList();
    final chosen = <DeviceType>[];
    for (var i = 0; i < 3; i++) {
      var pick = pool[_rng.nextInt(pool.length)];
      if (i > 0 && pick == chosen[i - 1] && _rng.nextDouble() < 0.75) {
        final others = pool.where((t) => t != chosen[i - 1]).toList();
        pick = others[_rng.nextInt(others.length)];
      }
      chosen.add(pick);
    }
    return chosen;
  }

  DeviceType _pickNextSpawnType() {
    final remaining = orderQueue.items.sublist(orderQueue.completedIndex);
    final missing =
        remaining.where((t) => !items.any((it) => it.type == t)).toList();
    if (missing.isNotEmpty && _rng.nextDouble() < 0.72) {
      return missing.first;
    }
    if (remaining.isNotEmpty && _rng.nextDouble() < 0.45) {
      return remaining[_rng.nextInt(remaining.length)];
    }
    return deviceList[_rng.nextInt(deviceList.length)].type;
  }

  double _getCurrentSpawnInterval() {
    final base = shiftMode == ShiftMode.quick3Min ? 4.1 : 5.2;
    final floor = shiftMode == ShiftMode.quick3Min ? 1.85 : 2.05;
    return max(floor, base - completedItems * 0.16) / beltSpeedMultiplier;
  }

  int _getTempoLevel() => min(10, 1 + (completedItems ~/ 3));

  ({String patientName, List<String> portalOptions})
      _generatePortalNameAndOptions() {
    final activeNames =
        items.map((it) => it.patientName).whereType<String>().toSet();
    final freshGroups = portalNameGroups
        .where((g) => g.any((n) => !activeNames.contains(n)))
        .toList();
    final groupPool = freshGroups.isNotEmpty ? freshGroups : portalNameGroups;
    final group = groupPool[_rng.nextInt(groupPool.length)];

    final freshInGroup =
        group.where((n) => !activeNames.contains(n)).toList();
    final targetPool = freshInGroup.isNotEmpty ? freshInGroup : group;
    final patientName = targetPool[_rng.nextInt(targetPool.length)];

    final decoys = group.where((n) => n != patientName).toList()..shuffle(_rng);
    final portalOptions = [patientName, ...decoys.take(3)]..shuffle(_rng);
    return (patientName: patientName, portalOptions: portalOptions);
  }

  DeviceItem _spawnDeviceAtBeltSlot(
    int slot,
    DeviceType type, {
    bool allowUrgent = false,
  }) {
    final pos = beltSlots[slot];
    final needsPortal = deviceMap[type]!.requiresPortalUnlink;
    final portalData = needsPortal ? _generatePortalNameAndOptions() : null;

    var makeUrgent = false;
    if (allowUrgent && phase == GamePhase.playing) {
      _spawnsSinceUrgent++;
      final hasUrgentAlready = items.any((it) => it.isUrgent);
      if (!hasUrgentAlready && _spawnsSinceUrgent >= 4) {
        makeUrgent = true;
        _spawnsSinceUrgent = 0;
      }
    }

    final item = DeviceItem(
      id: nextItemId++,
      type: type,
      stage: DeviceStage.raw,
      progress: 0,
      patientName: portalData?.patientName,
      portalOptions: portalData?.portalOptions ?? [],
      locationKind: DeviceLocationKind.belt,
      beltSlot: slot,
      x: slot == 0 ? 22 : pos.dx,
      y: pos.dy,
      scaleX: 1.2,
      scaleY: 0.8,
      isUrgent: makeUrgent,
      urgentTimeLeft: makeUrgent ? urgentItemTimeoutSeconds : 0,
    );
    items.add(item);
    if (makeUrgent) {
      _sound.playPortalPrompt();
      _addFloatingText(
        160,
        140,
        'AKUT-UTRYCKNING! 45s (2x P +15s)',
        const Color(0xFF38BDF8),
        big: true,
      );
    }
    return item;
  }

  List<DeviceItem> _getBeltItems() =>
      items.where((it) => it.locationKind == DeviceLocationKind.belt).toList();

  bool _isBeltSlotOccupied(int slot) => items.any(
        (it) =>
            it.locationKind == DeviceLocationKind.belt && it.beltSlot == slot,
      );

  void _advanceBeltItems() {
    for (var s = beltCapacity - 2; s >= 0; s--) {
      DeviceItem? item;
      for (final it in items) {
        if (it.locationKind == DeviceLocationKind.belt && it.beltSlot == s) {
          item = it;
          break;
        }
      }
      if (item != null && !_isBeltSlotOccupied(s + 1)) {
        item.beltSlot = s + 1;
      }
    }
  }

  Station? _getStationUnderPlayer() {
    Station? best;
    var bestDist = double.infinity;
    final p = Offset(player.x, player.y);
    for (final st in stations.values) {
      if (st.workZone.contains(p)) {
        final d = (p - st.rect.center).distance;
        if (d < bestDist) {
          bestDist = d;
          best = st;
        }
      }
    }
    return best;
  }

  DeviceItem? findBestPickupCandidate() {
    final Offset dirVec = switch (player.facing) {
      FacingDir.down => const Offset(0, 24),
      FacingDir.up => const Offset(0, -24),
      FacingDir.left => const Offset(-24, 0),
      FacingDir.right => const Offset(24, 0),
    };
    final focusX = player.x + dirVec.dx;
    final focusY = player.y + dirVec.dy;

    DeviceItem? best;
    var bestScore = double.infinity;

    for (final it in items) {
      if (it.locationKind == DeviceLocationKind.carried ||
          it.locationKind == DeviceLocationKind.shelf) {
        continue;
      }
      final dPlayer = sqrt(pow(player.x - it.x, 2) + pow(player.y - it.y, 2));
      if (dPlayer <= pickupRange) {
        final dFocus = sqrt(pow(focusX - it.x, 2) + pow(focusY - it.y, 2));
        var weighted = dPlayer * 0.55 + dFocus * 0.45;
        if (it.locationKind == DeviceLocationKind.station) {
          final isFinished = (it.stationId == StationId.rekond &&
                  it.stage != DeviceStage.raw) ||
              (it.stationId == StationId.packing &&
                  it.stage == DeviceStage.packed);
          if (isFinished) weighted -= 38;
        }
        if (weighted < bestScore) {
          bestScore = weighted;
          best = it;
        }
      }
    }
    return best;
  }

  List<DeviceItem> _getStationItems(Station st) {
    final out = <DeviceItem>[];
    for (final id in st.itemIds) {
      if (id != null) {
        for (final it in items) {
          if (it.id == id) {
            out.add(it);
            break;
          }
        }
      }
    }
    return out;
  }

  Offset _findSafeFloorDropPos() {
    final Offset off = switch (player.facing) {
      FacingDir.down => const Offset(0, 34),
      FacingDir.up => const Offset(0, -32),
      FacingDir.left => const Offset(-36, 6),
      FacingDir.right => const Offset(36, 6),
    };
    final solids = _getSolidRects();
    final tries = [
      off,
      const Offset(0, 30),
      const Offset(0, -28),
      const Offset(32, 0),
      const Offset(-32, 0),
      const Offset(0, 6),
    ];
    for (final t in tries) {
      final cx = (player.x + t.dx).clamp(46.0, worldW - 46.0);
      final cy = (player.y + t.dy).clamp(198.0, worldH - 36.0);
      if (!solids.any((r) => _circleIntersectsRect(cx, cy, 16, r))) {
        return Offset(cx, cy);
      }
    }
    return Offset(player.x, player.y + 8);
  }

  void _pickUpItem(DeviceItem target) {
    if (target.locationKind == DeviceLocationKind.station &&
        target.stationId != null) {
      final st = stations[target.stationId!]!;
      final idx = st.itemIds.indexOf(target.id);
      if (idx != -1) st.itemIds[idx] = null;
    } else if (target.locationKind == DeviceLocationKind.belt) {
      if (beltPaused) {
        beltPaused = false;
        beltPauseElapsed = 0;
        beltPauseWarnSecond = 0;
        spawnTimer = max(spawnTimer, _getCurrentSpawnInterval() * 0.72);
      }
    }

    target.locationKind = DeviceLocationKind.carried;
    target.beltSlot = null;
    target.stationId = null;
    player.carriedItemId = target.id;
    player.scaleX = 1.16;
    player.scaleY = 0.86;
    target.scaleX = 1.24;
    target.scaleY = 0.8;
    _sound.playPickup();
    _spawnBurst(target.x, target.y, const Color(0xFFE2E8F0), 7, 68);
    _advanceBeltItems();
    _emitHud(true);
  }

  void _handleInteract() {
    if (phoneRinging && !phoneDialogOpen && _isNearPhone()) {
      answerSupportPhone();
      return;
    }

    final carried = _getCarriedItem();
    if (carried == null) {
      if (_isNearShelf()) {
        _openShelfStorage();
        return;
      }
      final target = findBestPickupCandidate();
      if (target != null) _pickUpItem(target);
      return;
    }

    if (_isNearShelf()) {
      _storeCarriedItemInShelf(carried);
      return;
    }

    final nearbyStation = _getStationUnderPlayer();
    if (nearbyStation != null) {
      final emptyIdx = nearbyStation.itemIds.indexOf(null);
      if (emptyIdx != -1) {
        final spot = nearbyStation.itemSpots[emptyIdx];
        carried.locationKind = DeviceLocationKind.station;
        carried.stationId = nearbyStation.id;
        carried.beltSlot = null;
        carried.x = spot.dx;
        carried.y = spot.dy;
        carried.scaleX = 1.24;
        carried.scaleY = 0.78;
        nearbyStation.itemIds[emptyIdx] = carried.id;
        player.carriedItemId = null;
        player.scaleX = 0.9;
        player.scaleY = 1.1;
        _sound.playDrop();
        _spawnBurst(carried.x, carried.y + 8, const Color(0xFFCBD5E1), 8, 56);
        _emitHud(true);
        return;
      } else {
        // Swap with finished item first, otherwise closest slot
        var swapIdx = 0;
        var bestSwapScore = double.infinity;
        for (var i = 0; i < nearbyStation.itemIds.length; i++) {
          final id = nearbyStation.itemIds[i];
          if (id == null) continue;
          DeviceItem? existing;
          for (final it in items) {
            if (it.id == id) {
              existing = it;
              break;
            }
          }
          if (existing == null) continue;
          var sc = sqrt(
            pow(player.x - existing.x, 2) + pow(player.y - existing.y, 2),
          );
          final isFinished = (nearbyStation.id == StationId.rekond &&
                  existing.stage != DeviceStage.raw) ||
              (nearbyStation.id == StationId.packing &&
                  existing.stage == DeviceStage.packed);
          if (isFinished) sc -= 80;
          if (sc < bestSwapScore) {
            bestSwapScore = sc;
            swapIdx = i;
          }
        }
        final existingId = nearbyStation.itemIds[swapIdx];
        if (existingId != null) {
          DeviceItem? existing;
          for (final it in items) {
            if (it.id == existingId) {
              existing = it;
              break;
            }
          }
          if (existing != null) {
            final spot = nearbyStation.itemSpots[swapIdx];
            carried.locationKind = DeviceLocationKind.station;
            carried.stationId = nearbyStation.id;
            carried.beltSlot = null;
            carried.x = spot.dx;
            carried.y = spot.dy;
            carried.scaleX = 1.18;
            carried.scaleY = 0.84;
            nearbyStation.itemIds[swapIdx] = carried.id;

            existing.locationKind = DeviceLocationKind.carried;
            existing.stationId = null;
            player.carriedItemId = existing.id;
            player.scaleX = 1.12;
            player.scaleY = 0.88;
            _sound.playPickup();
            _emitHud(true);
            return;
          }
        }
      }
    }

    final pos = _findSafeFloorDropPos();
    carried.locationKind = DeviceLocationKind.floor;
    carried.stationId = null;
    carried.beltSlot = null;
    carried.x = pos.dx;
    carried.y = pos.dy;
    carried.scaleX = 1.22;
    carried.scaleY = 0.8;
    player.carriedItemId = null;
    player.scaleX = 0.92;
    player.scaleY = 1.08;
    _sound.playDrop();
    _spawnBurst(pos.dx, pos.dy + 8, const Color(0xFF94A3B8), 6, 48);
    _emitHud(true);
  }

  void _completeRegistration(
    DeviceItem item,
    Station station, {
    bool portalBonus = false,
  }) {
    final def = deviceMap[item.type]!;
    final wasUrgent = item.isUrgent;
    final expectedType = orderQueue.items[orderQueue.completedIndex];
    final matchesOrder = item.type == expectedType;

    // Update Verkstadsflyt combo BEFORE calculating points
    if (matchesOrder || wasUrgent) {
      comboStreak += 1;
    } else if (orderQueue.completedIndex > 0) {
      comboStreak = 0;
    }

    final baseEarned = def.basePoints + (portalBonus ? 50 : 0);
    final urgentMult = wasUrgent ? 2 : 1;
    final earned = (baseEarned * urgentMult * comboMultiplier).round();
    score += earned;
    completedItems += 1;

    final spot = station.itemSpots[0];
    final idx = station.itemIds.indexOf(item.id);
    if (idx != -1) station.itemIds[idx] = null;
    items.removeWhere((it) => it.id == item.id);

    if (wasUrgent) {
      timeExact += urgentBonusSeconds;
      timeFlash = TimeFlashKind.bonus;
      timeFlashTimer = 1.5;
      _triggerScreenFlash(const Color(0xFF38BDF8), 0.22);
      _hapticMedium();
      _spawnBurst(spot.dx, spot.dy - 14, const Color(0xFF38BDF8), 18, 150);
      _addFloatingText(
        spot.dx,
        spot.dy - 62,
        'AKUT KLAR! +${urgentBonusSeconds.toInt()}s · 2x POÄNG!',
        const Color(0xFF38BDF8),
        big: true,
      );
    }

    if (matchesOrder) {
      orderQueue.completedIndex += 1;
      if (orderQueue.completedIndex >= 3) {
        timeExact += orderBonusSeconds;
        score += 350;
        completedOrders += 1;
        orderQueue.items = _generateOrderList();
        orderQueue.completedIndex = 0;
        orderQueue.flashTimer = 1.5;
        timeFlash = TimeFlashKind.bonus;
        timeFlashTimer = 1.5;
        hitstopTimer = 0.055;
        player.scaleX = 0.84;
        player.scaleY = 1.24;
        _triggerShake(8, 0.28);
        _triggerScreenFlash(const Color(0xFF10B981), 0.22);
        _sound.playOrderBonus();
        _hapticMedium();
        const confetti = [
          Color(0xFF34D399),
          Color(0xFFFBBF24),
          Color(0xFF38BDF8),
          Color(0xFFF472B6),
          Color(0xFFA78BFA),
        ];
        for (final col in confetti) {
          _spawnBurst(spot.dx, spot.dy - 16, col, 9, 175);
        }
        _addFloatingText(
          spot.dx,
          spot.dy - 46,
          '+${orderBonusSeconds.toInt()}s! ORDER KLAR!',
          const Color(0xFF4ADE80),
          big: true,
        );
        _addFloatingText(
          spot.dx,
          spot.dy - 18,
          '+${earned + 350} P',
          const Color(0xFFFDE047),
        );
      } else {
        _sound.playRegistered();
        _hapticLight();
        _spawnBurst(spot.dx, spot.dy - 8, const Color(0xFF34D399), 14, 115);
        _spawnBurst(spot.dx, spot.dy - 12, const Color(0xFFFDE047), 6, 85);
        final multTag =
            comboMultiplier > 1.0 ? ' · ${comboMultiplier}x' : '';
        _addFloatingText(
          spot.dx,
          spot.dy - 34,
          '+$earned P (${orderQueue.completedIndex}/3)$multTag',
          const Color(0xFF4ADE80),
        );
      }
    } else if (wasUrgent) {
      // Akut-utryckning wildcard: never resets Behovslistan!
      _sound.playOrderBonus();
      _addFloatingText(
        spot.dx,
        spot.dy - 34,
        '+$earned P',
        const Color(0xFFFDE047),
      );
    } else {
      final hadStreak = orderQueue.completedIndex > 0;
      if (hadStreak) {
        orderQueue.completedIndex = 0;
        orderQueue.resetFlashTimer = 0.9;
      }
      _sound.playRegistered();
      _hapticLight();
      _spawnBurst(spot.dx, spot.dy - 8, const Color(0xFF60A5FA), 12, 95);
      _addFloatingText(
        spot.dx,
        spot.dy - 34,
        hadStreak ? '+$earned P · FÖLJD NOLLSTÄLLD' : '+$earned P',
        hadStreak ? const Color(0xFFFBBF24) : const Color(0xFF93C5FD),
      );
    }

    autoWorkStation = null;
    _emitHud(true);
  }

  void _spawnBurst(
    double x,
    double y,
    Color color,
    int count,
    double speed,
  ) {
    var spawned = 0;
    for (final p in particles) {
      if (!p.active) {
        final angle = _rng.nextDouble() * pi * 2;
        final mag = speed * (0.35 + _rng.nextDouble() * 0.75);
        p.active = true;
        p.x = x;
        p.y = y;
        p.vx = cos(angle) * mag;
        p.vy = sin(angle) * mag - 34;
        p.size = _rng.nextDouble() < 0.45 ? 5 : 3;
        p.color = color;
        p.maxLife = 0.3 + _rng.nextDouble() * 0.35;
        p.life = p.maxLife;
        p.gravity = 135;
        spawned++;
        if (spawned >= count) break;
      }
    }
  }

  void _addFloatingText(
    double x,
    double y,
    String text,
    Color color, {
    bool big = false,
  }) {
    floatingTexts.add(
      FloatingText(
        x: x.clamp(120.0, worldW - 120.0),
        y: y,
        vy: big ? -42 : -34,
        text: text,
        color: color,
        life: big ? 1.55 : 1.15,
        maxLife: big ? 1.55 : 1.15,
        big: big,
      ),
    );
  }

  void _triggerShake(double intensity, double duration) {
    shakeIntensity = max(shakeIntensity, intensity);
    shakeTime = max(shakeTime, duration);
  }

  void _triggerScreenFlash(Color color, double alpha) {
    screenFlashColor = color;
    screenFlashAlpha = alpha;
  }

  // --- Shift Clock & Breaks ---

  double _getShiftMinutes() {
    final dur = _shiftDuration;
    final progress = ((dur - timeExact) / dur).clamp(0.0, 1.0);
    return 7 * 60 + progress * 9 * 60;
  }

  String _getShiftClockLabel() {
    final totalMins = _getShiftMinutes().floor();
    final hh = totalMins ~/ 60;
    final mm = totalMins % 60;
    return '${hh.toString().padLeft(2, '0')}:${mm.toString().padLeft(2, '0')}';
  }

  double _shiftMinutesToTimeExact(double shiftMin) {
    final progress = ((shiftMin - 7 * 60) / (9 * 60)).clamp(0.0, 1.0);
    return _shiftDuration * (1 - progress);
  }

  void _startWorkBreak(WorkBreakDef brk) {
    activeBreak = brk;
    breakPhase = 'walking';
    breakElapsedReal = 0;
    portalOpen = false;
    portalWrongChoice = null;
    portalErrorTimer = 0;
    shelfOpen = false;
    phoneDialogOpen = false;
    _keysHeld.clear();
    _spaceHeld = false;
    _touchWorkHeld = false;
    _spaceJustPressed = false;
    _interactJustPressed = false;
    beltPaused = false;
    beltPauseElapsed = 0;
    beltPauseWarnSecond = 0;

    _sound.playBreakStart();
    _triggerScreenFlash(const Color(0xFFF59E0B), 0.14);
    _spawnBurst(480, 210, const Color(0xFFFDE047), 16, 95);
    _addFloatingText(
      480,
      166,
      '${brk.title}! (${brk.startLabel}–${brk.endLabel})',
      const Color(0xFFFDE047),
      big: true,
    );
    _emitHud(true);
  }

  void _finishWorkBreak() {
    final brk = activeBreak;
    if (brk == null) return;
    completedBreaks.add(brk.id);
    activeBreak = null;
    breakPhase = 'walking';
    breakElapsedReal = 0;
    player.x = 406;
    player.y = 258;
    player.facing = FacingDir.down;
    player.animState = PlayerAnimState.idle;
    player.scaleX = 0.92;
    player.scaleY = 1.1;
    spawnTimer = max(spawnTimer, 1.8 / beltSpeedMultiplier);

    _sound.playBreakEnd();
    energy = 100.0;
    _warnedTired = false;
    _spawnBurst(player.x, player.y - 12, const Color(0xFF34D399), 14, 90);
    _activateCoffeeBoost(label: 'FIKA-ENERGI! +25% FART (15s)');
  }

  void _updateActiveBreak(double dt) {
    final brk = activeBreak;
    if (brk == null) return;

    breakElapsedReal += dt;
    player.scaleX += (1 - player.scaleX) * min(1.0, dt * 14);
    player.scaleY += (1 - player.scaleY) * min(1.0, dt * 14);

    if (breakPhase == 'walking') {
      final dx = fikaSeat.dx - player.x;
      final dy = fikaSeat.dy - player.y;
      final dist = sqrt(dx * dx + dy * dy);
      final step = 255 * dt;
      if (dist <= step + 2) {
        player.x = fikaSeat.dx;
        player.y = fikaSeat.dy;
        player.facing = FacingDir.right;
        player.animState = PlayerAnimState.idle;
        player.scaleX = 1.14;
        player.scaleY = 0.86;
        breakPhase = 'sitting';
        _sound.playDrop();
        _spawnBurst(
          fikaSeat.dx + 8,
          fikaSeat.dy - 10,
          const Color(0xFFFDE68A),
          8,
          55,
        );
      } else {
        player.x += (dx / dist) * step;
        player.y += (dy / dist) * step;
        player.animState = PlayerAnimState.walk;
        player.animTimer += dt * 9;
        if (dx.abs() > dy.abs()) {
          player.facing = dx > 0 ? FacingDir.right : FacingDir.left;
        } else {
          player.facing = dy > 0 ? FacingDir.down : FacingDir.up;
        }
      }
    } else {
      player.facing = FacingDir.right;
      player.animState = PlayerAnimState.idle;
      player.animTimer += dt * 2.5;
    }

    final endTime = _shiftMinutesToTimeExact(brk.endMin);
    timeExact = max(endTime, timeExact - dt * breakClockMultiplier);

    _updateItems(dt);
    _updateParticlesAndText(dt);

    if (timeExact <= endTime + 0.01) {
      timeExact = endTime;
      _finishWorkBreak();
      return;
    }

    _emitHud(false);
  }

  void _updateConveyor(double dt) {
    if (beltEmergencyStopped) return;

    if (!beltPaused) {
      beltScroll = (beltScroll + dt * 52 * beltSpeedMultiplier) % 32;
      _advanceBeltItems();
      if (_getBeltItems().isEmpty && spawnTimer > emptyBeltMaxWaitSeconds) {
        spawnTimer = emptyBeltMaxWaitSeconds;
      }
      spawnTimer -= dt;

      if (spawnTimer <= 0) {
        final beltCount = _getBeltItems().length;
        if (beltCount < beltCapacity && !_isBeltSlotOccupied(0)) {
          _spawnDeviceAtBeltSlot(0, _pickNextSpawnType(), allowUrgent: true);
          _advanceBeltItems();
          spawnTimer = _getCurrentSpawnInterval();
        } else {
          beltPaused = true;
          beltPauseElapsed = 0;
          beltPauseWarnSecond = 0;
          _triggerShake(4.5, 0.18);
          _triggerScreenFlash(const Color(0xFFF59E0B), 0.14);
          _sound.playBeltWarning();
          _addFloatingText(
            210,
            134,
            'BAND FULLT! 10s TILL STRAFF!',
            const Color(0xFFFBBF24),
          );
          _emitHud(true);
        }
      }
    } else {
      beltPauseElapsed += dt;
      final wholeSec = beltPauseElapsed.floor();
      if (wholeSec >= 7 &&
          wholeSec < beltPauseLimitSeconds &&
          wholeSec > beltPauseWarnSecond) {
        beltPauseWarnSecond = wholeSec;
        _sound.playBeltWarning();
      }
      if (beltPauseElapsed >= beltPauseLimitSeconds) {
        beltPauseElapsed = 0;
        beltPauseWarnSecond = 0;
        beltPauseCount += 1;
        comboStreak = 0;
        timeExact = max(0, timeExact - beltPenaltySeconds);
        timeFlash = TimeFlashKind.penalty;
        timeFlashTimer = 1.6;
        hitstopTimer = 0.055;
        _triggerShake(11, 0.36);
        _triggerScreenFlash(const Color(0xFFEF4444), 0.28);
        _sound.playPenalty();
        _hapticHeavy();
        _spawnBurst(210, 178, const Color(0xFFEF4444), 22, 155);
        _addFloatingText(
          214,
          134,
          '-${beltPenaltySeconds.toInt()}s! BANDET PAUSAT 10s!',
          const Color(0xFFF87171),
          big: true,
        );
        if (timeExact <= 0) {
          _triggerGameOver(GameOverReason.time);
          return;
        }
        _emitHud(true);
      }
    }
  }

  void _updatePlayerAndWork(double dt) {
    player.scaleX += (1 - player.scaleX) * min(1.0, dt * 14);
    player.scaleY += (1 - player.scaleY) * min(1.0, dt * 14);

    double ix = _virtualMoveX;
    double iy = _virtualMoveY;
    if (_gpAnalogX != 0 || _gpAnalogY != 0) {
      ix += _gpAnalogX;
      iy += _gpAnalogY;
    } else {
      if (_gpLeft) ix -= 1;
      if (_gpRight) ix += 1;
      if (_gpUp) iy -= 1;
      if (_gpDown) iy += 1;
    }
    if (_keysHeld.contains(LogicalKeyboardKey.keyA) ||
        _keysHeld.contains(LogicalKeyboardKey.arrowLeft)) {
      ix -= 1;
    }
    if (_keysHeld.contains(LogicalKeyboardKey.keyD) ||
        _keysHeld.contains(LogicalKeyboardKey.arrowRight)) {
      ix += 1;
    }
    if (_keysHeld.contains(LogicalKeyboardKey.keyW) ||
        _keysHeld.contains(LogicalKeyboardKey.arrowUp)) {
      iy -= 1;
    }
    if (_keysHeld.contains(LogicalKeyboardKey.keyS) ||
        _keysHeld.contains(LogicalKeyboardKey.arrowDown)) {
      iy += 1;
    }

    final manualMag = sqrt(ix * ix + iy * iy);
    var usingTapWalk = false;
    if (manualMag > 0.1) {
      cancelTapMove();
      autoWorkStation = null;
      coffeeDrinkTimer = 0;
    } else if (drinkingCoffee) {
      ix = 0;
      iy = 0;
    } else if (tapMoveTarget != null) {
      final dx = tapMoveTarget!.dx - player.x;
      final dy = tapMoveTarget!.dy - player.y;
      final dist = sqrt(dx * dx + dy * dy);
      if (dist <= 8.0) {
        tapMoveTarget = null;
        _tapStuckTimer = 0;
        _executePendingTapAction();
      } else {
        ix = dx / dist;
        iy = dy / dist;
        usingTapWalk = true;
      }
    }

    final fatigueMult = isTired ? 0.65 : 1.0;
    final moveSpeed =
        playerSpeed * (coffeeBoostLeft > 0 ? 1.25 : 1.0) * fatigueMult;
    final mag = sqrt(ix * ix + iy * iy);
    final isMoving = mag > 0.1;
    if (isMoving) {
      if (mag > 1.0) {
        ix /= mag;
        iy /= mag;
      }
      if (ix.abs() > iy.abs()) {
        player.facing = ix > 0 ? FacingDir.right : FacingDir.left;
      } else {
        player.facing = iy > 0 ? FacingDir.down : FacingDir.up;
      }

      final prevX = player.x;
      final prevY = player.y;
      final solids = _getSolidRects();
      final nextX =
          (player.x + ix * moveSpeed * dt).clamp(34.0, worldW - 34.0);
      if (!solids.any((r) => _circleIntersectsRect(nextX, player.y, playerRadius, r))) {
        player.x = nextX;
      }
      final nextY =
          (player.y + iy * moveSpeed * dt).clamp(194.0, worldH - 28.0);
      if (!solids.any((r) => _circleIntersectsRect(player.x, nextY, playerRadius, r))) {
        player.y = nextY;
      }

      if (usingTapWalk) {
        final moved =
            sqrt(pow(player.x - prevX, 2) + pow(player.y - prevY, 2));
        if (moved < 0.5) {
          _tapStuckTimer += dt;
          if (_tapStuckTimer > 0.18) {
            tapMoveTarget = null;
            _tapStuckTimer = 0;
            _executePendingTapAction();
          }
        } else {
          _tapStuckTimer = 0;
        }
      }

      stepDustTimer -= dt;
      if (stepDustTimer <= 0) {
        stepDustTimer = 0.22;
        _spawnBurst(player.x, player.y + 14, const Color(0x99E2E8F0), 2, 26);
      }
    } else {
      stepDustTimer = 0;
    }

    if (_spaceJustPressed && _isNearEmergencyStop()) {
      _toggleEmergencyStop();
      _spaceJustPressed = false;
    }

    var isWorking = false;
    final station = _getStationUnderPlayer();
    if (autoWorkStation != null && station?.id != autoWorkStation) {
      autoWorkStation = null;
    }
    final autoWorkingHere =
        station != null && autoWorkStation == station.id && !isMoving;
    final workHeld = _spaceHeld || _touchWorkHeld || autoWorkingHere;
    final workSpeedMult = (coffeeBoostLeft > 0 ? 1.25 : 1.0) *
        (turboTapTimer > 0 ? 1.35 : 1.0) *
        fatigueMult;

    if (station != null && (workHeld || _spaceJustPressed)) {
      final benchItems = _getStationItems(station);
      if (benchItems.isNotEmpty) {
        if (station.id == StationId.rekond) {
          final rawItems =
              benchItems.where((it) => it.stage == DeviceStage.raw).toList();
          if (rawItems.isNotEmpty) {
            isWorking = true;
            player.animState = PlayerAnimState.clean;
            final batchDur = rekondDuration + (rawItems.length - 1) * 0.36;
            final step = (dt * workSpeedMult) / batchDur;
            workSoundTimer -= dt;
            if (workSoundTimer <= 0) {
              workSoundTimer = 0.2;
              _sound.playRekondTick();
              for (final it in rawItems) {
                _spawnBurst(it.x, it.y - 10, const Color(0xFF7DD3FC), 3, 62);
                _spawnBurst(it.x, it.y - 6, const Color(0xFFFFFFFF), 2, 48);
              }
            }
            var finishedNow = 0;
            for (final it in rawItems) {
              it.progress = min(1.0, it.progress + step);
              if (it.progress >= 1.0) {
                it.stage = DeviceStage.cleaned;
                it.progress = 0;
                it.scaleX = 1.26;
                it.scaleY = 0.76;
                score += 25;
                finishedNow++;
                _spawnBurst(it.x, it.y - 8, const Color(0xFF38BDF8), 12, 105);
                _spawnBurst(it.x, it.y - 12, const Color(0xFFE0F2FE), 6, 85);
              }
            }
            if (finishedNow > 0) {
              _sound.playStepComplete();
              _hapticMedium();
              if (benchItems.every((it) => it.stage != DeviceStage.raw)) {
                autoWorkStation = null;
              }
              _addFloatingText(
                station.rect.center.dx,
                station.rect.top - 12,
                finishedNow > 1 ? 'REKOND KLAR! x$finishedNow' : 'REKOND KLAR!',
                const Color(0xFF38BDF8),
                big: finishedNow > 1,
              );
              _emitHud(true);
            }
          } else if (_spaceJustPressed) {
            _sound.playError();
            final first = benchItems.first;
            _addFloatingText(
              station.rect.center.dx,
              station.rect.top - 12,
              first.stage == DeviceStage.cleaned
                  ? 'TILL PACKNINGSBÄNKEN!'
                  : 'TILL DATORN!',
              const Color(0xFFFBBF24),
            );
          }
        } else if (station.id == StationId.packing) {
          final cleanedItems = benchItems
              .where((it) => it.stage == DeviceStage.cleaned)
              .toList();
          if (cleanedItems.isNotEmpty) {
            isWorking = true;
            player.animState = PlayerAnimState.pack;
            final batchDur = packingDuration + (cleanedItems.length - 1) * 0.38;
            final step = (dt * workSpeedMult) / batchDur;
            workSoundTimer -= dt;
            if (workSoundTimer <= 0) {
              workSoundTimer = 0.22;
              _sound.playPackTick();
              for (final it in cleanedItems) {
                _spawnBurst(it.x, it.y - 10, const Color(0xFFF0D8B1), 3, 72);
                _spawnBurst(it.x, it.y - 6, const Color(0xFFFBBF24), 2, 54);
              }
            }
            var finishedNow = 0;
            for (final it in cleanedItems) {
              it.progress = min(1.0, it.progress + step);
              if (it.progress >= 1.0) {
                it.stage = DeviceStage.packed;
                it.progress = 0;
                it.scaleX = 1.26;
                it.scaleY = 0.76;
                score += 35;
                finishedNow++;
                _spawnBurst(it.x, it.y - 8, const Color(0xFFF59E0B), 12, 110);
                _spawnBurst(it.x, it.y - 12, const Color(0xFFFEF08A), 6, 85);
              }
            }
            if (finishedNow > 0) {
              _sound.playStepComplete();
              _hapticMedium();
              if (benchItems.every((it) => it.stage != DeviceStage.cleaned)) {
                autoWorkStation = null;
              }
              _addFloatingText(
                station.rect.center.dx,
                station.rect.top - 18,
                finishedNow > 1
                    ? 'PACKNING KLAR! x$finishedNow'
                    : 'PACKNING KLAR!',
                const Color(0xFFFBBF24),
                big: finishedNow > 1,
              );
              _emitHud(true);
            }
          } else if (_spaceJustPressed) {
            _sound.playError();
            final first = benchItems.first;
            _addFloatingText(
              station.rect.center.dx,
              station.rect.top - 18,
              first.stage == DeviceStage.raw ? 'REKONDA FÖRST!' : 'TILL DATORN!',
              const Color(0xFFF87171),
            );
          }
        } else if (station.id == StationId.computer) {
          final item = benchItems.first;
          final spot = station.itemSpots.first;
          if (item.stage == DeviceStage.packed) {
            isWorking = true;
            player.animState = PlayerAnimState.computer;
            item.progress =
                min(1.0, item.progress + (dt * workSpeedMult) / computerDuration);
            workSoundTimer -= dt;
            if (workSoundTimer <= 0) {
              workSoundTimer = 0.14;
              _sound.playComputerTick();
              _spawnBurst(
                station.rect.left + 56,
                station.rect.top + 2,
                const Color(0xFF34D399),
                4,
                58,
              );
            }
            if (item.progress >= 1.0) {
              item.progress = 0;
              if (deviceMap[item.type]!.requiresPortalUnlink) {
                item.stage = DeviceStage.portalPending;
                if (item.patientName == null || item.portalOptions.length < 4) {
                  final data = _generatePortalNameAndOptions();
                  item.patientName = data.patientName;
                  item.portalOptions = data.portalOptions;
                }
                item.scaleX = 1.24;
                item.scaleY = 0.78;
                _sound.playPortalPrompt();
                _spawnBurst(
                  station.rect.left + 56,
                  station.rect.top + 2,
                  const Color(0xFF38BDF8),
                  14,
                  100,
                );
                _addFloatingText(
                  station.rect.left + 110,
                  station.rect.top - 34,
                  'BRUKARE: ${item.patientName!.toUpperCase()}',
                  const Color(0xFF38BDF8),
                );
                _openPortalTerminal();
                autoWorkStation = null;
              } else {
                _completeRegistration(item, station, portalBonus: false);
              }
            }
          } else if (item.stage == DeviceStage.portalPending) {
            if (_spaceJustPressed) {
              isWorking = true;
              player.animState = PlayerAnimState.computer;
              if (item.patientName == null || item.portalOptions.length < 4) {
                final data = _generatePortalNameAndOptions();
                item.patientName = data.patientName;
                item.portalOptions = data.portalOptions;
              }
              _sound.playPortalPrompt();
              _openPortalTerminal();
            }
          } else if (_spaceJustPressed) {
            _sound.playError();
            _addFloatingText(
              spot.dx,
              spot.dy - 34,
              item.stage == DeviceStage.raw ? 'REKONDA FÖRST!' : 'PACKA FÖRST!',
              const Color(0xFFF87171),
            );
          }
        }
      }
    }

    if (!isWorking) {
      player.animState =
          isMoving ? PlayerAnimState.walk : PlayerAnimState.idle;
      workSoundTimer = 0;
    }

    player.animTimer += dt * (isWorking ? 7 : (isMoving ? 8.5 : 2.5));
  }

  void _openPortalTerminal() {
    portalOpen = true;
    menuFocusNotifier.value = 0;
    portalWrongChoice = null;
    portalErrorTimer = 0;
    _keysHeld.clear();
    _spaceHeld = false;
    _touchWorkHeld = false;
    _spaceJustPressed = false;
    _interactJustPressed = false;
    _emitHud(true);
  }

  void _updateItems(double dt) {
    for (final it in items) {
      it.scaleX += (1 - it.scaleX) * min(1.0, dt * 12);
      it.scaleY += (1 - it.scaleY) * min(1.0, dt * 12);

      if (it.locationKind == DeviceLocationKind.belt && it.beltSlot != null) {
        final target = beltSlots[it.beltSlot!];
        it.x += (target.dx - it.x) * min(1.0, dt * 7 * beltSpeedMultiplier);
        it.y += (target.dy - it.y) * min(1.0, dt * 7 * beltSpeedMultiplier);
      } else if (it.locationKind == DeviceLocationKind.carried) {
        it.x = player.x;
        it.y = player.y - 48;
      }
    }
  }

  void _updateParticlesAndText(double dt) {
    for (final p in particles) {
      if (!p.active) continue;
      p.life -= dt;
      if (p.life <= 0) {
        p.active = false;
        continue;
      }
      p.vy += p.gravity * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
    }

    for (var i = floatingTexts.length - 1; i >= 0; i--) {
      final ft = floatingTexts[i];
      ft.life -= dt;
      ft.y += ft.vy * dt;
      if (ft.life <= 0) {
        floatingTexts.removeAt(i);
      }
    }
  }

  String? _computeActivePrompt() {
    if (phase != GamePhase.playing) return null;

    if (phoneRinging && !phoneDialogOpen && _isNearPhone()) {
      final secs = max(1, phoneRingTimeLeft.ceil());
      return '[E] / Tryck: Svara i supporttelefonen (${secs}s kvar!)';
    }

    final nearEstop = _isNearEmergencyStop();
    final carried = _getCarriedItem();
    final station = _getStationUnderPlayer();

    if (nearEstop) {
      final estopHint = beltEmergencyStopped
          ? '[Mellanslag]: Släpp NÖDSTOPP (starta bandet)'
          : '[Mellanslag]: Tryck NÖDSTOPP (pausa bandet utan straff)';
      if (carried == null) {
        final candidate = findBestPickupCandidate();
        if (candidate != null) {
          return '$estopHint · [E]: Plocka ${deviceMap[candidate.type]!.shortName}';
        }
      }
      return estopHint;
    }

    if (_isNearShelf()) {
      final shelfCount = _getShelfItems().length;
      if (carried != null) {
        return '[E] / Tryck: Lägg ${deviceMap[carried.type]!.shortName} i Mellanlager ($shelfCount st)';
      }
      return '[E] / Tryck: Öppna Mellanlager ($shelfCount st)';
    }

    if (carried != null) {
      if (station != null) {
        final used = station.itemIds.where((id) => id != null).length;
        final maxSlots = station.itemIds.length;
        return used < maxSlots
            ? '[E]: Lägg på ${station.label}${maxSlots > 1 ? ' ($used/$maxSlots)' : ''}'
            : '[E]: Byt produkt vid ${station.label}';
      }
      return 'Bär ${deviceMap[carried.type]!.shortName} · [E]: Lägg på golvet';
    }

    if (station != null) {
      final benchItems = _getStationItems(station);
      if (benchItems.isNotEmpty) {
        if (station.id == StationId.rekond) {
          final rawCount =
              benchItems.where((x) => x.stage == DeviceStage.raw).length;
          if (rawCount > 0) {
            return 'Håll [Mellanslag]: Rekonda${rawCount > 1 ? ' $rawCount st' : ''} · [E]: Plocka upp';
          }
        }
        if (station.id == StationId.packing) {
          final cleanedCount =
              benchItems.where((x) => x.stage == DeviceStage.cleaned).length;
          if (cleanedCount > 0) {
            return 'Håll [Mellanslag]: Packa${cleanedCount > 1 ? ' $cleanedCount st' : ''} · [E]: Plocka upp';
          }
        }
        if (station.id == StationId.computer) {
          final it = benchItems.first;
          if (it.stage == DeviceStage.packed) {
            return 'Håll [Mellanslag]: Registrera · [E]: Plocka upp';
          }
          if (it.stage == DeviceStage.portalPending) {
            final nameLabel =
                it.patientName != null ? ' (${it.patientName})' : '';
            return 'Tryck [Mellanslag]: Öppna leverantörsportalen$nameLabel';
          }
        }
        return '[E]: Plocka upp ${deviceMap[benchItems.first.type]!.shortName}';
      }
    }

    final candidate = findBestPickupCandidate();
    if (candidate != null) {
      return '[E]: Plocka upp ${deviceMap[candidate.type]!.shortName}';
    }

    return null;
  }

  PortalPromptState? _buildPortalPrompt() {
    if (phase != GamePhase.playing || !portalOpen) return null;
    final item = _getPortalPendingComputerItem();
    if (item == null || item.patientName == null) return null;
    return PortalPromptState(
      itemId: item.id,
      deviceType: item.type,
      patientName: item.patientName!,
      options: item.portalOptions,
      errorFlash: portalErrorTimer > 0,
      wrongChoice: portalWrongChoice,
    );
  }

  HudSnapshot _buildHudSnapshot() {
    final carried = _getCarriedItem();
    final shelfItems = _getShelfItems()
        .map(
          (it) => ShelfItemSummary(
            id: it.id,
            type: it.type,
            stage: it.stage,
            patientName: it.patientName,
          ),
        )
        .toList();

    final shiftClockLabel = _getShiftClockLabel();
    ActiveBreakState? activeBreakState;
    if (activeBreak != null) {
      final span = max(1.0, activeBreak!.endMin - activeBreak!.startMin);
      final frac =
          ((_getShiftMinutes() - activeBreak!.startMin) / span).clamp(0.0, 1.0);
      activeBreakState = ActiveBreakState(
        id: activeBreak!.id,
        title: activeBreak!.title,
        subtitle: activeBreak!.subtitle,
        startLabel: activeBreak!.startLabel,
        endLabel: activeBreak!.endLabel,
        progress: frac,
      );
    }

    return HudSnapshot(
      phase: phase,
      timeRemaining: timeExact.ceil(),
      timeExact: timeExact,
      score: score,
      completedItems: completedItems,
      completedOrders: completedOrders,
      beltPauseCount: beltPauseCount,
      beltPaused: beltPaused,
      beltEmergencyStopped: beltEmergencyStopped,
      beltPauseElapsed: beltPauseElapsed,
      beltOccupancy: _getBeltItems().length,
      beltCapacity: beltCapacity,
      orderItems: List<DeviceType>.from(orderQueue.items),
      orderCompletedIndex: orderQueue.completedIndex,
      orderBonusFlash: orderQueue.flashTimer > 0,
      orderResetFlash: orderQueue.resetFlashTimer > 0,
      timeFlash: timeFlash,
      carriedDevice: carried?.type,
      carriedStage: carried?.stage,
      activePrompt: activeBreak != null ? null : _computeActivePrompt(),
      portalPrompt: _buildPortalPrompt(),
      shelfOpen: shelfOpen,
      shelfItems: shelfItems,
      shiftClockLabel: shiftClockLabel,
      activeBreak: activeBreakState,
      incidentReports: incidentReports,
      maxIncidentReports: maxIncidentReports,
      gameOverReason: gameOverReason,
      phoneRinging: phoneRinging,
      phoneRingTimeLeft: phoneRingTimeLeft,
      supportCall: phoneDialogOpen ? activePhoneCall : null,
      tempoLevel: _getTempoLevel(),
      shiftMode: shiftMode,
      comboStreak: comboStreak,
      comboMultiplier: comboMultiplier,
      coffeeBoostLeft: coffeeBoostLeft,
      coffeePotReady: coffeePotReady,
      hasActiveUrgent: items.any((it) => it.isUrgent),
      energy: energy,
      isTired: isTired,
      drinkingCoffee: drinkingCoffee,
    );
  }

  void _emitHud(bool force) {
    final snap = _buildHudSnapshot();
    final portalKey = snap.portalPrompt != null
        ? '${snap.portalPrompt!.itemId}:${snap.portalPrompt!.errorFlash}:${snap.portalPrompt!.wrongChoice}'
        : '-';
    final shelfKey =
        '${snap.shelfOpen}:${snap.shelfItems.map((s) => '${s.id}-${s.stage.index}').join(',')}';
    final breakKey = snap.activeBreak != null
        ? '${snap.activeBreak!.id}:${(snap.activeBreak!.progress * 50).round()}'
        : '-';
    final phoneKey =
        '${snap.phoneRinging}:${snap.phoneRingTimeLeft.ceil()}:${snap.supportCall?.caseId}';

    final hash = [
      snap.phase.index,
      snap.timeRemaining,
      snap.shiftClockLabel,
      snap.score,
      snap.completedItems,
      snap.completedOrders,
      snap.beltPauseCount,
      snap.beltPaused,
      snap.beltEmergencyStopped,
      snap.beltPaused ? (snap.beltPauseElapsed * 2).floor() : 0,
      snap.beltOccupancy,
      snap.orderItems.map((e) => e.index).join(','),
      snap.orderCompletedIndex,
      snap.orderBonusFlash,
      snap.orderResetFlash,
      snap.timeFlash.index,
      snap.carriedDevice?.index ?? -1,
      snap.carriedStage?.index ?? -1,
      snap.activePrompt ?? '-',
      portalKey,
      shelfKey,
      breakKey,
      snap.incidentReports,
      snap.gameOverReason?.index ?? -1,
      phoneKey,
      snap.tempoLevel,
      snap.shiftMode.index,
      snap.comboStreak,
      snap.coffeeBoostLeft.ceil(),
      snap.coffeePotReady,
      snap.hasActiveUrgent,
      snap.energy.round(),
      snap.isTired,
      snap.drinkingCoffee,
    ].join('|');

    if (force || hash != _lastHudHash) {
      _lastHudHash = hash;
      hudNotifier.value = snap;
    }
  }

  StationId? getRecommendedStationForCarried() {
    if (phase != GamePhase.playing) return null;
    final carried = _getCarriedItem();
    if (carried == null) return null;
    if (carried.stage == DeviceStage.raw) return StationId.rekond;
    if (carried.stage == DeviceStage.cleaned) return StationId.packing;
    if (carried.stage == DeviceStage.packed) return StationId.computer;
    return null;
  }
}

// ============================================================================
// 2.5D DEPTH-SORTED FLAME WORKSHOP RENDERER (960 x 540)
// ============================================================================

class _WorkshopRendererComponent extends PositionComponent with TapCallbacks {
  _WorkshopRendererComponent(this.g)
      : super(position: Vector2.zero(), size: Vector2(worldW, worldH));

  final HmcGame g;
  final Paint _imgPaint = Paint()..filterQuality = FilterQuality.medium;
  final Map<String, TextPainter> _textCache = {};

  @override
  void onRemove() {
    for (final tp in _textCache.values) {
      tp.dispose();
    }
    _textCache.clear();
    super.onRemove();
  }

  @override
  void onTapDown(TapDownEvent event) {
    g.handleBoardTap(Offset(event.localPosition.x, event.localPosition.y));
  }

  @override
  void render(Canvas canvas) {
    canvas.save();

    if (g.shakeTime > 0 && g.shakeIntensity > 0) {
      final ox = (g._rng.nextDouble() * 2 - 1) * g.shakeIntensity;
      final oy = (g._rng.nextDouble() * 2 - 1) * g.shakeIntensity;
      canvas.translate(ox.roundToDouble(), oy.roundToDouble());
    }

    _drawWorkshopBackdrop(canvas);
    _drawAnalogWallClock(canvas);
    _drawFloorGuides(canvas);
    _drawTapMoveMarker(canvas);

    final drawables = <_DrawableEntry>[
      _DrawableEntry(beltRect.bottom - 2, _drawConveyorBelt),
      _DrawableEntry(beltRect.bottom + 6, _drawEmergencyStopPedestal),
      _DrawableEntry(
        g.stations[StationId.rekond]!.rect.bottom - 4,
        _drawRekondBench,
      ),
      _DrawableEntry(
        g.stations[StationId.packing]!.rect.bottom - 4,
        _drawPackingBench,
      ),
      _DrawableEntry(
        g.stations[StationId.computer]!.rect.bottom - 4,
        _drawComputerStation,
      ),
    ];

    final pickupTarget =
        g.phase == GamePhase.playing && g.player.carriedItemId == null
            ? g.findBestPickupCandidate()
            : null;

    for (final item in g.items) {
      if (item.locationKind == DeviceLocationKind.carried ||
          item.locationKind == DeviceLocationKind.shelf) {
        continue;
      }
      final sortY = switch (item.locationKind) {
        DeviceLocationKind.belt => beltRect.bottom + 4,
        DeviceLocationKind.station =>
          g.stations[item.stationId!]!.rect.bottom + 2,
        _ => item.y + 18,
      };
      drawables.add(
        _DrawableEntry(
          sortY,
          (c) => _drawDeviceItem(c, item, pickupTarget?.id == item.id),
        ),
      );
    }

    drawables.add(
      _DrawableEntry(g.player.y + 16, (c) {
        _drawPlayer(c);
        if (g.player.carriedItemId != null && g.activeBreak == null) {
          final carried = g._getCarriedItem();
          if (carried != null) _drawDeviceItem(c, carried, false);
        }
      }),
    );

    drawables.sort((a, b) => a.sortY.compareTo(b.sortY));
    for (final d in drawables) {
      d.draw(canvas);
    }

    _drawStorageShelfOverlay(canvas);
    _drawStationOverlays(canvas);
    _drawFikaSteamAndAtmosphere(canvas);
    _drawParticles(canvas);
    _drawFloatingTexts(canvas);

    if (g.screenFlashColor != null && g.screenFlashAlpha > 0.01) {
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, worldW, worldH),
        Paint()
          ..color = g.screenFlashColor!.withValues(alpha: g.screenFlashAlpha),
      );
    }

    canvas.restore();
  }

  void _drawImageRect(Canvas canvas, ui.Image img, Rect dst) {
    final src = Rect.fromLTWH(
      0,
      0,
      img.width.toDouble(),
      img.height.toDouble(),
    );
    canvas.drawImageRect(img, src, dst, _imgPaint);
  }

  void _drawText(
    Canvas canvas,
    String text,
    double cx,
    double cy, {
    required double fontSize,
    required Color color,
    bool shadow = false,
    bool pill = false,
  }) {
    final key = '$text|${fontSize.toStringAsFixed(1)}|${color.toARGB32()}|$shadow';
    var tp = _textCache[key];
    if (tp == null) {
      if (_textCache.length > 140) {
        for (final old in _textCache.values) {
          old.dispose();
        }
        _textCache.clear();
      }
      tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            fontFamily: 'monospace',
            color: color,
            shadows: shadow
                ? const [
                    Shadow(color: Color(0xFF040914), offset: Offset(1.5, 1.5)),
                    Shadow(color: Color(0xFF040914), offset: Offset(-1.5, -1.5)),
                    Shadow(color: Color(0xFF040914), offset: Offset(1.5, -1.5)),
                    Shadow(color: Color(0xFF040914), offset: Offset(-1.5, 1.5)),
                  ]
                : null,
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout();
      _textCache[key] = tp;
    }

    if (pill) {
      const padX = 7.0;
      const padY = 3.0;
      final bgRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, cy),
          width: tp.width + padX * 2,
          height: tp.height + padY * 2,
        ),
        const Radius.circular(4),
      );
      canvas.drawRRect(bgRect, Paint()..color = const Color(0xD906101E));
    }

    tp.paint(canvas, Offset(cx - tp.width / 2, cy - tp.height / 2));
  }

  void _drawWorkshopBackdrop(Canvas canvas) {
    final bg = g.workshopBgImg;
    if (bg != null) {
      _drawImageRect(canvas, bg, const Rect.fromLTWH(0, 0, worldW, worldH));
    } else {
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, worldW, 186),
        Paint()..color = const Color(0xFF1E324A),
      );
      canvas.drawRect(
        const Rect.fromLTWH(0, 186, worldW, worldH - 186),
        Paint()..color = const Color(0xFF7B8794),
      );
    }
  }

  void _drawAnalogWallClock(Canvas canvas) {
    final dur = g._shiftDuration;
    final progress = ((dur - g.timeExact) / dur).clamp(0.0, 1.0);
    final totalShiftMinutes = (7 + progress * 9) * 60;
    final minuteVal = totalShiftMinutes % 60;
    final hourVal = (totalShiftMinutes / 60) % 12;

    final minuteAngle = (minuteVal / 60) * pi * 2 - pi / 2;
    final hourAngle = (hourVal / 12) * pi * 2 - pi / 2;

    final c = wallClockCenter;
    const r = wallClockRadius;

    canvas.drawCircle(c, r, Paint()..color = const Color(0xFFF8FAFC));
    canvas.drawCircle(
      c,
      r - 0.5,
      Paint()
        ..color = const Color(0xFFCBD5E1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    for (var h = 0; h < 12; h++) {
      final ang = (h / 12) * pi * 2 - pi / 2;
      final isCard = h % 3 == 0;
      final innerR = isCard ? r - 4.2 : r - 2.8;
      final outerR = r - 1.2;
      canvas.drawLine(
        Offset(c.dx + cos(ang) * innerR, c.dy + sin(ang) * innerR),
        Offset(c.dx + cos(ang) * outerR, c.dy + sin(ang) * outerR),
        Paint()
          ..color =
              isCard ? const Color(0xFF0F172A) : const Color(0xFF475569)
          ..strokeWidth = isCard ? 1.6 : 1.0,
      );
    }

    canvas.drawLine(
      c,
      Offset(c.dx + cos(hourAngle) * 8.2, c.dy + sin(hourAngle) * 8.2),
      Paint()
        ..color = const Color(0xFF0F172A)
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      c,
      Offset(c.dx + cos(minuteAngle) * 12.2, c.dy + sin(minuteAngle) * 12.2),
      Paint()
        ..color = const Color(0xFF1E293B)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(c, 1.8, Paint()..color = const Color(0xFFDC2626));
  }

  void _drawFloorGuides(Canvas canvas) {
    final stepPulse = (g.worldClock * 3.5).floor() % 3;
    void drawChevron(double x, double y, String dir, bool lit) {
      final paint = Paint()
        ..color = lit ? const Color(0xB8FDE047) : const Color(0x380F172A);
      if (dir == 'right') {
        canvas.drawRect(Rect.fromLTWH(x, y - 5, 4, 3), paint);
        canvas.drawRect(Rect.fromLTWH(x + 3, y - 2, 4, 4), paint);
        canvas.drawRect(Rect.fromLTWH(x, y + 2, 4, 3), paint);
      } else if (dir == 'down') {
        canvas.drawRect(Rect.fromLTWH(x - 5, y, 3, 4), paint);
        canvas.drawRect(Rect.fromLTWH(x - 2, y + 3, 4, 4), paint);
        canvas.drawRect(Rect.fromLTWH(x + 2, y, 3, 4), paint);
      } else {
        canvas.drawRect(Rect.fromLTWH(x + 3, y - 5, 4, 3), paint);
        canvas.drawRect(Rect.fromLTWH(x, y - 2, 4, 4), paint);
        canvas.drawRect(Rect.fromLTWH(x + 3, y + 2, 4, 3), paint);
      }
    }

    for (var i = 0; i < 3; i++) {
      drawChevron(524 + i * 14, 294, 'right', stepPulse == i);
      drawChevron(654, 296 + i * 14, 'down', stepPulse == i);
      drawChevron(562 - i * 16, 396, 'left', stepPulse == i);
    }
  }

  void _drawTapMoveMarker(Canvas canvas) {
    final target = g.tapMoveTarget;
    if (target == null || g.phase != GamePhase.playing) return;
    final pulse = 0.5 + 0.5 * sin(g.worldClock * 9);
    final radius = 9.0 + pulse * 4.0;
    canvas.drawCircle(
      target,
      radius,
      Paint()
        ..color = const Color(0xFF38BDF8).withValues(alpha: 0.7 - pulse * 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    canvas.drawCircle(
      target,
      3.5,
      Paint()..color = const Color(0xCCFDE047),
    );
  }

  void _drawConveyorBelt(Canvas canvas) {
    const dr = conveyorDrawRect;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(dr.center.dx, dr.bottom - 4),
        width: dr.width * 0.9,
        height: 18,
      ),
      Paint()..color = const Color(0x57080E1A),
    );

    if (g.beltPaused && !g.beltEmergencyStopped) {
      final warnPulse = 0.24 + sin(g.worldClock * 8).abs() * 0.24;
      canvas.drawCircle(
        Offset(beltRect.right - 24, beltRect.top + 26),
        100,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFEF4444).withValues(alpha: warnPulse),
              const Color(0x00EF4444),
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(beltRect.right - 24, beltRect.top + 26),
              radius: 100,
            ),
          ),
      );
    }

    if (g.conveyorImg != null) {
      _drawImageRect(canvas, g.conveyorImg!, dr);
      final beltX = dr.left + 76;
      const beltW = 194.0;
      final beltY = dr.top + 30;
      const beltH = 26.0;
      final scroll = g.beltScroll.floor();
      final slatPaint = Paint()
        ..color = g.beltEmergencyStopped
            ? const Color(0x29FACC15)
            : g.beltPaused
                ? const Color(0x33EF4444)
                : const Color(0x2994A3B8);
      for (var x = beltX + (scroll % 24); x < beltX + beltW - 4; x += 24) {
        canvas.drawRect(Rect.fromLTWH(x, beltY, 4, beltH), slatPaint);
      }
    }

    final blink = (g.worldClock * 8).floor() % 2 == 0;
    final beaconColor = g.beltEmergencyStopped
        ? (blink ? const Color(0xFFFACC15) : const Color(0xFFCA8A04))
        : g.beltPaused
            ? (blink ? const Color(0xFFEF4444) : const Color(0xFFF97316))
            : const Color(0xFF22C55E);
    final bx = dr.right - 42;
    final by = dr.top + 4;
    canvas.drawRect(
      Rect.fromLTWH(bx - 2, by - 2, 16, 16),
      Paint()..color = const Color(0xFF091322),
    );
    canvas.drawRect(
      Rect.fromLTWH(bx, by, 12, 12),
      Paint()..color = beaconColor,
    );
    canvas.drawRect(
      Rect.fromLTWH(bx + 2, by + 2, 4, 4),
      Paint()..color = const Color(0x8CFFFFFF),
    );

    if (g.beltEmergencyStopped) {
      const barW = 176.0;
      final barX = (dr.center.dx - barW / 2).roundToDouble();
      final barY = dr.top - 20;
      canvas.drawRect(
        Rect.fromLTWH(barX - 1, barY - 1, barW + 2, 22),
        Paint()..color = const Color(0xFF091322),
      );
      canvas.drawRect(
        Rect.fromLTWH(barX, barY, barW, 20),
        Paint()..color = const Color(0xFF713F12),
      );
      canvas.drawRect(
        Rect.fromLTWH(barX, barY, barW, 2.5),
        Paint()..color = const Color(0xFFFACC15),
      );
      _drawText(
        canvas,
        'NÖDSTOPP · PAUSAT',
        barX + barW / 2,
        barY + 11,
        fontSize: 11,
        color: const Color(0xFFFEF08A),
      );
    } else if (g.beltPaused) {
      final secsLeft = max(0, (beltPauseLimitSeconds - g.beltPauseElapsed).ceil());
      final frac = (g.beltPauseElapsed / beltPauseLimitSeconds).clamp(0.0, 1.0);
      const barW = 180.0;
      final barX = (dr.center.dx - barW / 2).roundToDouble();
      final barY = dr.top - 20;
      canvas.drawRect(
        Rect.fromLTWH(barX - 1, barY - 1, barW + 2, 22),
        Paint()..color = const Color(0xFF091322),
      );
      canvas.drawRect(
        Rect.fromLTWH(barX, barY, barW, 20),
        Paint()..color = const Color(0xFF2A1218),
      );
      canvas.drawRect(
        Rect.fromLTWH(barX, barY, barW * frac, 20),
        Paint()
          ..color = secsLeft <= 3
              ? (blink ? const Color(0xFFEF4444) : const Color(0xFFF97316))
              : const Color(0xFFF59E0B),
      );
      _drawText(
        canvas,
        'PAUSAD ${secsLeft}s -> -10s',
        barX + barW / 2,
        barY + 11,
        fontSize: 11,
        color: Colors.white,
        shadow: true,
      );
    }
  }

  void _drawEmergencyStopPedestal(Canvas canvas) {
    const r = estopRect;
    final cx = r.center.dx;
    final near = g.phase == GamePhase.playing && g._isNearEmergencyStop();
    final engaged = g.beltEmergencyStopped;
    final urgent = g.beltPaused && !engaged;
    final pulse = 0.55 + sin(g.worldClock * 8) * 0.45;

    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, r.bottom + 1), width: 36, height: 12),
      Paint()..color = const Color(0x61080E1A),
    );

    if (near || urgent || engaged) {
      final col = engaged
          ? const Color(0xFFFACC15).withValues(alpha: 0.55 + pulse * 0.4)
          : urgent
              ? const Color(0xFFEF4444).withValues(alpha: 0.55 + pulse * 0.4)
              : const Color(0xFFFACC15).withValues(alpha: 0.45 + pulse * 0.35);
      canvas.drawRect(
        Rect.fromLTWH(r.left - 3, r.top - 10, r.width + 6, r.height + 14),
        Paint()
          ..color = col
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }

    // Steel base & post
    canvas.drawRect(
      Rect.fromLTWH(cx - 14, r.top + 32, 28, 10),
      Paint()..color = const Color(0xFF0B1322),
    );
    canvas.drawRect(
      Rect.fromLTWH(cx - 12, r.top + 34, 24, 6),
      Paint()..color = const Color(0xFF475569),
    );
    canvas.drawRect(
      Rect.fromLTWH(cx - 6, r.top + 14, 12, 20),
      Paint()..color = const Color(0xFF0B1322),
    );
    canvas.drawRect(
      Rect.fromLTWH(cx - 4, r.top + 15, 8, 18),
      Paint()..color = const Color(0xFF64748B),
    );

    // Yellow control box
    canvas.drawRect(
      Rect.fromLTWH(r.left, r.top - 4, r.width, 22),
      Paint()..color = const Color(0xFF0B1322),
    );
    canvas.drawRect(
      Rect.fromLTWH(r.left + 2, r.top - 2, r.width - 4, 18),
      Paint()..color = const Color(0xFFEAB308),
    );
    canvas.drawRect(
      Rect.fromLTWH(r.left + 2, r.top - 2, r.width - 4, 4),
      Paint()..color = const Color(0xFFFEF08A),
    );

    // Red mushroom cap
    final capY = engaged ? r.top - 8 : r.top - 13;
    final capH = engaged ? 7.0 : 10.0;
    canvas.drawRect(
      Rect.fromLTWH(cx - 12, capY - 2, 24, capH + 4),
      Paint()..color = const Color(0xFF0B1322),
    );
    canvas.drawRect(
      Rect.fromLTWH(cx - 10, capY, 20, capH),
      Paint()
        ..color = engaged ? const Color(0xFFB91C1C) : const Color(0xFFEF4444),
    );
    canvas.drawRect(
      Rect.fromLTWH(cx - 8, capY + 1, 14, 3),
      Paint()
        ..color = engaged ? const Color(0xFFEF4444) : const Color(0xFFFCA5A5),
    );

    // Label plaque
    final labelText = engaged ? 'STOPPAD' : 'NÖDSTOPP';
    const labelW = 74.0;
    const labelH = 19.0;
    final labelX = max(conveyorDrawRect.right - 2, cx - labelW / 2);
    final labelY = r.bottom + 5;
    canvas.drawRect(
      Rect.fromLTWH(labelX - 1, labelY - 1, labelW + 2, labelH + 2),
      Paint()..color = const Color(0xFF091322),
    );
    canvas.drawRect(
      Rect.fromLTWH(labelX, labelY, labelW, labelH),
      Paint()..color = const Color(0xFF0F172A),
    );
    canvas.drawRect(
      Rect.fromLTWH(labelX, labelY, labelW, 2),
      Paint()
        ..color = engaged ? const Color(0xFFFACC15) : const Color(0xFFEF4444),
    );
    _drawText(
      canvas,
      labelText,
      labelX + labelW / 2,
      labelY + 10.5,
      fontSize: 9.5,
      color: engaged ? const Color(0xFFFEF08A) : Colors.white,
    );

    if (near || urgent) {
      final bounce = (sin(g.worldClock * 8) * 3).roundToDouble();
      final pillW = engaged ? 82.0 : 92.0;
      final px = cx - pillW / 2;
      final py = r.top - 34 + bounce;
      canvas.drawRect(
        Rect.fromLTWH(px - 1, py - 1, pillW + 2, 16),
        Paint()..color = const Color(0xFF091322),
      );
      canvas.drawRect(
        Rect.fromLTWH(px, py, pillW, 14),
        Paint()
          ..color = engaged ? const Color(0xFFEAB308) : const Color(0xFFEF4444),
      );
      _drawText(
        canvas,
        engaged ? '[SPACE] STARTA' : '[SPACE] STOPP',
        cx,
        py + 7.5,
        fontSize: 8,
        color: engaged ? const Color(0xFF091322) : Colors.white,
      );
    }
  }

  void _drawRekondBench(Canvas canvas) {
    const dr = rekondDrawRect;
    final isActive = g.phase == GamePhase.playing &&
        g._getStationUnderPlayer()?.id == StationId.rekond;
    final isRec = g.getRecommendedStationForCarried() == StationId.rekond;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(dr.center.dx, dr.bottom - 4),
        width: dr.width * 0.94,
        height: 18,
      ),
      Paint()..color = const Color(0x57080E1A),
    );

    if (isActive || isRec) {
      final pulse = 0.55 + sin(g.worldClock * 7) * 0.35;
      canvas.drawRect(
        Rect.fromLTWH(dr.left - 2, dr.top + 8, dr.width + 4, dr.height - 8),
        Paint()
          ..color = const Color(0xFF38BDF8).withValues(alpha: pulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }

    if (g.rekondImg != null) _drawImageRect(canvas, g.rekondImg!, dr);
  }

  void _drawPackingBench(Canvas canvas) {
    const dr = packingDrawRect;
    final isActive = g.phase == GamePhase.playing &&
        g._getStationUnderPlayer()?.id == StationId.packing;
    final isRec = g.getRecommendedStationForCarried() == StationId.packing;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(dr.center.dx, dr.bottom - 4),
        width: dr.width * 0.94,
        height: 18,
      ),
      Paint()..color = const Color(0x57080E1A),
    );

    if (isActive || isRec) {
      final pulse = 0.55 + sin(g.worldClock * 7) * 0.35;
      canvas.drawRect(
        Rect.fromLTWH(dr.left - 2, dr.top + 18, dr.width + 4, dr.height - 18),
        Paint()
          ..color = const Color(0xFFFBBF24).withValues(alpha: pulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }

    if (g.packingImg != null) _drawImageRect(canvas, g.packingImg!, dr);

    final isPackingNow = g.player.animState == PlayerAnimState.pack && isActive;
    final ledColor = isPackingNow
        ? ((g.worldClock * 12).floor() % 2 == 0
            ? const Color(0xFFFBBF24)
            : const Color(0xFF22C55E))
        : const Color(0xFF22C55E);
    canvas.drawRect(
      Rect.fromLTWH(dr.right - 22, dr.top + 22, 3, 3),
      Paint()..color = ledColor,
    );
  }

  void _drawComputerStation(Canvas canvas) {
    final st = g.stations[StationId.computer]!;
    const dr = computerDrawRect;
    final isActive = g.phase == GamePhase.playing &&
        g._getStationUnderPlayer()?.id == StationId.computer;
    final isRec = g.getRecommendedStationForCarried() == StationId.computer;
    DeviceItem? item;
    if (st.itemIds[0] != null) {
      for (final it in g.items) {
        if (it.id == st.itemIds[0]) {
          item = it;
          break;
        }
      }
    }
    final portalPending = item?.stage == DeviceStage.portalPending;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(dr.center.dx, dr.bottom - 4),
        width: dr.width * 0.94,
        height: 18,
      ),
      Paint()..color = const Color(0x57080E1A),
    );

    if (portalPending || isActive || isRec) {
      final pulse = 0.55 + sin(g.worldClock * 7.5) * 0.35;
      canvas.drawRect(
        Rect.fromLTWH(dr.left - 2, dr.top + 24, dr.width + 4, dr.height - 24),
        Paint()
          ..color = (portalPending
                  ? const Color(0xFF38BDF8)
                  : const Color(0xFF34D399))
              .withValues(alpha: pulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }

    if (g.computerImg != null) {
      _drawImageRect(canvas, g.computerImg!, dr);

      final sx = (dr.left + dr.width * 0.175).roundToDouble();
      final sy = (dr.top + dr.height * 0.115).roundToDouble();
      final sw = (dr.width * 0.145).roundToDouble();
      final sh = (dr.height * 0.175).roundToDouble();
      final blink = (g.worldClock * 6).floor() % 2 == 0;

      if (portalPending) {
        canvas.drawRect(
          Rect.fromLTWH(sx, sy, sw, sh),
          Paint()
            ..color =
                blink ? const Color(0xFF0284C7) : const Color(0xFF0369A1),
        );
        canvas.drawRect(
          Rect.fromLTWH(sx + 4, sy + 5, sw - 8, 3),
          Paint()..color = const Color(0xFFFDE047),
        );
        canvas.drawRect(
          Rect.fromLTWH(sx + 6, sy + 11, sw - 12, 3),
          Paint()..color = Colors.white,
        );
      } else if (item != null && item.progress > 0) {
        final tick = (g.worldClock * 10).floor() % 4;
        canvas.drawRect(
          Rect.fromLTWH(sx + 4, sy + 4 + tick * 2, max(8, sw - 10), 2),
          Paint()..color = const Color(0xFF34D399),
        );
      }

      if (item != null && (item.progress > 0 || portalPending)) {
        final padX = (dr.left + dr.width * 0.61).roundToDouble();
        final padW = (dr.width * 0.17).roundToDouble();
        final padTop = (dr.top + dr.height * 0.37).roundToDouble();
        final scanY = padTop + (((sin(g.worldClock * 10) + 1) / 2) * 16).round();
        canvas.drawRect(
          Rect.fromLTWH(padX, scanY, padW, 2),
          Paint()
            ..color = portalPending
                ? const Color(0xE638BDF8)
                : const Color(0xE6EF4444),
        );
      }

      final steamT = (g.worldClock * 0.8) % 1.0;
      canvas.drawRect(
        Rect.fromLTWH(
          dr.left + dr.width * 0.525 + sin(g.worldClock * 4) * 2,
          dr.top + dr.height * 0.33 - steamT * 11,
          3,
          3,
        ),
        Paint()..color = const Color(0xFFF8FAFC).withValues(alpha: (1 - steamT) * 0.6),
      );
    }

    _drawSupportPhone(canvas);
  }

  void _drawSupportPhone(Canvas canvas) {
    const r = phoneRect;
    final ringing =
        g.phase == GamePhase.playing && g.phoneRinging && !g.phoneDialogOpen;
    final blink = (g.worldClock * 10).floor() % 2 == 0;
    final shakeX = ringing ? (sin(g.worldClock * 42) * 2).roundToDouble() : 0.0;
    final shakeY =
        ringing ? (sin(g.worldClock * 28).abs() * -2).roundToDouble() : 0.0;

    if (ringing) {
      final pulse = 0.45 + sin(g.worldClock * 9).abs() * 0.45;
      final c = r.center;
      canvas.drawCircle(
        c,
        34,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFEF4444).withValues(alpha: pulse),
              const Color(0xFFFBBF24).withValues(alpha: pulse * 0.55),
              const Color(0x00EF4444),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: 34)),
      );

      final arcPaint = Paint()
        ..color = blink ? const Color(0xFFFDE047) : const Color(0xFFEF4444)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawArc(
        Rect.fromCircle(center: Offset(c.dx, r.top + 4), radius: 15),
        -pi * 0.85,
        pi * 0.7,
        false,
        arcPaint,
      );
      canvas.drawArc(
        Rect.fromCircle(center: Offset(c.dx, r.top + 4), radius: 21),
        -pi * 0.8,
        pi * 0.6,
        false,
        arcPaint,
      );
    }

    canvas.drawRect(
      Rect.fromLTWH(r.left + 2, r.bottom - 3, r.width - 4, 5),
      Paint()..color = const Color(0x66080E1A),
    );
    canvas.drawRect(
      Rect.fromLTWH(r.left + 1, r.top + 7, r.width - 2, r.height - 8),
      Paint()..color = const Color(0xFF091322),
    );
    canvas.drawRect(
      Rect.fromLTWH(r.left + 3, r.top + 9, r.width - 6, r.height - 12),
      Paint()..color = const Color(0xFF1E293B),
    );
    canvas.drawRect(
      Rect.fromLTWH(r.left + 3, r.top + 9, r.width - 6, 3),
      Paint()..color = const Color(0xFF475569),
    );

    final keyPaint = Paint()..color = const Color(0xFF94A3B8);
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 3; col++) {
        canvas.drawRect(
          Rect.fromLTWH(r.left + 7 + col * 4, r.top + 14 + row * 3, 2, 2),
          keyPaint,
        );
      }
    }
    canvas.drawRect(
      Rect.fromLTWH(r.right - 9, r.top + 14, 4, 4),
      Paint()
        ..color = ringing
            ? (blink ? const Color(0xFFEF4444) : const Color(0xFFFDE047))
            : const Color(0xFF22C55E),
    );

    final hx = r.left + shakeX;
    final hy = r.top + 1 + shakeY;
    canvas.drawRect(
      Rect.fromLTWH(hx, hy, r.width, 9),
      Paint()..color = const Color(0xFF091322),
    );
    canvas.drawRect(
      Rect.fromLTWH(hx + 2, hy + 2, r.width - 4, 5),
      Paint()
        ..color = ringing
            ? (blink ? const Color(0xFFF87171) : const Color(0xFFFBBF24))
            : const Color(0xFF334155),
    );
    canvas.drawRect(
      Rect.fromLTWH(hx, hy + 5, 8, 5),
      Paint()..color = const Color(0xFF091322),
    );
    canvas.drawRect(
      Rect.fromLTWH(hx + r.width - 8, hy + 5, 8, 5),
      Paint()..color = const Color(0xFF091322),
    );

    if (ringing) {
      final secs = max(1, g.phoneRingTimeLeft.ceil());
      final urgent = secs <= 5;
      final bounce = (sin(g.worldClock * 10) * 3).roundToDouble();
      const pillW = 124.0;
      final px = (r.center.dx - pillW / 2).roundToDouble();
      final py = (r.top - 34 + bounce).roundToDouble();

      canvas.drawRect(
        Rect.fromLTWH(px - 2, py - 2, pillW + 4, 24),
        Paint()..color = const Color(0xFF091322),
      );
      canvas.drawRect(
        Rect.fromLTWH(px, py, pillW, 20),
        Paint()
          ..color = urgent
              ? (blink ? const Color(0xFFDC2626) : const Color(0xFF991B1B))
              : (blink ? const Color(0xFFEF4444) : const Color(0xFFD97706)),
      );
      canvas.drawRect(
        Rect.fromLTWH(px, py, pillW, 2.5),
        Paint()..color = const Color(0xFFFDE047),
      );
      _drawText(
        canvas,
        'RING! ${secs}s',
        px + pillW / 2,
        py + 11,
        fontSize: 11.5,
        color: Colors.white,
        shadow: true,
      );
    }
  }

  void _drawPlayer(Canvas canvas) {
    final sprites = g.techSprites;
    if (sprites == null) return;
    final p = g.player;
    final isSittingBreak = g.activeBreak != null && g.breakPhase == 'sitting';

    ui.Image sprite;
    if (isSittingBreak) {
      sprite = sprites.right[0];
    } else if (p.animState == PlayerAnimState.clean) {
      sprite = sprites.clean[p.animTimer.floor() % 2];
    } else if (p.animState == PlayerAnimState.pack) {
      sprite = sprites.pack[p.animTimer.floor() % 2];
    } else if (p.animState == PlayerAnimState.computer) {
      sprite = sprites.computer[p.animTimer.floor() % 2];
    } else {
      final frames = switch (p.facing) {
        FacingDir.down => sprites.down,
        FacingDir.up => sprites.up,
        FacingDir.left => sprites.left,
        FacingDir.right => sprites.right,
      };
      if (p.animState == PlayerAnimState.walk) {
        const cycle = [1, 0, 2, 0];
        sprite = frames[cycle[p.animTimer.floor() % cycle.length]];
      } else {
        sprite = frames[0];
      }
    }

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(p.x, p.y + 14),
        width: 36 * p.scaleX,
        height: 14,
      ),
      Paint()..color = const Color(0x61080E1A),
    );

    if (g.coffeeBoostLeft > 0) {
      final auraPulse = 0.45 + 0.35 * sin(g.worldClock * 10);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(p.x, p.y + 12),
          width: 44,
          height: 18,
        ),
        Paint()
          ..color = const Color(0xFFFDE047).withValues(alpha: auraPulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }

    if (isSittingBreak) {
      final sx = p.x.roundToDouble();
      final sy = p.y.roundToDouble();
      canvas.drawRect(
        Rect.fromLTWH(sx - 12, sy - 2, 24, 15),
        Paint()..color = const Color(0xFF091322),
      );
      canvas.drawRect(
        Rect.fromLTWH(sx - 10, sy + 5, 4, 7),
        Paint()..color = const Color(0xFF78350F),
      );
      canvas.drawRect(
        Rect.fromLTWH(sx + 6, sy + 5, 4, 7),
        Paint()..color = const Color(0xFF78350F),
      );
      canvas.drawRect(
        Rect.fromLTWH(sx - 11, sy - 1, 22, 6),
        Paint()..color = const Color(0xFFB45309),
      );
      canvas.drawRect(
        Rect.fromLTWH(sx - 10, sy - 1, 20, 2),
        Paint()..color = const Color(0xFFF59E0B),
      );
    }

    final walkBob = !isSittingBreak && p.animState == PlayerAnimState.walk
        ? sin(p.animTimer * 1.4).abs() * -3
        : (isSittingBreak ? sin(g.worldClock * 3).roundToDouble() : 0.0);
    final seatDrop = isSittingBreak ? 4.0 : 0.0;
    final w = sprite.width * p.scaleX;
    final h = sprite.height * p.scaleY;
    final drawX = p.x - w / 2;
    final drawY = p.y - h + 16 + walkBob + seatDrop;

    _drawImageRect(canvas, sprite, Rect.fromLTWH(drawX, drawY, w, h));

    // Critical Fatigue Warning OR Coffee Sipping Progress above technician!
    if (g.phase == GamePhase.playing && g.activeBreak == null) {
      if (g.drinkingCoffee) {
        final frac =
            (1.0 - g.coffeeDrinkTimer / coffeeDrinkDurationSeconds).clamp(0.0, 1.0);
        const barW = 50.0;
        final bx = p.x - barW / 2;
        final by = drawY - 16;
        canvas.drawRect(
          Rect.fromLTWH(bx - 2, by - 2, barW + 4, 12),
          Paint()..color = const Color(0xFF091322),
        );
        canvas.drawRect(
          Rect.fromLTWH(bx, by, barW, 8),
          Paint()..color = const Color(0xFF1E293B),
        );
        canvas.drawRect(
          Rect.fromLTWH(bx, by, barW * frac, 8),
          Paint()..color = const Color(0xFFFBBF24),
        );
      } else if (g.isTired) {
        final blink = (g.worldClock * 7).floor() % 2 == 0;
        final bounce = (sin(g.worldClock * 8) * 2).roundToDouble();
        _drawText(
          canvas,
          'DRICK KAFFE!',
          p.x,
          drawY - 14 + bounce,
          fontSize: 10.5,
          color: blink ? const Color(0xFFFCA5A5) : const Color(0xFFFDE047),
          shadow: true,
          pill: true,
        );
      }
    }

    if (isSittingBreak && g.activeBreak != null) {
      final sipWave = max(0.0, sin(g.worldClock * 2.4));
      final mugLift = (sipWave * 6).roundToDouble();
      final mx = (p.x + 11).roundToDouble();
      final my = (p.y - 16 - mugLift).roundToDouble();

      canvas.drawRect(
        Rect.fromLTWH(mx - 1, my - 1, 11, 10),
        Paint()..color = const Color(0xFF091322),
      );
      canvas.drawRect(
        Rect.fromLTWH(mx, my, 8, 8),
        Paint()..color = const Color(0xFFF8FAFC),
      );
      canvas.drawRect(
        Rect.fromLTWH(mx + 1, my + 1, 6, 2),
        Paint()..color = const Color(0xFF78350F),
      );
      canvas.drawRect(
        Rect.fromLTWH(mx + 8, my + 2, 2, 4),
        Paint()..color = const Color(0xFFE2E8F0),
      );

      for (var i = 0; i < 2; i++) {
        final st = (g.worldClock * 1.1 + i * 0.5) % 1.0;
        canvas.drawRect(
          Rect.fromLTWH(
            mx + 3 + sin(st * pi * 2 + i) * 2.5,
            my - 3 - st * 12,
            2,
            2,
          ),
          Paint()
            ..color = const Color(0xFFFFFBEB).withValues(alpha: (1 - st) * 0.85),
        );
      }

      // Plate on Fika table
      const px = 428.0;
      const py = 206.0;
      if (g.activeBreak!.id == BreakId.lunch) {
        canvas.drawRect(
          const Rect.fromLTWH(px - 1, py - 1, 18, 13),
          Paint()..color = const Color(0xFF091322),
        );
        canvas.drawRect(
          const Rect.fromLTWH(px, py, 16, 11),
          Paint()..color = const Color(0xFFF1F5F9),
        );
        canvas.drawRect(
          const Rect.fromLTWH(px + 2, py + 2, 6, 5),
          Paint()..color = const Color(0xFFEF4444),
        );
        canvas.drawRect(
          const Rect.fromLTWH(px + 9, py + 2, 5, 6),
          Paint()..color = const Color(0xFFEAB308),
        );
        canvas.drawRect(
          const Rect.fromLTWH(px + 3, py + 6, 5, 3),
          Paint()..color = const Color(0xFF22C55E),
        );
      } else {
        canvas.drawRect(
          const Rect.fromLTWH(px, py, 15, 11),
          Paint()..color = const Color(0xFF091322),
        );
        canvas.drawRect(
          const Rect.fromLTWH(px + 1, py + 1, 13, 9),
          Paint()..color = const Color(0xFFF8FAFC),
        );
        canvas.drawRect(
          const Rect.fromLTWH(px + 3, py + 2, 9, 6),
          Paint()..color = const Color(0xFFD97706),
        );
      }

      // Comic bubble
      final bubbleBounce = (sin(g.worldClock * 4) * 2).roundToDouble();
      final label = g.activeBreak!.bubbleText;
      final bw = max(112.0, label.length * 7.2 + 16);
      const bh = 22.0;
      final bx = (p.x - bw / 2).roundToDouble();
      final by = (drawY - 30 + bubbleBounce).roundToDouble();
      canvas.drawRect(
        Rect.fromLTWH(bx - 2, by - 2, bw + 4, bh + 4),
        Paint()..color = const Color(0xFF091322),
      );
      canvas.drawRect(
        Rect.fromLTWH(bx, by, bw, bh),
        Paint()..color = const Color(0xFFFFFBEB),
      );
      canvas.drawRect(
        Rect.fromLTWH(bx, by, bw, 3),
        Paint()..color = const Color(0xFFF59E0B),
      );
      _drawText(
        canvas,
        label,
        bx + bw / 2,
        by + 12,
        fontSize: 9,
        color: const Color(0xFF78350F),
      );
    }
  }

  void _drawDeviceItem(Canvas canvas, DeviceItem item, bool highlighted) {
    final sprite = g.deviceImgs[item.type];
    const baseSize = 42.0;
    final benchScale = item.locationKind == DeviceLocationKind.station &&
            (item.stationId == StationId.rekond ||
                item.stationId == StationId.packing)
        ? 0.84
        : (item.locationKind == DeviceLocationKind.belt ? 0.88 : 1.0);
    final hoverBob =
        highlighted ? (sin(g.worldClock * 8) * 2.5).roundToDouble() : 0.0;
    final w = baseSize * item.scaleX * benchScale;
    final h = baseSize * item.scaleY * benchScale;
    final drawX = item.x - w / 2;
    final drawY = item.y - h / 2 + hoverBob;

    if (item.locationKind == DeviceLocationKind.floor ||
        item.locationKind == DeviceLocationKind.belt) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(item.x, item.y + h * 0.42),
          width: 32,
          height: 10,
        ),
        Paint()..color = const Color(0x5C080E1A),
      );
    }

    if (highlighted) {
      final bx = drawX - 4;
      final by = drawY - 4;
      final bw = w + 8;
      final bh = h + 8;
      final yp = Paint()..color = const Color(0xFFFDE047);
      canvas.drawRect(Rect.fromLTWH(bx, by, 10, 3), yp);
      canvas.drawRect(Rect.fromLTWH(bx, by, 3, 10), yp);
      canvas.drawRect(Rect.fromLTWH(bx + bw - 10, by, 10, 3), yp);
      canvas.drawRect(Rect.fromLTWH(bx + bw - 3, by, 3, 10), yp);
      canvas.drawRect(Rect.fromLTWH(bx, by + bh - 3, 10, 3), yp);
      canvas.drawRect(Rect.fromLTWH(bx, by + bh - 10, 3, 10), yp);
      canvas.drawRect(Rect.fromLTWH(bx + bw - 10, by + bh - 3, 10, 3), yp);
      canvas.drawRect(Rect.fromLTWH(bx + bw - 3, by + bh - 10, 3, 10), yp);

      canvas.drawRect(
        Rect.fromLTWH(item.x - 13, drawY - 19, 26, 14),
        Paint()..color = const Color(0xFF091322),
      );
      canvas.drawRect(
        Rect.fromLTWH(item.x - 12, drawY - 18, 24, 12),
        yp,
      );
      _drawText(
        canvas,
        'E',
        item.x,
        drawY - 12,
        fontSize: 9,
        color: const Color(0xFF091322),
      );
    }

    final isPacked = item.stage == DeviceStage.packed ||
        item.stage == DeviceStage.portalPending;

    if (isPacked) {
      if (g.packedParcelImg != null) {
        _drawImageRect(
          canvas,
          g.packedParcelImg!,
          Rect.fromLTWH(drawX - 2, drawY - 2, w + 4, h + 4),
        );
      }
      // Mini content-sticker badge
      const badgeSize = 18.0;
      final badgeX = drawX - 4;
      final badgeY = drawY - 4;
      canvas.drawRect(
        Rect.fromLTWH(badgeX - 1, badgeY - 1, badgeSize + 2, badgeSize + 2),
        Paint()..color = const Color(0xFF091322),
      );
      canvas.drawRect(
        Rect.fromLTWH(badgeX, badgeY, badgeSize, badgeSize),
        Paint()..color = const Color(0xFFF8FAFC),
      );
      if (sprite != null) {
        _drawImageRect(
          canvas,
          sprite,
          Rect.fromLTWH(badgeX + 1, badgeY + 1, badgeSize - 2, badgeSize - 2),
        );
      }
    } else if (sprite != null) {
      _drawImageRect(canvas, sprite, Rect.fromLTWH(drawX, drawY, w, h));
    }

    // Hygiene sparkle on CLEANED items
    if (item.stage == DeviceStage.cleaned) {
      if (((g.worldClock * 5 + item.id).floor() % 3) == 0) {
        final gx = drawX + 6;
        final gy = drawY + 6;
        final sp = Paint()..color = const Color(0xFFE0F2FE);
        canvas.drawRect(Rect.fromLTWH(gx - 3, gy, 7, 1), sp);
        canvas.drawRect(Rect.fromLTWH(gx, gy - 3, 1, 7), sp);
      }
    }

    // 3-step workflow dots
    final dotY = item.y + h / 2 - 1;
    final startX = item.x - 15;
    canvas.drawRect(
      Rect.fromLTWH(startX - 2, dotY - 2, 34, 8),
      Paint()..color = const Color(0xFF0F172A),
    );
    final rekondDone = item.stage != DeviceStage.raw;
    final packDone = item.stage == DeviceStage.packed ||
        item.stage == DeviceStage.portalPending ||
        item.stage == DeviceStage.registered;
    final portalPending = item.stage == DeviceStage.portalPending;

    canvas.drawRect(
      Rect.fromLTWH(startX, dotY, 8, 4),
      Paint()
        ..color = rekondDone
            ? const Color(0xFF38BDF8)
            : const Color(0xFF334155),
    );
    canvas.drawRect(
      Rect.fromLTWH(startX + 11, dotY, 8, 4),
      Paint()
        ..color = packDone
            ? const Color(0xFFFBBF24)
            : const Color(0xFF334155),
    );
    canvas.drawRect(
      Rect.fromLTWH(startX + 22, dotY, 8, 4),
      Paint()
        ..color = portalPending
            ? ((g.worldClock * 8).floor() % 2 == 0
                ? const Color(0xFF38BDF8)
                : Colors.white)
            : const Color(0xFF334155),
    );

    // Urgent (Akut-utryckning) pulsing red/cyan frame & live countdown badge!
    if (item.isUrgent) {
      final blink = (g.worldClock * 8).floor() % 2 == 0;
      final secs = max(1, item.urgentTimeLeft.ceil());
      canvas.drawRect(
        Rect.fromLTWH(drawX - 4, drawY - 4, w + 8, h + 8),
        Paint()
          ..color = blink ? const Color(0xFFEF4444) : const Color(0xFF38BDF8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6,
      );
      const pillW = 78.0;
      final px = item.x - pillW / 2;
      final py = drawY - 22;
      canvas.drawRect(
        Rect.fromLTWH(px - 1, py - 1, pillW + 2, 18),
        Paint()..color = const Color(0xFF091322),
      );
      canvas.drawRect(
        Rect.fromLTWH(px, py, pillW, 16),
        Paint()
          ..color = blink ? const Color(0xFFDC2626) : const Color(0xFF0284C7),
      );
      _drawText(
        canvas,
        'AKUT ${secs}s',
        item.x,
        py + 8.5,
        fontSize: 10,
        color: Colors.white,
        shadow: true,
      );
    }

    // Cyan 'P' badge for portal-required devices
    if (deviceMap[item.type]!.requiresPortalUnlink &&
        item.stage != DeviceStage.portalPending) {
      canvas.drawRect(
        Rect.fromLTWH(drawX + w - 12, drawY - 2, 14, 14),
        Paint()..color = const Color(0xFF091322),
      );
      canvas.drawRect(
        Rect.fromLTWH(drawX + w - 10, drawY, 10, 10),
        Paint()..color = const Color(0xFF0284C7),
      );
      _drawText(
        canvas,
        'P',
        drawX + w - 5,
        drawY + 5,
        fontSize: 8,
        color: Colors.white,
      );
    }
  }

  void _drawStorageShelfOverlay(Canvas canvas) {
    const r = shelfVisualRect;
    final near = g.phase == GamePhase.playing && g._isNearShelf();
    final count = g._getShelfItems().length;
    final isCarrying = g.player.carriedItemId != null;

    if (near) {
      final pulse = 0.55 + sin(g.worldClock * 7.5) * 0.35;
      canvas.drawRect(
        Rect.fromLTWH(r.left - 2, r.top - 2, r.width + 4, r.height + 4),
        Paint()
          ..color = (isCarrying
                  ? const Color(0xFFFACC15)
                  : const Color(0xFF38BDF8))
              .withValues(alpha: pulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }

    final plateW = count > 0 ? 156.0 : 126.0;
    final plateX = (r.center.dx - plateW / 2).roundToDouble();
    final plateY = r.top - 20;
    canvas.drawRect(
      Rect.fromLTWH(plateX - 1, plateY - 1, plateW + 2, 20),
      Paint()..color = const Color(0xF2091322),
    );
    canvas.drawRect(
      Rect.fromLTWH(plateX, plateY, plateW, 2.5),
      Paint()
        ..color = count > 0 ? const Color(0xFFF59E0B) : const Color(0xFF38BDF8),
    );
    _drawText(
      canvas,
      count > 0 ? 'MELLANLAGER ($count)' : 'MELLANLAGER',
      plateX + plateW / 2,
      plateY + 11,
      fontSize: 10.5,
      color: count > 0 ? const Color(0xFFFEF08A) : const Color(0xFFE0F2FE),
    );

    if (near && !g.shelfOpen) {
      final bounce = (sin(g.worldClock * 8) * 3).roundToDouble();
      final label = isCarrying ? '[E] / TRYCK LÄGG IN' : '[E] / TRYCK ÖPPNA';
      final pillW = isCarrying ? 136.0 : 130.0;
      final px = (r.center.dx - pillW / 2).roundToDouble();
      final py = r.bottom - 24 + bounce;
      canvas.drawRect(
        Rect.fromLTWH(px - 1, py - 1, pillW + 2, 18),
        Paint()..color = const Color(0xFF091322),
      );
      canvas.drawRect(
        Rect.fromLTWH(px, py, pillW, 16),
        Paint()
          ..color =
              isCarrying ? const Color(0xFFF59E0B) : const Color(0xFF0284C7),
      );
      _drawText(
        canvas,
        label,
        px + pillW / 2,
        py + 8,
        fontSize: 8,
        color: isCarrying ? const Color(0xFF091322) : Colors.white,
      );
    }
  }

  void _drawStationOverlays(Canvas canvas) {
    final rec = g.getRecommendedStationForCarried();
    if (rec != null) {
      final dr = switch (rec) {
        StationId.rekond => rekondDrawRect,
        StationId.packing => packingDrawRect,
        StationId.computer => computerDrawRect,
      };
      final bounce = (sin(g.worldClock * 7.5) * 5).roundToDouble();
      final ax = dr.center.dx;
      final ay = dr.top - 16 + bounce;
      final col = switch (rec) {
        StationId.rekond => const Color(0xFF38BDF8),
        StationId.packing => const Color(0xFFFBBF24),
        StationId.computer => const Color(0xFF34D399),
      };

      final outer = Path()
        ..moveTo(ax, ay + 15)
        ..lineTo(ax - 13, ay - 2)
        ..lineTo(ax + 13, ay - 2)
        ..close();
      canvas.drawPath(outer, Paint()..color = const Color(0xFF091322));

      final inner = Path()
        ..moveTo(ax, ay + 11)
        ..lineTo(ax - 9, ay)
        ..lineTo(ax + 9, ay)
        ..close();
      canvas.drawPath(inner, Paint()..color = col);
    }

    for (final st in g.stations.values) {
      final benchItems = g._getStationItems(st);
      for (final item in benchItems) {
        if (item.progress > 0 && item.progress < 1) {
          final isMulti =
              st.id == StationId.rekond || st.id == StationId.packing;
          final barW = isMulti ? 36.0 : 86.0;
          final barH = isMulti ? 9.0 : 12.0;
          final bx = (item.x - barW / 2).roundToDouble();
          final by = (item.y - 32).roundToDouble();
          canvas.drawRect(
            Rect.fromLTWH(bx - 2, by - 2, barW + 4, barH + 4),
            Paint()..color = const Color(0xFF091322),
          );
          canvas.drawRect(
            Rect.fromLTWH(bx, by, barW, barH),
            Paint()..color = const Color(0xFF1E293B),
          );
          final fillCol = switch (st.id) {
            StationId.rekond => const Color(0xFF38BDF8),
            StationId.packing => const Color(0xFFFBBF24),
            StationId.computer => const Color(0xFF34D399),
          };
          canvas.drawRect(
            Rect.fromLTWH(bx, by, barW * item.progress, barH),
            Paint()..color = fillCol,
          );
          canvas.drawRect(
            Rect.fromLTWH(bx, by, barW * item.progress, 3),
            Paint()..color = const Color(0x6BFFFFFF),
          );
        }

        if (st.id == StationId.computer &&
            item.stage == DeviceStage.portalPending &&
            !g.portalOpen) {
          final bounce = (sin(g.worldClock * 10) * 4).roundToDouble();
          const boxW = 248.0;
          const boxH = 42.0;
          final bx = (computerDrawRect.center.dx - boxW / 2).roundToDouble();
          final by = (computerDrawRect.top - 46 + bounce).roundToDouble();

          canvas.drawRect(
            Rect.fromLTWH(bx - 2, by - 2, boxW + 4, boxH + 4),
            Paint()..color = const Color(0xFF091322),
          );
          canvas.drawRect(
            Rect.fromLTWH(bx, by, boxW, boxH),
            Paint()..color = const Color(0xFF0369A1),
          );
          canvas.drawRect(
            Rect.fromLTWH(bx, by, boxW, 4),
            Paint()..color = const Color(0xFF38BDF8),
          );

          final userLabel = item.patientName != null
              ? 'BRUKARE: ${item.patientName!.toUpperCase()}'
              : 'LEVERANTÖRSPORTAL';
          _drawText(
            canvas,
            userLabel,
            bx + boxW / 2,
            by + 15,
            fontSize: 10.5,
            color: Colors.white,
          );
          _drawText(
            canvas,
            'TRYCK [MELLANSLAG]',
            bx + boxW / 2,
            by + 31,
            fontSize: 10,
            color: const Color(0xFFFDE047),
          );
        }
      }
    }
  }

  void _drawFikaSteamAndAtmosphere(Canvas canvas) {
    const sources = [
      (508.0, 158.0, 0.0),
      (485.0, 162.0, 2.1),
      (526.0, 174.0, 4.3),
    ];
    for (final s in sources) {
      for (var i = 0; i < 3; i++) {
        final t = (g.worldClock * 0.78 + s.$3 + i * 0.33) % 1.0;
        final sx = s.$1 + sin(t * pi * 2 + s.$3) * 3.2;
        final sy = s.$2 - t * 20;
        canvas.drawRect(
          Rect.fromLTWH(sx, sy, 3, 3),
          Paint()
            ..color = const Color(0xFFFFFBEB).withValues(alpha: (1 - t) * 0.68),
        );
      }
    }

    final aromaT = (g.worldClock * 0.55) % 1.0;
    if (aromaT < 0.65) {
      final ax = 454 + (sin(g.worldClock * 3) * 5).roundToDouble();
      final ay = 176 - (aromaT * 18).roundToDouble();
      final ap = Paint()
        ..color =
            const Color(0xFFFDE047).withValues(alpha: (0.65 - aromaT) * 0.85);
      canvas.drawRect(Rect.fromLTWH(ax - 2, ay, 5, 1), ap);
      canvas.drawRect(Rect.fromLTWH(ax, ay - 2, 1, 5), ap);
    }

    // Coffee pot callout on Fika table when energy drops below 70% (urgent red when <25%)!
    if (g.phase == GamePhase.playing &&
        g.energy < 70 &&
        g.activeBreak == null &&
        !g.drinkingCoffee) {
      final bounce = (sin(g.worldClock * 8) * 3).roundToDouble();
      final blink = (g.worldClock * 6).floor() % 2 == 0;
      final urgent = g.isTired;
      const pillW = 104.0;
      const cx = 498.0;
      final px = cx - pillW / 2;
      final py = 140.0 + bounce;
      canvas.drawRect(
        Rect.fromLTWH(px - 1, py - 1, pillW + 2, 22),
        Paint()..color = const Color(0xFF091322),
      );
      canvas.drawRect(
        Rect.fromLTWH(px, py, pillW, 20),
        Paint()
          ..color = urgent
              ? (blink ? const Color(0xFFDC2626) : const Color(0xFFF59E0B))
              : (blink ? const Color(0xFFF59E0B) : const Color(0xFFD97706)),
      );
      _drawText(
        canvas,
        urgent ? 'KAFFE NU!' : 'KAFFE! 100%',
        cx,
        py + 10.5,
        fontSize: 10.5,
        color: urgent ? Colors.white : const Color(0xFF091322),
      );
    }

    final dustPaint = Paint()..color = const Color(0x80FEF9C3);
    for (var i = 0; i < 10; i++) {
      final baseX = i < 5 ? 305.0 + i * 24 : 550.0 + (i - 5) * 24;
      final mx = baseX + sin(g.worldClock * 0.65 + i * 1.9) * 14;
      final my = 110 + ((g.worldClock * 8 + i * 27) % 130);
      canvas.drawRect(Rect.fromLTWH(mx, my, 2, 2), dustPaint);
    }
  }

  void _drawParticles(Canvas canvas) {
    for (final p in g.particles) {
      if (!p.active) continue;
      final alpha = (p.life / p.maxLife).clamp(0.0, 1.0);
      canvas.drawRect(
        Rect.fromLTWH(p.x, p.y, p.size, p.size),
        Paint()..color = p.color.withValues(alpha: alpha),
      );
    }
  }

  void _drawFloatingTexts(Canvas canvas) {
    for (final ft in g.floatingTexts) {
      final rawAlpha = ((ft.life / ft.maxLife) * 1.4).clamp(0.0, 1.0);
      // Quantize alpha to 10 steps so _textCache stays small and fast!
      final alpha = (rawAlpha * 10).round() / 10.0;
      _drawText(
        canvas,
        ft.text,
        ft.x,
        ft.y,
        fontSize: ft.big ? 18 : 14,
        color: ft.color.withValues(alpha: alpha),
        shadow: true,
        pill: true,
      );
    }
  }
}
