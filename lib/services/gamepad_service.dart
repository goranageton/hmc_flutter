import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:gamepads/gamepads.dart';

/// Platform-independent HMC actions produced by a physical gamepad (e.g. 8BitDo Zero).
enum HmcGamepadAction {
  dpadUp,
  dpadDown,
  dpadLeft,
  dpadRight,
  workConfirm, // A
  interactBack, // B
  answerPhone, // X
  emergencyStop, // L
  drinkCoffee, // R
  startPause, // Start
  selectMode, // Select / Back
}

typedef GamepadActionCallback = void Function(
  HmcGamepadAction action,
  bool isDown,
);

/// Listens to physical gamepads across Android, Windows and Web via Flame's
/// `gamepads` package (`NormalizedGamepadEvent` + full raw Android axis/key
/// fallback), plus a global Flutter `HardwareKeyboard` handler so controllers
/// work immediately on menus (and in 8BitDo Zero Keyboard Mode on Android).
class GamepadService {
  GamepadService({
    required this.onAction,
    bool? enableMobileKeyboardMode,
  }) : enableMobileKeyboardMode = enableMobileKeyboardMode ??
            (!kIsWeb &&
                (defaultTargetPlatform == TargetPlatform.android ||
                    defaultTargetPlatform == TargetPlatform.iOS));

  final GamepadActionCallback onAction;
  final bool enableMobileKeyboardMode;

  /// Briefly displays the latest physical controller signal (e.g.
  /// `D-PAD HÖGER · AXIS_HAT_X=1.0`) for 4 seconds to make troubleshooting easy.
  final ValueNotifier<String?> lastSignalNotifier = ValueNotifier<String?>(null);

  StreamSubscription<NormalizedGamepadEvent>? _normSub;
  StreamSubscription<GamepadEvent>? _rawSub;
  Timer? _signalClearTimer;
  bool _hwListenerAttached = false;
  final Map<HmcGamepadAction, bool> _pressed = {};

  static const double _axisThreshold = 0.4;

  void start() {
    if (!_hwListenerAttached) {
      try {
        HardwareKeyboard.instance.addHandler(handleHardwareKey);
        _hwListenerAttached = true;
      } catch (_) {}
    }

    if (_normSub == null) {
      try {
        _normSub = Gamepads.normalizedEvents.listen(
          _onNormalizedEvent,
          onError: (_) {},
        );
      } catch (_) {
        // Safe no-op in headless widget tests or platforms without native channel.
      }
    }

    if (_rawSub == null) {
      try {
        _rawSub = Gamepads.events.listen(
          _onRawEvent,
          onError: (_) {},
        );
      } catch (_) {}
    }
  }

  void dispose() {
    if (_hwListenerAttached) {
      try {
        HardwareKeyboard.instance.removeHandler(handleHardwareKey);
      } catch (_) {}
      _hwListenerAttached = false;
    }
    _signalClearTimer?.cancel();
    _signalClearTimer = null;
    _normSub?.cancel();
    _normSub = null;
    _rawSub?.cancel();
    _rawSub = null;
    _pressed.clear();
  }

  void _reportSignal(String label) {
    lastSignalNotifier.value = label;
    _signalClearTimer?.cancel();
    _signalClearTimer = Timer(const Duration(seconds: 4), () {
      lastSignalNotifier.value = null;
    });
  }

  static String _actionLabel(HmcGamepadAction action) {
    switch (action) {
      case HmcGamepadAction.dpadUp:
        return 'UPP';
      case HmcGamepadAction.dpadDown:
        return 'NER';
      case HmcGamepadAction.dpadLeft:
        return 'VÄNSTER';
      case HmcGamepadAction.dpadRight:
        return 'HÖGER';
      case HmcGamepadAction.workConfirm:
        return 'A (ARBETA)';
      case HmcGamepadAction.interactBack:
        return 'B (PLOCKA)';
      case HmcGamepadAction.answerPhone:
        return 'X (TELEFON)';
      case HmcGamepadAction.emergencyStop:
        return 'L (NÖDSTOPP)';
      case HmcGamepadAction.drinkCoffee:
        return 'R (KAFFE)';
      case HmcGamepadAction.startPause:
        return 'START';
      case HmcGamepadAction.selectMode:
        return 'SELECT';
    }
  }

