import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../models/game_models.dart';

class GameHud extends StatelessWidget {
  const GameHud({
    super.key,
    required this.hud,
    required this.sfxEnabled,
    required this.musicEnabled,
    required this.touchControlsVisible,
    required this.isMobile,
    required this.onToggleSfx,
    required this.onToggleMusic,
    required this.onToggleTouchControls,
    required this.onPause,
    required this.onSkipBreak,
    required this.onAnswerPhone,
    required this.onDrinkCoffee,
  });

  final HudSnapshot hud;
  final bool sfxEnabled;
  final bool musicEnabled;
  final bool touchControlsVisible;
  final bool isMobile;
  final VoidCallback onToggleSfx;
  final VoidCallback onToggleMusic;
  final VoidCallback onToggleTouchControls;
  final VoidCallback onPause;
  final VoidCallback onSkipBreak;
  final VoidCallback onAnswerPhone;
  final VoidCallback onDrinkCoffee;

  String _formatClock(int totalSeconds) {
    final s = max(0, totalSeconds);
    final mins = s ~/ 60;
    final secs = s % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isLowTime = hud.timeRemaining <= 20;
    final pauseSecsLeft = max(0, (10 - hud.beltPauseElapsed).ceil());

    final Color clockBorder;
    final Color clockBg;
    final Color clockFg;
    if (hud.activeBreak != null) {
      clockBorder = const Color(0xFFFBBF24);
      clockBg = const Color(0xE6451A03);
      clockFg = const Color(0xFFFDE68A);
    } else if (hud.timeFlash == TimeFlashKind.bonus) {
      clockBorder = const Color(0xFF34D399);
      clockBg = const Color(0xFF022C22);
      clockFg = const Color(0xFF6EE7B7);
    } else if (hud.timeFlash == TimeFlashKind.penalty ||
        hud.timeFlash == TimeFlashKind.penalty5 ||
        hud.timeFlash == TimeFlashKind.penalty20 ||
        hud.timeFlash == TimeFlashKind.missed ||
        isLowTime) {
      clockBorder = const Color(0xFFEF4444);
      clockBg = const Color(0xFF450A0A);
      clockFg = const Color(0xFFFCA5A5);
    } else {
      clockBorder = const Color(0xFF335A8C);
      clockBg = const Color(0xFF081426);
      clockFg = Colors.white;
    }

    final String clockSub = hud.activeBreak != null
        ? 'KL ${hud.shiftClockLabel} · RAST'
        : switch (hud.timeFlash) {
            TimeFlashKind.bonus => '+20s BONUS!',
            TimeFlashKind.missed => 'MISSAT! +1 FEL',
            TimeFlashKind.penalty20 => '-20s FEL SVAR!',
            TimeFlashKind.penalty5 => '-5s FEL NAMN!',
            TimeFlashKind.penalty => '-10s STRAFF!',
            TimeFlashKind.none => 'KL ${hud.shiftClockLabel} · T${hud.tempoLevel}',
          };

    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isShortScreen = constraints.maxHeight < 460;
          final topBarMaxHeight =
              isShortScreen ? max(42.0, constraints.maxHeight * 0.145) : 64.0;

          return Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isShortScreen ? 8 : 12,
              vertical: isShortScreen ? 3 : 6,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Top Arcade Bar: natural-width Row inside FittedBox(scaleDown)
                // so ALL 3 Behovslista items, Clock, Stats & Buttons ALWAYS fit with zero clipping!
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth,
                    maxHeight: topBarMaxHeight,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topCenter,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xF20C1D36),
                        border: Border.all(
                          color: const Color(0xFF274772),
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(4),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0xBF050B16),
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // 1. Left: 3-Item Behovslista (all 3 always 100% visible)
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'BEHOVSLISTA',
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10,
                                  color: Color(0xFFFCD34D),
                                ),
                              ),
                              Text(
                                '3 i följd = +20s',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF6EE7B7),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: hud.orderBonusFlash || hud.orderResetFlash
                                ? const EdgeInsets.all(2)
                                : EdgeInsets.zero,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              border: hud.orderBonusFlash
                                  ? Border.all(
                                      color: const Color(0xFF34D399), width: 2)
                                  : hud.orderResetFlash
                                      ? Border.all(
                                          color: const Color(0xFFFBBF24),
                                          width: 2)
                                      : null,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: List.generate(
                                hud.orderItems.length,
                                (idx) {
                                  final type = hud.orderItems[idx];
                                  final def = deviceMap[type]!;
                                  final isDone = idx < hud.orderCompletedIndex;
                                  final isNext = idx == hud.orderCompletedIndex;
                                  return Container(
                                    margin: EdgeInsets.only(
                                      right: idx < hud.orderItems.length - 1
                                          ? 5
                                          : 0,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDone
                                          ? const Color(0xCC022C22)
                                          : isNext
                                              ? const Color(0xFF18355C)
                                              : const Color(0xFF102542),
                                      border: Border.all(
                                        color: isDone
                                            ? const Color(0xFF10B981)
                                            : isNext
                                                ? const Color(0xFFFBBF24)
                                                : const Color(0xFF2B4A73),
                                        width: 1.8,
                                      ),
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          isDone ? '✓' : '${idx + 1}',
                                          style: TextStyle(
                                            fontFamily: 'monospace',
                                            fontWeight: FontWeight.w900,
                                            fontSize: 10.5,
                                            color: isDone
                                                ? const Color(0xFF6EE7B7)
                                                : isNext
                                                    ? const Color(0xFFFCD34D)
                                                    : const Color(0xFF94A3B8),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Image.asset(
                                          'assets/images/${def.assetName}',
                                          width: 26,
                                          height: 26,
                                          filterQuality: FilterQuality.medium,
                                        ),
                                        const SizedBox(width: 5),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              def.shortName,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: Colors.white,
                                              ),
                                            ),
                                            if (def.requiresPortalUnlink)
                                              const Text(
                                                '+ Portal',
                                                style: TextStyle(
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w700,
                                                  color: Color(0xFF7DD3FC),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),

                          const SizedBox(width: 12),

                          // 2. Center: Compact Countdown & Shift Clock
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: clockBg,
                              border: Border.all(color: clockBorder, width: 2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _formatClock(hud.timeRemaining),
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontWeight: FontWeight.w900,
                                    fontSize: 19,
                                    color: clockFg,
                                    height: 1.0,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  clockSub,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontWeight: FontWeight.w800,
                                    fontSize: 9.5,
                                    color: Color(0xFFF1F5F9),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(width: 12),

                          // 3. Right: Felrapporter, Combo/Kaffe, Score, Belt & Buttons
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: hud.incidentReports >= 2
                                  ? const Color(0xE6450A0A)
                                  : hud.incidentReports == 1
                                      ? const Color(0xCC451A03)
                                      : const Color(0xFF081426),
                              border: Border.all(
                                color: hud.incidentReports >= 2
                                    ? const Color(0xFFEF4444)
                                    : hud.incidentReports == 1
                                        ? const Color(0xFFFBBF24)
                                        : const Color(0xFF2C4F7D),
                                width: 1.8,
                              ),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.warning_amber_rounded,
                                  size: 14,
                                  color: hud.incidentReports >= 2
                                      ? const Color(0xFFF87171)
                                      : hud.incidentReports == 1
                                          ? const Color(0xFFFCD34D)
                                          : const Color(0xFF94A3B8),
                                ),
                                const SizedBox(width: 4),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text(
                                      'Fel',
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        color: Color(0xFFCBD5E1),
                                      ),
                                    ),
                                    Text(
                                      '${hud.incidentReports}/${hud.maxIncidentReports}',
                                      style: const TextStyle(
                                        fontFamily: 'monospace',
                                        fontWeight: FontWeight.w900,
                                        fontSize: 12.5,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),

                          if (hud.comboMultiplier > 1.0) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xCC3B0764),
                                border: Border.all(
                                  color: const Color(0xFFC084FC),
                                  width: 1.6,
                                ),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                hud.comboMultiplier >= 3.0
                                    ? '3x PROFFS!'
                                    : '${hud.comboMultiplier}x FLYT',
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10,
                                  color: Color(0xFFF5D0FE),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          // Clickable Energi / Trötthet bar (tap to walk to Fika table & drink coffee!)
                          Tooltip(
                            message: 'Energi · Tryck för att dricka kaffe',
                            child: InkWell(
                              onTap: onDrinkCoffee,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: hud.isTired
                                      ? const Color(0xE67F1D1D)
                                      : hud.coffeeBoostLeft > 0
                                          ? const Color(0xCC451A03)
                                          : const Color(0xFF081426),
                                  border: Border.all(
                                    color: hud.isTired
                                        ? const Color(0xFFEF4444)
                                        : hud.coffeeBoostLeft > 0
                                            ? const Color(0xFFFBBF24)
                                            : const Color(0xFF2C4F7D),
                                    width: hud.isTired ? 2.2 : 1.6,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.coffee_rounded,
                                      size: 14,
                                      color: hud.isTired
                                          ? const Color(0xFFFCA5A5)
                                          : hud.coffeeBoostLeft > 0
                                              ? const Color(0xFFFDE047)
                                              : const Color(0xFF6EE7B7),
                                    ),
                                    const SizedBox(width: 5),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          hud.isTired
                                              ? 'TRÖTT!'
                                              : hud.coffeeBoostLeft > 0
                                                  ? 'BOOST ${hud.coffeeBoostLeft.ceil()}s'
                                                  : 'ENERGI ${hud.energy.round()}%',
                                          style: TextStyle(
                                            fontFamily: 'monospace',
                                            fontWeight: FontWeight.w900,
                                            fontSize: 8.5,
                                            color: hud.isTired
                                                ? const Color(0xFFFDE047)
                                                : hud.coffeeBoostLeft > 0
                                                    ? const Color(0xFFFDE047)
                                                    : const Color(0xFFE2E8F0),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        SizedBox(
                                          width: 56,
                                          height: 6,
                                          child: ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(2),
                                            child: LinearProgressIndicator(
                                              value: (hud.energy / 100.0)
                                                  .clamp(0.0, 1.0),
                                              backgroundColor:
                                                  const Color(0xFF1E293B),
                                              color: hud.isTired
                                                  ? const Color(0xFFEF4444)
                                                  : hud.energy < 55
                                                      ? const Color(0xFFFBBF24)
                                                      : const Color(0xFF34D399),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),

                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${hud.score} p',
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13.5,
                                  color: Color(0xFFFDE047),
                                ),
                              ),
                              Text(
                                hud.beltEmergencyStopped
                                    ? 'NÖDSTOPP'
                                    : hud.beltPaused
                                        ? 'PAUS ${pauseSecsLeft}s'
                                        : 'Band ${hud.beltOccupancy}/${hud.beltCapacity}',
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w800,
                                  fontSize: 10.5,
                                  color: hud.beltEmergencyStopped
                                      ? const Color(0xFFFDE047)
                                      : hud.beltPaused
                                          ? const Color(0xFFFCA5A5)
                                          : const Color(0xFFF1F5F9),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 8),

                          _HudIconButton(
                            icon: Icons.music_note_rounded,
                            active: musicEnabled,
                            activeColor: const Color(0xFF7DD3FC),
                            tooltip: 'Musik (M)',
                            onTap: onToggleMusic,
                          ),
                          const SizedBox(width: 4),
                          _HudIconButton(
                            icon: sfxEnabled
                                ? Icons.volume_up_rounded
                                : Icons.volume_off_rounded,
                            active: sfxEnabled,
                            activeColor: const Color(0xFF6EE7B7),
                            tooltip: 'Ljudeffekter (L)',
                            onTap: onToggleSfx,
                          ),
                          const SizedBox(width: 4),
                          _HudIconButton(
                            icon: Icons.gamepad_rounded,
                            active: touchControlsVisible,
                            activeColor: const Color(0xFFFCD34D),
                            tooltip: 'Visa/dölj styrspak',
                            onTap: onToggleTouchControls,
                          ),
                          const SizedBox(width: 4),
                          _HudIconButton(
                            icon: Icons.pause_rounded,
                            active: true,
                            activeColor: Colors.white,
                            tooltip: 'Pausa (Esc)',
                            onTap: onPause,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Bottom contextual banners (NO keyboard control hints on Android/iOS!)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomCenter,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hud.phoneRinging &&
                          hud.supportCall == null &&
                          hud.activeBreak == null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: InkWell(
                            onTap: onAnswerPhone,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xF2450A0A),
                                border: Border.all(
                                  color: const Color(0xFFF87171),
                                  width: 2,
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.phone_in_talk_rounded,
                                    color: Color(0xFFFCD34D),
                                    size: 16,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    isMobile
                                        ? 'SUPPORTTELEFONEN RINGER! (${max(1, hud.phoneRingTimeLeft.ceil())}s) · Tryck för att svara'
                                        : 'SUPPORTTELEFONEN RINGER! (${max(1, hud.phoneRingTimeLeft.ceil())}s) · Tryck här eller [E]',
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                      color: Color(0xFFFDE68A),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      if (hud.activeBreak != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xF21A1208),
                            border: Border.all(
                              color: const Color(0xFFFBBF24),
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 10,
                            runSpacing: 4,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.coffee_rounded,
                                    color: Color(0xFFFCD34D),
                                    size: 16,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    hud.activeBreak!.title,
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontWeight: FontWeight.w900,
                                      fontSize: 11.5,
                                      color: Color(0xFFFCD34D),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                hud.activeBreak!.subtitle,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFFFEF3C7),
                                ),
                              ),
                              SizedBox(
                                width: 88,
                                height: 8,
                                child: LinearProgressIndicator(
                                  value: hud.activeBreak!.progress,
                                  backgroundColor: const Color(0xFF0D0A05),
                                  color: const Color(0xFFFBBF24),
                                ),
                              ),
                              TextButton(
                                onPressed: onSkipBreak,
                                style: TextButton.styleFrom(
                                  backgroundColor: const Color(0x33F59E0B),
                                  foregroundColor: const Color(0xFFFDE68A),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  side: const BorderSide(
                                      color: Color(0xFFFBBF24)),
                                ),
                                child: Text(
                                  isMobile ? 'KLAR' : '[SPACE] KLAR',
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontWeight: FontWeight.w900,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else if (!isMobile && hud.activePrompt != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xF5071324),
                            border: Border.all(
                              color: const Color(0xFF38BDF8),
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            hud.activePrompt!,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFFEF08A),
                            ),
                          ),
                        )
                      else if (!isMobile && !touchControlsVisible)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xCC0B1B33),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'WASD / Pilar Gå · E / Shift Plocka & Lägg · Mellanslag Arbeta · Esc Paus',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HudIconButton extends StatelessWidget {
  const _HudIconButton({
    required this.icon,
    required this.active,
    required this.activeColor,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final bool active;
  final Color activeColor;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: active ? const Color(0xFF16345C) : const Color(0xFF0D1829),
            border: Border.all(
              color: active ? const Color(0xFF3B669E) : const Color(0xFF334155),
              width: 1.8,
            ),
            borderRadius: BorderRadius.circular(3),
          ),
          child: Icon(
            icon,
            size: 16,
            color: active ? activeColor : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }
}
