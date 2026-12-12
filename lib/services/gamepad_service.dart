import 'dart:async';

import 'package:flutter/services.dart';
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
/// `gamepads` package (`NormalizedGamepadEvent`), plus Android `HardwareKeyboard`
/// fallback with duplicate-event suppression.
class GamepadService {
  GamepadService({required this.onAction});

  final GamepadActionCallback onAction;

  StreamSubscription<NormalizedGamepadEvent>? _sub;
  final Map<HmcGamepadAction, bool> _pressed = {};
  final Map<HmcGamepadAction, int> _lastEdgeMs = {};

  static const double _axisThreshold = 0.5;
  static const int _dedupeWindowMs = 45;

  void start() {
    if (_sub != null) return;
    try {
      _sub = Gamepads.normalizedEvents.listen(
        _onNormalizedEvent,
        onError: (_) {},
      );
    } catch (_) {
      // Safe no-op in headless widget tests or platforms without native channel.
    }
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
    _pressed.clear();
    _lastEdgeMs.clear();
  }

  void _onNormalizedEvent(NormalizedGamepadEvent event) {
    final btn = event.button;
    if (btn != null) {
      final action = mapNormalizedButton(btn);
      if (action != null) {
        _emitEdge(action, event.value >= 0.5);
      }
      return;
    }

    final axis = event.axis;
    if (axis == GamepadAxis.leftStickX) {
      _emitEdge(HmcGamepadAction.dpadLeft, event.value <= -_axisThreshold);
      _emitEdge(HmcGamepadAction.dpadRight, event.value >= _axisThreshold);
    } else if (axis == GamepadAxis.leftStickY) {
      // Normalized stick Y: +1.0 = up, -1.0 = down
      _emitEdge(HmcGamepadAction.dpadUp, event.value >= _axisThreshold);
      _emitEdge(HmcGamepadAction.dpadDown, event.value <= -_axisThreshold);
    }
  }

  /// Fallback for Android controllers that surface face/shoulder/start buttons
  /// via Flutter's `HardwareKeyboard`. Returns true if handled.
  bool handleHardwareKey(KeyEvent event) {
    final action = mapLogicalGamepadKey(event.logicalKey);
    if (action == null) return false;
    if (event is KeyDownEvent) {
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

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final lastMs = _lastEdgeMs[action] ?? 0;
    if (nowMs - lastMs < _dedupeWindowMs) {
      return;
    }

    _pressed[action] = isDown;
    _lastEdgeMs[action] = nowMs;
    onAction(action, isDown);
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

  static HmcGamepadAction? mapLogicalGamepadKey(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.gameButtonA) {
      return HmcGamepadAction.workConfirm;
    }
    if (key == LogicalKeyboardKey.gameButtonB) {
      return HmcGamepadAction.interactBack;
    }
    if (key == LogicalKeyboardKey.gameButtonX ||
        key == LogicalKeyboardKey.gameButtonY) {
      return HmcGamepadAction.answerPhone;
    }
    if (key == LogicalKeyboardKey.gameButtonLeft1 ||
        key == LogicalKeyboardKey.gameButtonLeft2) {
      return HmcGamepadAction.emergencyStop;
    }
    if (key == LogicalKeyboardKey.gameButtonRight1 ||
        key == LogicalKeyboardKey.gameButtonRight2) {
      return HmcGamepadAction.drinkCoffee;
    }
    if (key == LogicalKeyboardKey.gameButtonStart) {
      return HmcGamepadAction.startPause;
    }
    if (key == LogicalKeyboardKey.gameButtonSelect) {
      return HmcGamepadAction.selectMode;
    }
    return null;
  }
}