  void _onNormalizedEvent(NormalizedGamepadEvent event) {
    final btn = event.button;
    if (btn != null) {
      final action = mapNormalizedButton(btn);
      if (action != null) {
        final down = event.value >= 0.5;
        if (down) {
          _reportSignal('${_actionLabel(action)} · ${event.rawEvent.key}');
        }
        _emitEdge(action, down);
      }
      return;
    }

    final axis = event.axis;
    if (axis == GamepadAxis.leftStickX || axis == GamepadAxis.rightStickX) {
      final left = event.value <= -_axisThreshold;
      final right = event.value >= _axisThreshold;
      if (left) {
        _reportSignal(
          'VÄNSTER · ${event.rawEvent.key}=${event.value.toStringAsFixed(1)}',
        );
      } else if (right) {
        _reportSignal(
          'HÖGER · ${event.rawEvent.key}=${event.value.toStringAsFixed(1)}',
        );
      }
      _emitEdge(HmcGamepadAction.dpadLeft, left);
      _emitEdge(HmcGamepadAction.dpadRight, right);
    } else if (axis == GamepadAxis.leftStickY ||
        axis == GamepadAxis.rightStickY) {
      // Normalized stick Y: +1.0 = up, -1.0 = down
      final up = event.value >= _axisThreshold;
      final down = event.value <= -_axisThreshold;
      if (up) {
        _reportSignal(
          'UPP · ${event.rawEvent.key}=${event.value.toStringAsFixed(1)}',
        );
      } else if (down) {
        _reportSignal(
          'NER · ${event.rawEvent.key}=${event.value.toStringAsFixed(1)}',
        );
      }
      _emitEdge(HmcGamepadAction.dpadUp, up);
      _emitEdge(HmcGamepadAction.dpadDown, down);
    }
  }

  /// Direct raw Android fallback for axes (`AXIS_HAT_X/Y`, `AXIS_X/Y`,
  /// `AXIS_Z/RZ`) and keys (`KEYCODE_DPAD_*`, `KEYCODE_BUTTON_1..12`, plus
  /// `KEYCODE_C..O` when `gamepads_android` captures an 8BitDo Zero in
  /// Keyboard Mode before Flutter's `HardwareKeyboard`).
  void _onRawEvent(GamepadEvent event) {
    final key = event.key;

    // Raw horizontal axes
    if (key == 'AXIS_HAT_X' ||
        key == 'AXIS_X' ||
        key == 'AXIS_Z' ||
        key == 'AXIS_RX') {
      final left = event.value <= -_axisThreshold;
      final right = event.value >= _axisThreshold;
      if (left) {
        _reportSignal('VÄNSTER · $key=${event.value.toStringAsFixed(1)}');
      } else if (right) {
        _reportSignal('HÖGER · $key=${event.value.toStringAsFixed(1)}');
      }
      _emitEdge(HmcGamepadAction.dpadLeft, left);
      _emitEdge(HmcGamepadAction.dpadRight, right);
      return;
    }

    // Raw vertical axes (gamepads_android inverts Y so +1.0 = up, -1.0 = down)
    if (key == 'AXIS_HAT_Y' ||
        key == 'AXIS_Y' ||
        key == 'AXIS_RZ' ||
        key == 'AXIS_RY') {
      final up = event.value >= _axisThreshold;
      final down = event.value <= -_axisThreshold;
      if (up) {
        _reportSignal('UPP · $key=${event.value.toStringAsFixed(1)}');
      } else if (down) {
        _reportSignal('NER · $key=${event.value.toStringAsFixed(1)}');
      }
      _emitEdge(HmcGamepadAction.dpadUp, up);
      _emitEdge(HmcGamepadAction.dpadDown, down);
      return;
    }

    final action = mapRawAndroidKey(
      key,
      includeMobileKeyboardMode: enableMobileKeyboardMode,
    );
    if (action != null) {
      final down = event.value >= 0.5;
      if (down) {
        _reportSignal('${_actionLabel(action)} · $key');
      }
      _emitEdge(action, down);
    } else if (event.value.abs() >= 0.5) {
      _reportSignal('OKÄND · $key=${event.value.toStringAsFixed(1)}');
    }
  }

  bool _isTypingInTextField() {
    try {
      final focus = FocusManager.instance.primaryFocus;
      final widget = focus?.context?.widget;
      return widget is EditableText;
    } catch (_) {
      return false;
    }
  }

