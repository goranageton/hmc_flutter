import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../game/hmc_game.dart';

class MobileControlsOverlay extends StatefulWidget {
  const MobileControlsOverlay({
    super.key,
    required this.game,
    required this.showFullGamepad,
    required this.beltPaused,
    required this.beltEmergencyStopped,
    required this.isCarrying,
  });

  final HmcGame game;
  final bool showFullGamepad;
  final bool beltPaused;
  final bool beltEmergencyStopped;
  final bool isCarrying;

  @override
  State<MobileControlsOverlay> createState() => _MobileControlsOverlayState();
}

class _MobileControlsOverlayState extends State<MobileControlsOverlay> {
  Offset _knob = Offset.zero;
  bool _workPressed = false;
  bool _interactPressed = false;
  bool _estopPressed = false;

  static const double _padRadius = 52.0;
  static const double _knobRadius = 22.0;

  void _updateStick(Offset localPos) {
    final center = const Offset(_padRadius, _padRadius);
    final delta = localPos - center;
    final dist = delta.distance;
    final maxDist = _padRadius - _knobRadius * 0.45;
    final clamped =
        dist > maxDist ? Offset.fromDirection(delta.direction, maxDist) : delta;
    setState(() => _knob = clamped);
    widget.game.setVirtualMove(clamped.dx / maxDist, clamped.dy / maxDist);
  }

  void _resetStick() {
    setState(() => _knob = Offset.zero);
    widget.game.setVirtualMove(0, 0);
  }

  @override
  Widget build(BuildContext context) {
    final estopUrgent = widget.beltPaused && !widget.beltEmergencyStopped;

    return Positioned.fill(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 22, 18),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Left: Optional Virtual Analog Joystick (toggled via gamepad icon)
              if (widget.showFullGamepad)
                GestureDetector(
                  onPanStart: (d) => _updateStick(d.localPosition),
                  onPanUpdate: (d) => _updateStick(d.localPosition),
                  onPanEnd: (_) => _resetStick(),
                  onPanCancel: _resetStick,
                  child: Container(
                    width: _padRadius * 2,
                    height: _padRadius * 2,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0x7A091322),
                      border: Border.all(
                        color: const Color(0xAA38BDF8),
                        width: 2.5,
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        for (final angle in [0.0, pi / 2, pi, -pi / 2])
                          Transform.translate(
                            offset: Offset(cos(angle) * 34, sin(angle) * 34),
                            child: Container(
                              width: 5,
                              height: 5,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0x6694A3B8),
                              ),
                            ),
                          ),
                        Transform.translate(
                          offset: _knob,
                          child: Container(
                            width: _knobRadius * 2,
                            height: _knobRadius * 2,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xCC38BDF8),
                              border: Border.all(
                                color: Colors.white,
                                width: 2,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x88000000),
                                  blurRadius: 6,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                const SizedBox.shrink(),

              // Right: Tactile Helper Buttons (Always Nödstopp + Plocka/Släpp; + Arbeta in gamepad mode)
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // Red/Amber Tactile NÖDSTOPP helper button
                  Listener(
                    onPointerDown: (_) {
                      setState(() => _estopPressed = true);
                      HapticFeedback.mediumImpact();
                      widget.game.requestEmergencyStopAction();
                    },
                    onPointerUp: (_) => setState(() => _estopPressed = false),
                    onPointerCancel: (_) =>
                        setState(() => _estopPressed = false),
                    child: AnimatedScale(
                      scale: _estopPressed ? 0.90 : 1.0,
                      duration: const Duration(milliseconds: 60),
                      child: Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: widget.beltEmergencyStopped
                              ? const Color(0xDDEAB308)
                              : estopUrgent
                                  ? const Color(0xF0DC2626)
                                  : const Color(0xB8B91C1C),
                          border: Border.all(
                            color: estopUrgent
                                ? const Color(0xFFFDE047)
                                : const Color(0xFFFCA5A5),
                            width: estopUrgent ? 3 : 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: estopUrgent
                                  ? const Color(0xAAEF4444)
                                  : const Color(0x99050B16),
                              blurRadius: estopUrgent ? 12 : 4,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              widget.beltEmergencyStopped
                                  ? Icons.play_arrow_rounded
                                  : Icons.pan_tool_rounded,
                              color: widget.beltEmergencyStopped
                                  ? const Color(0xFF091322)
                                  : Colors.white,
                              size: 19,
                            ),
                            Text(
                              widget.beltEmergencyStopped ? 'STARTA' : 'STOPP',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w900,
                                fontSize: 8.5,
                                color: widget.beltEmergencyStopped
                                    ? const Color(0xFF091322)
                                    : Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // Yellow PLOCKA / SLÄPP helper button
                      Listener(
                        onPointerDown: (_) {
                          setState(() => _interactPressed = true);
                          widget.game.triggerInteract();
                        },
                        onPointerUp: (_) =>
                            setState(() => _interactPressed = false),
                        onPointerCancel: (_) =>
                            setState(() => _interactPressed = false),
                        child: AnimatedScale(
                          scale: _interactPressed ? 0.90 : 1.0,
                          duration: const Duration(milliseconds: 60),
                          child: Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _interactPressed
                                  ? const Color(0xFFEAB308)
                                  : const Color(0xCCF59E0B),
                              border: Border.all(
                                color: const Color(0xFFFEF08A),
                                width: 2.2,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x99050B16),
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  widget.isCarrying
                                      ? Icons.download_rounded
                                      : Icons.back_hand_rounded,
                                  color: const Color(0xFF091322),
                                  size: 20,
                                ),
                                Text(
                                  widget.isCarrying ? 'SLÄPP' : 'PLOCKA',
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontWeight: FontWeight.w900,
                                    fontSize: 8.5,
                                    color: Color(0xFF091322),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (widget.showFullGamepad) ...[
                        const SizedBox(width: 10),
                        Listener(
                          onPointerDown: (_) {
                            setState(() => _workPressed = true);
                            HapticFeedback.lightImpact();
                            widget.game.setTouchWorkHeld(true);
                          },
                          onPointerUp: (_) {
                            setState(() => _workPressed = false);
                            widget.game.setTouchWorkHeld(false);
                          },
                          onPointerCancel: (_) {
                            setState(() => _workPressed = false);
                            widget.game.setTouchWorkHeld(false);
                          },
                          child: AnimatedScale(
                            scale: _workPressed ? 0.90 : 1.0,
                            duration: const Duration(milliseconds: 60),
                            child: Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _workPressed
                                    ? const Color(0xFF10B981)
                                    : const Color(0xCC0284C7),
                                border: Border.all(
                                  color: const Color(0xFFBAE6FD),
                                  width: 2.2,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x99050B16),
                                    offset: Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.build_rounded,
                                      color: Colors.white, size: 20),
                                  SizedBox(height: 1),
                                  Text(
                                    'ARBETA',
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontWeight: FontWeight.w900,
                                      fontSize: 9,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