  /// Global `HardwareKeyboard` handler for Android controllers (works even on
  /// Title/Pause overlays when the Flame canvas does not hold focus).
  bool handleHardwareKey(KeyEvent event) {
    if (_isTypingInTextField()) return false;

    final action = mapLogicalGamepadKey(
      event.logicalKey,
      includeMobileKeyboardMode: enableMobileKeyboardMode,
    );
    if (action == null) {
      if (enableMobileKeyboardMode && event is KeyDownEvent) {
        final label = event.logicalKey.keyLabel.isNotEmpty
            ? event.logicalKey.keyLabel
            : event.logicalKey.debugName ?? 'key';
        _reportSignal('OKÄND KEY · $label');
      }
      return false;
    }
    if (event is KeyDownEvent) {
      _reportSignal(
        '${_actionLabel(action)} · ${event.logicalKey.debugName ?? event.logicalKey.keyLabel}',
      );
      _emitEdge(action, true);
      return true;
    }
    if (event is KeyUpEvent) {
      _emitEdge(action, false);
      return true;
    }
    return true;
  }

  void _emitEdge(HmcGamepadAction action, bool isDown) {
    final wasDown = _pressed[action] ?? false;
    if (wasDown == isDown) return;
    _pressed[action] = isDown;
    onAction(action, isDown);
  }

  static HmcGamepadAction? mapRawAndroidKey(
    String key, {
    bool includeMobileKeyboardMode = false,
  }) {
    switch (key) {
      case 'KEYCODE_DPAD_UP':
        return HmcGamepadAction.dpadUp;
      case 'KEYCODE_DPAD_DOWN':
        return HmcGamepadAction.dpadDown;
      case 'KEYCODE_DPAD_LEFT':
        return HmcGamepadAction.dpadLeft;
      case 'KEYCODE_DPAD_RIGHT':
        return HmcGamepadAction.dpadRight;
      case 'KEYCODE_BUTTON_1':
        return HmcGamepadAction.workConfirm;
      case 'KEYCODE_BUTTON_2':
        return HmcGamepadAction.interactBack;
      case 'KEYCODE_BUTTON_3':
      case 'KEYCODE_BUTTON_4':
        return HmcGamepadAction.answerPhone;
      case 'KEYCODE_BUTTON_5':
      case 'KEYCODE_BUTTON_7':
        return HmcGamepadAction.emergencyStop;
      case 'KEYCODE_BUTTON_6':
      case 'KEYCODE_BUTTON_8':
        return HmcGamepadAction.drinkCoffee;
      case 'KEYCODE_BUTTON_9':
      case 'KEYCODE_BUTTON_11':
        return HmcGamepadAction.selectMode;
      case 'KEYCODE_BUTTON_10':
      case 'KEYCODE_BUTTON_12':
        return HmcGamepadAction.startPause;
    }

    if (includeMobileKeyboardMode) {
      switch (key) {
        case 'KEYCODE_C':
          return HmcGamepadAction.dpadUp;
        case 'KEYCODE_D':
          return HmcGamepadAction.dpadDown;
        case 'KEYCODE_E':
          return HmcGamepadAction.dpadLeft;
        case 'KEYCODE_F':
          return HmcGamepadAction.dpadRight;
        case 'KEYCODE_G':
          return HmcGamepadAction.workConfirm;
        case 'KEYCODE_J':
          return HmcGamepadAction.interactBack;
        case 'KEYCODE_H':
        case 'KEYCODE_I':
          return HmcGamepadAction.answerPhone;
        case 'KEYCODE_K':
          return HmcGamepadAction.emergencyStop;
        case 'KEYCODE_M':
          return HmcGamepadAction.drinkCoffee;
        case 'KEYCODE_N':
          return HmcGamepadAction.selectMode;
        case 'KEYCODE_O':
          return HmcGamepadAction.startPause;
      }
    }

    return null;
  }

  static HmcGamepadAction? mapNormalizedButton(GamepadButton button) {
    switch (button) {
      case GamepadButton.dpadUp:
        return HmcGamepadAction.dpadUp;
      case GamepadButton.dpadDown:
        return HmcGamepadAction.dpadDown;
      case GamepadButton.dpadLeft:
        return HmcGamepadAction.dpadLeft;
      case GamepadButton.dpadRight:
        return HmcGamepadAction.dpadRight;
      case GamepadButton.a:
        return HmcGamepadAction.workConfirm;
      case GamepadButton.b:
        return HmcGamepadAction.interactBack;
      case GamepadButton.x:
      case GamepadButton.y:
        return HmcGamepadAction.answerPhone;
      case GamepadButton.leftBumper:
      case GamepadButton.leftTrigger:
        return HmcGamepadAction.emergencyStop;
      case GamepadButton.rightBumper:
      case GamepadButton.rightTrigger:
        return HmcGamepadAction.drinkCoffee;
      case GamepadButton.start:
        return HmcGamepadAction.startPause;
      case GamepadButton.back:
        return HmcGamepadAction.selectMode;
      case GamepadButton.home:
      case GamepadButton.leftStick:
      case GamepadButton.rightStick:
      case GamepadButton.touchpad:
        return null;
    }
  }

  static HmcGamepadAction? mapLogicalGamepadKey(
    LogicalKeyboardKey key, {
    bool includeMobileKeyboardMode = false,
  }) {
    if (key == LogicalKeyboardKey.gameButtonA ||
        key == LogicalKeyboardKey.gameButton1) {
      return HmcGamepadAction.workConfirm;
    }
    if (key == LogicalKeyboardKey.gameButtonB ||
        key == LogicalKeyboardKey.gameButton2) {
      return HmcGamepadAction.interactBack;
    }
    if (key == LogicalKeyboardKey.gameButtonX ||
        key == LogicalKeyboardKey.gameButtonY ||
        key == LogicalKeyboardKey.gameButton3 ||
        key == LogicalKeyboardKey.gameButton4) {
      return HmcGamepadAction.answerPhone;
    }
    if (key == LogicalKeyboardKey.gameButtonLeft1 ||
        key == LogicalKeyboardKey.gameButtonLeft2 ||
        key == LogicalKeyboardKey.gameButton5 ||
        key == LogicalKeyboardKey.gameButton7) {
      return HmcGamepadAction.emergencyStop;
    }
    if (key == LogicalKeyboardKey.gameButtonRight1 ||
        key == LogicalKeyboardKey.gameButtonRight2 ||
        key == LogicalKeyboardKey.gameButton6 ||
        key == LogicalKeyboardKey.gameButton8) {
      return HmcGamepadAction.drinkCoffee;
    }
    if (key == LogicalKeyboardKey.gameButtonStart ||
        key == LogicalKeyboardKey.gameButton10 ||
        key == LogicalKeyboardKey.gameButton12) {
      return HmcGamepadAction.startPause;
    }
    if (key == LogicalKeyboardKey.gameButtonSelect ||
        key == LogicalKeyboardKey.gameButton9 ||
        key == LogicalKeyboardKey.gameButton11) {
      return HmcGamepadAction.selectMode;
    }

    if (includeMobileKeyboardMode) {
      // Standard Android D-pad / Select keys
      if (key == LogicalKeyboardKey.arrowUp) return HmcGamepadAction.dpadUp;
      if (key == LogicalKeyboardKey.arrowDown) return HmcGamepadAction.dpadDown;
      if (key == LogicalKeyboardKey.arrowLeft) return HmcGamepadAction.dpadLeft;
      if (key == LogicalKeyboardKey.arrowRight) {
        return HmcGamepadAction.dpadRight;
      }
      if (key == LogicalKeyboardKey.select) return HmcGamepadAction.workConfirm;

      // 8BitDo Zero / Zero 2 Keyboard Mode (Start + R / Start + B on Zero 1):
      // D-pad: c/d/e/f, A: g, B: j, X: h, Y: i, L: k, R: m, Select: n, Start: o
      if (key == LogicalKeyboardKey.keyC) return HmcGamepadAction.dpadUp;
      if (key == LogicalKeyboardKey.keyD) return HmcGamepadAction.dpadDown;
      if (key == LogicalKeyboardKey.keyE) return HmcGamepadAction.dpadLeft;
      if (key == LogicalKeyboardKey.keyF) return HmcGamepadAction.dpadRight;
      if (key == LogicalKeyboardKey.keyG) return HmcGamepadAction.workConfirm;
      if (key == LogicalKeyboardKey.keyJ) return HmcGamepadAction.interactBack;
      if (key == LogicalKeyboardKey.keyH || key == LogicalKeyboardKey.keyI) {
        return HmcGamepadAction.answerPhone;
      }
      if (key == LogicalKeyboardKey.keyK) return HmcGamepadAction.emergencyStop;
      if (key == LogicalKeyboardKey.keyM) return HmcGamepadAction.drinkCoffee;
      if (key == LogicalKeyboardKey.keyN) return HmcGamepadAction.selectMode;
      if (key == LogicalKeyboardKey.keyO) return HmcGamepadAction.startPause;
    }

    return null;
  }
}
