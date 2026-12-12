import 'package:material_ui/material_ui.dart';

import '../models/game_models.dart';
import '../services/highscore_service.dart';
import 'hmc_logo.dart';

/// Ensures every modal/menu scales down cleanly inside [SafeArea] on small
/// landscape mobile screens while rendering at crisp 1:1 scale on desktop.
class _ScaledOverlayFrame extends StatelessWidget {
  const _ScaledOverlayFrame({
    required this.backdropColor,
    required this.designWidth,
    required this.child,
    this.onBackdropTap,
  });

  final Color backdropColor;
  final double designWidth;
  final Widget child;
  final VoidCallback? onBackdropTap;

  @override
  Widget build(BuildContext context) {
    final content = SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SizedBox(
              width: constraints.maxWidth,
              height: constraints.maxHeight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: SizedBox(
                  width: designWidth,
                  child: GestureDetector(
                    onTap: onBackdropTap != null ? () {} : null,
                    child: child,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );

    if (onBackdropTap != null) {
      return GestureDetector(
        onTap: onBackdropTap,
        child: Container(color: backdropColor, child: content),
      );
    }
    return Container(color: backdropColor, child: content);
  }
}

// ============================================================================
// TITLE OVERLAY
// ============================================================================

class TitleOverlay extends StatelessWidget {
  const TitleOverlay({
    super.key,
    required this.highScores,
    required this.shiftMode,
    required this.sfxEnabled,
    required this.musicEnabled,
    required this.onSelectShiftMode,
    required this.onStart,
    required this.onToggleSfx,
    required this.onToggleMusic,
  });

  final List<HighScoreEntry> highScores;
  final ShiftMode shiftMode;
  final bool sfxEnabled;
  final bool musicEnabled;
  final void Function(ShiftMode mode) onSelectShiftMode;
  final VoidCallback onStart;
  final VoidCallback onToggleSfx;
  final VoidCallback onToggleMusic;

  @override
  Widget build(BuildContext context) {
    return _ScaledOverlayFrame(
      backdropColor: const Color(0xD108162B),
      designWidth: 600,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF0E2544),
          border: Border.all(color: const Color(0xFF3A6BA5), width: 3),
          borderRadius: BorderRadius.circular(6),
          boxShadow: const [
            BoxShadow(
              color: Color(0xCC040A14),
              blurRadius: 24,
              offset: Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Audio toggles row
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _MiniToggleChip(
                  icon: Icons.music_note_rounded,
                  label: musicEnabled ? 'MUSIK PÅ' : 'MUSIK AV',
                  active: musicEnabled,
                  activeColor: const Color(0xFF7DD3FC),
                  onTap: onToggleMusic,
                ),
                const SizedBox(width: 8),
                _MiniToggleChip(
                  icon: sfxEnabled
                      ? Icons.volume_up_rounded
                      : Icons.volume_off_rounded,
                  label: sfxEnabled ? 'LJUD PÅ' : 'LJUD AV',
                  active: sfxEnabled,
                  activeColor: const Color(0xFF6EE7B7),
                  onTap: onToggleSfx,
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Portrait + HMC Logo
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    color: const Color(0xFF102747),
                    border: Border.all(
                      color: const Color(0xFF3B6CA8),
                      width: 2.5,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        'assets/images/technician_portrait.png',
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.none,
                      ),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          width: double.infinity,
                          color: const Color(0xD9081529),
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: const Text(
                            'TEKNIKER',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w900,
                              fontSize: 8.5,
                              color: Color(0xFF7DD3FC),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                const HmcLogo(),
              ],
            ),
            const SizedBox(height: 14),

            // Shift Mode Selector (Snabbpass 3 min vs Heldagspass 10 min)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _ShiftModeButton(
                  title: 'SNABBPASS',
                  subtitle: '3 min · Högt tempo',
                  selected: shiftMode == ShiftMode.quick3Min,
                  onTap: () => onSelectShiftMode(ShiftMode.quick3Min),
                ),
                const SizedBox(width: 10),
                _ShiftModeButton(
                  title: 'HELDAGSPASS',
                  subtitle: '10 min · 07:00–16:00',
                  selected: shiftMode == ShiftMode.full10Min,
                  onTap: () => onSelectShiftMode(ShiftMode.full10Min),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Local Highscores
            Container(
              width: 420,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xEB0B1C35),
                border: Border.all(color: const Color(0xFF2B4D7A)),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.emoji_events_rounded,
                          color: Color(0xFFFBBF24), size: 16),
                      const SizedBox(width: 6),
                      Text(
                        shiftMode == ShiftMode.quick3Min
                            ? 'TOPPLISTA · SNABBPASS (3 MIN)'
                            : 'TOPPLISTA · HELDAGSPASS (10 MIN)',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w900,
                          fontSize: 11,
                          color: Color(0xFFFCD34D),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < highScores.take(5).length; i++)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      decoration: BoxDecoration(
                        border: i > 0
                            ? const Border(
                                top: BorderSide(color: Color(0xFF1E395C)),
                              )
                            : null,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              SizedBox(
                                width: 26,
                                child: Text(
                                  '#${i + 1}',
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontWeight: FontWeight.w900,
                                    fontSize: 10,
                                    color: i == 0
                                        ? const Color(0xFFFCD34D)
                                        : i == 1
                                            ? const Color(0xFFCBD5E1)
                                            : i == 2
                                                ? const Color(0xFFFDBA74)
                                                : const Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              Text(
                                highScores[i].name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                  color: Color(0xFFF1F5F9),
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Text(
                                '${highScores[i].completedItems} st',
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                  color: Color(0xFF94A3B8),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                '${highScores[i].score}',
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12,
                                  color: Color(0xFFFCD34D),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Start Button
            ElevatedButton.icon(
              onPressed: onStart,
              icon: const Icon(Icons.play_arrow_rounded, size: 22),
              label: const Text(
                'STARTA SKIFTET',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF59E0B),
                foregroundColor: const Color(0xFF091322),
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                  side: const BorderSide(color: Color(0xFFFEF08A), width: 2),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Windows: WASD/Pilar · E Plocka · Mellanslag Arbeta · Esc Paus\nMobil: Tryck på spelplanen eller använd styrspak + PLOCKA/ARBETA\n8BitDo / Handkontroll: D-pad Gå · B Plocka · A Arbeta · L Nödstopp · R Kaffe',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10.5,
                color: Color(0xFFCBD5E1),
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// PAUSE OVERLAY
// ============================================================================

class PauseOverlay extends StatelessWidget {
  const PauseOverlay({
    super.key,
    required this.sfxEnabled,
    required this.musicEnabled,
    required this.onResume,
    required this.onRestart,
    required this.onReturnTitle,
    required this.onToggleSfx,
    required this.onToggleMusic,
    this.focusedIndex,
  });

  final bool sfxEnabled;
  final bool musicEnabled;
  final VoidCallback onResume;
  final VoidCallback onRestart;
  final VoidCallback onReturnTitle;
  final VoidCallback onToggleSfx;
  final VoidCallback onToggleMusic;
  final int? focusedIndex;

  BorderSide _focusSide(int index, Color normalColor) {
    if (focusedIndex == index) {
      return const BorderSide(color: Color(0xFFFDE047), width: 3);
    }
    return BorderSide(color: normalColor, width: 1.5);
  }

  @override
  Widget build(BuildContext context) {
    return _ScaledOverlayFrame(
      backdropColor: const Color(0xD1071324),
      designWidth: 360,
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: const Color(0xFF0E2544),
          border: Border.all(color: const Color(0xFF3A6BA5), width: 3),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'PAUSAD',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w900,
                fontSize: 22,
                color: Color(0xFFFCD34D),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: onResume,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('FORTSÄTT SKIFTET'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF34D399),
                foregroundColor: const Color(0xFF071324),
                padding: const EdgeInsets.symmetric(vertical: 12),
                side: _focusSide(0, const Color(0xFF34D399)),
                textStyle: const TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: onRestart,
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text('STARTA OM'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFBBF24),
                foregroundColor: const Color(0xFF071324),
                padding: const EdgeInsets.symmetric(vertical: 12),
                side: _focusSide(1, const Color(0xFFFBBF24)),
                textStyle: const TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onToggleMusic,
              icon: const Icon(Icons.music_note_rounded, size: 16),
              label: Text('Musik: ${musicEnabled ? "På" : "Av"}'),
              style: OutlinedButton.styleFrom(
                foregroundColor: musicEnabled
                    ? const Color(0xFF7DD3FC)
                    : const Color(0xFF94A3B8),
                side: _focusSide(2, const Color(0xFF3B669E)),
              ),
            ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: onToggleSfx,
              icon: Icon(
                sfxEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                size: 16,
              ),
              label: Text('Ljudeffekter: ${sfxEnabled ? "På" : "Av"}'),
              style: OutlinedButton.styleFrom(
                foregroundColor: sfxEnabled
                    ? const Color(0xFF6EE7B7)
                    : const Color(0xFF94A3B8),
                side: _focusSide(3, const Color(0xFF3B669E)),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onReturnTitle,
              icon: const Icon(Icons.home_rounded, size: 16),
              label: const Text('Till startskärmen'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFE2E8F0),
                side: _focusSide(4, const Color(0xFF2A4A74)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// GAME OVER OVERLAY
// ============================================================================

class GameOverOverlay extends StatefulWidget {
  const GameOverOverlay({
    super.key,
    required this.summary,
    required this.highScores,
    required this.onSaveScore,
    required this.onPlayAgain,
    required this.onReturnTitle,
    this.focusedIndex,
  });

  final HudSnapshot summary;
  final List<HighScoreEntry> highScores;
  final Future<void> Function(String name) onSaveScore;
  final VoidCallback onPlayAgain;
  final VoidCallback onReturnTitle;
  final int? focusedIndex;

  @override
  State<GameOverOverlay> createState() => _GameOverOverlayState();
}

class _GameOverOverlayState extends State<GameOverOverlay> {
  final TextEditingController _nameCtrl =
      TextEditingController(text: 'TEKNIKER');
  bool _saved = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saved) return;
    await widget.onSaveScore(_nameCtrl.text);
    if (mounted) setState(() => _saved = true);
  }

  @override
  Widget build(BuildContext context) {
    final byIncidents =
        widget.summary.gameOverReason == GameOverReason.incidents;
    final canSave = HighScoreService.isQualifyingScore(
      widget.summary.score,
      widget.highScores,
    );

    return _ScaledOverlayFrame(
      backdropColor: const Color(0xDC071324),
      designWidth: 560,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF0E2544),
          border: Border.all(
            color: byIncidents
                ? const Color(0xFFEF4444)
                : const Color(0xFF3A6BA5),
            width: 3,
          ),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              byIncidents ? 'GAME OVER — 3 FELRAPPORTER!' : 'SKIFTET SLUT!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w900,
                fontSize: 20,
                color: byIncidents
                    ? const Color(0xFFF87171)
                    : const Color(0xFFFCD34D),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              byIncidents
                  ? 'Du fick 3 felrapporter under arbetspasset — skiftet avbröts omedelbart.'
                  : 'Klockan slog 16:00 (00:00 kvar) — här är din resultatrapport från HMC.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Color(0xFFCBD5E1)),
            ),
            const SizedBox(height: 14),

            // Stats Grid
            Row(
              children: [
                _StatBox(
                  label: 'Slutpoäng',
                  value: '${widget.summary.score}',
                  color: const Color(0xFFFCD34D),
                ),
                const SizedBox(width: 8),
                _StatBox(
                  label: 'Klara',
                  value: '${widget.summary.completedItems}',
                  color: const Color(0xFF6EE7B7),
                ),
                const SizedBox(width: 8),
                _StatBox(
                  label: 'Listor',
                  value: '${widget.summary.completedOrders}',
                  color: const Color(0xFF7DD3FC),
                ),
                const SizedBox(width: 8),
                _StatBox(
                  label: 'Felrapp.',
                  value:
                      '${widget.summary.incidentReports}/${widget.summary.maxIncidentReports}',
                  color: widget.summary.incidentReports > 0
                      ? const Color(0xFFF87171)
                      : const Color(0xFF6EE7B7),
                ),
              ],
            ),

            if (canSave && !_saved) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF132C4F),
                  border: Border.all(color: const Color(0x99FBBF24)),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _nameCtrl,
                        maxLength: 10,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                        decoration: const InputDecoration(
                          counterText: '',
                          labelText: 'NYTT REKORD! DITT NAMN',
                          labelStyle: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                            color: Color(0xFFFCD34D),
                          ),
                          isDense: true,
                          filled: true,
                          fillColor: Color(0xFF081529),
                          border: OutlineInputBorder(),
                        ),
                        onSubmitted: (_) => _submit(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF34D399),
                        foregroundColor: const Color(0xFF071324),
                      ),
                      child: const Text(
                        'SPARA',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_saved) ...[
              const SizedBox(height: 10),
              const Text(
                'Resultatet sparades i topplistan!',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF6EE7B7),
                ),
              ),
            ],

            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: widget.onPlayAgain,
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: const Text('SPELA IGEN'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF59E0B),
                    foregroundColor: const Color(0xFF091322),
                    side: widget.focusedIndex == 0
                        ? const BorderSide(color: Color(0xFFFDE047), width: 3)
                        : null,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: widget.onReturnTitle,
                  icon: const Icon(Icons.home_rounded, size: 16),
                  label: const Text('Startskärm'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: widget.focusedIndex == 1
                        ? const BorderSide(color: Color(0xFFFDE047), width: 3)
                        : const BorderSide(color: Color(0xFF2B4D7A)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// PORTAL TERMINAL OVERLAY (Leverantörsportal 4-choice)
// ============================================================================

class PortalTerminalOverlay extends StatelessWidget {
  const PortalTerminalOverlay({
    super.key,
    required this.portal,
    required this.onSelectName,
    required this.onClose,
    this.focusedIndex,
  });

  final PortalPromptState portal;
  final void Function(String name) onSelectName;
  final VoidCallback onClose;
  final int? focusedIndex;

  @override
  Widget build(BuildContext context) {
    final def = deviceMap[portal.deviceType]!;
    return _ScaledOverlayFrame(
      backdropColor: const Color(0x8C040D1A),
      designWidth: 440,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFA07192E),
          border: Border.all(
            color: portal.errorFlash
                ? const Color(0xFFEF4444)
                : const Color(0xFF38BDF8),
            width: 2.5,
          ),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: portal.errorFlash
                    ? const Color(0xE6450A0A)
                    : const Color(0xFF0E2D52),
                border: Border(
                  bottom: BorderSide(
                    color: portal.errorFlash
                        ? const Color(0xFFDC2626)
                        : const Color(0xFF1E4675),
                    width: 2,
                  ),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.monitor_rounded,
                          color: Color(0xFF7DD3FC), size: 18),
                      SizedBox(width: 8),
                      Text(
                        'LEVERANTÖRSPORTAL',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                          color: Color(0xFFE0F2FE),
                        ),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: onClose,
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFFCBD5E1),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: const BorderSide(color: Color(0xFF2C5E96)),
                    ),
                    child: const Text(
                      '[ESC] STÄNG',
                      style: TextStyle(fontFamily: 'monospace', fontSize: 10),
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  // Device + Target Brukare
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0C2340),
                      border: Border.all(
                        color: const Color(0xFF2A5C94),
                        width: 2,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF071629),
                            border: Border.all(color: const Color(0xFF2C5E96)),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Image.asset('assets/images/${def.assetName}'),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                def.name,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Text(
                                    'BRUKARE: ',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF7DD3FC),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0x26FBBF24),
                                      border: Border.all(
                                        color: const Color(0xCCFBBF24),
                                        width: 1.8,
                                      ),
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    child: Text(
                                      portal.patientName,
                                      style: const TextStyle(
                                        fontFamily: 'monospace',
                                        fontWeight: FontWeight.w900,
                                        fontSize: 14,
                                        color: Color(0xFFFCD34D),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (portal.errorFlash)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0x40DC2626),
                        border: Border.all(
                          color: const Color(0xFFEF4444),
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'FEL NAMN! -5 SEKUNDER!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                          color: Color(0xFFFECACA),
                        ),
                      ),
                    )
                  else
                    const Text(
                      'Välj rätt brukarnamn för att avregistrera (fel val = -5s)',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFBAE6FD),
                      ),
                    ),
                  const SizedBox(height: 12),

                  // 4 Look-Alike Name Buttons (2x2 Grid)
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 3.1,
                    physics: const NeverScrollableScrollPhysics(),
                    children: List.generate(portal.options.length, (idx) {
                      final name = portal.options[idx];
                      final isWrong =
                          portal.errorFlash && portal.wrongChoice == name;
                      final isFocused = focusedIndex == idx;
                      return ElevatedButton(
                        onPressed: () => onSelectName(name),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isWrong
                              ? const Color(0x997F1D1D)
                              : isFocused
                                  ? const Color(0xFF1D4E89)
                                  : const Color(0xFF13335C),
                          foregroundColor: isWrong
                              ? const Color(0xFFFECACA)
                              : Colors.white,
                          side: BorderSide(
                            color: isWrong
                                ? const Color(0xFFEF4444)
                                : isFocused
                                    ? const Color(0xFFFDE047)
                                    : const Color(0xFF3B72B0),
                            width: isFocused ? 3 : 2,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xCC08172B),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                '${idx + 1}',
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 10,
                                  color: Color(0xFF7DD3FC),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// SHELF STORAGE OVERLAY (Mellanlager — Non-Pausing)
// ============================================================================

class ShelfStorageOverlay extends StatelessWidget {
  const ShelfStorageOverlay({
    super.key,
    required this.items,
    required this.onTakeItem,
    required this.onClose,
    this.focusedIndex,
  });

  final List<ShelfItemSummary> items;
  final void Function(int itemId) onTakeItem;
  final VoidCallback onClose;
  final int? focusedIndex;

  (String, Color) _badgeFor(DeviceStage stage) {
    if (stage == DeviceStage.raw) {
      return ('Smutsig', const Color(0xFFFDBA74));
    }
    if (stage == DeviceStage.cleaned) {
      return ('Rekondad', const Color(0xFF7DD3FC));
    }
    return ('Nollställd', const Color(0xFF6EE7B7));
  }

  @override
  Widget build(BuildContext context) {
    return _ScaledOverlayFrame(
      backdropColor: const Color(0x73040D1A),
      designWidth: 480,
      onBackdropTap: onClose,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFA07192E),
          border: Border.all(color: const Color(0xFFFBBF24), width: 2.5),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: const BoxDecoration(
                color: Color(0xFF0E2D52),
                border: Border(
                  bottom: BorderSide(color: Color(0xFF1E4675), width: 2),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.inventory_2_rounded,
                          color: Color(0xFFFCD34D), size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'MELLANLAGER (${items.length} st)',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                          color: Color(0xFFFDE68A),
                        ),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: onClose,
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFFCBD5E1),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: const BorderSide(color: Color(0xFF2C5E96)),
                    ),
                    child: const Text(
                      '[ESC] STÄNG',
                      style: TextStyle(fontFamily: 'monospace', fontSize: 10),
                    ),
                  ),
                ],
              ),
            ),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'HYLLAN ÄR TOM',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        color: Color(0xFFE2E8F0),
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Bär ett hjälpmedel fram till hyllan och tryck [E] eller tryck på hyllan för att lägga in det i mellanlagret.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: ListView.separated(
                  padding: const EdgeInsets.all(12),
                  shrinkWrap: true,
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final item = items[idx];
                    final def = deviceMap[item.type]!;
                    final (badgeLabel, badgeColor) = _badgeFor(item.stage);
                    final isFocused = focusedIndex == idx;
                    return InkWell(
                      onTap: () => onTakeItem(item.id),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isFocused
                              ? const Color(0xFF1B4478)
                              : const Color(0xFF102B4D),
                          border: Border.all(
                            color: isFocused
                                ? const Color(0xFFFDE047)
                                : const Color(0xFF2D5D96),
                            width: isFocused ? 3 : 2,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          children: [
                            Image.asset(
                              'assets/images/${def.assetName}',
                              width: 38,
                              height: 38,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    def.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          border: Border.all(color: badgeColor),
                                          borderRadius:
                                              BorderRadius.circular(3),
                                        ),
                                        child: Text(
                                          badgeLabel,
                                          style: TextStyle(
                                            fontFamily: 'monospace',
                                            fontWeight: FontWeight.w800,
                                            fontSize: 9,
                                            color: badgeColor,
                                          ),
                                        ),
                                      ),
                                      if (item.patientName != null) ...[
                                        const SizedBox(width: 8),
                                        Text(
                                          'Brukare: ${item.patientName}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Color(0xFF7DD3FC),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF08192E),
                                border: Border.all(
                                  color: const Color(0xFFFBBF24),
                                ),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: const Text(
                                'PLOCKA',
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10,
                                  color: Color(0xFFFCD34D),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Tryck på en pryl för att plocka upp',
                    style: TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8)),
                  ),
                  Text(
                    'Tid & band tickar vidare',
                    style: TextStyle(fontSize: 10.5, color: Color(0xFFFCD34D)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// SUPPORT PHONE OVERLAY
// ============================================================================

class SupportPhoneOverlay extends StatelessWidget {
  const SupportPhoneOverlay({
    super.key,
    required this.call,
    required this.onSelectAnswer,
    this.focusedIndex,
  });

  final SupportCallState call;
  final void Function(String optionId) onSelectAnswer;
  final int? focusedIndex;

  @override
  Widget build(BuildContext context) {
    return _ScaledOverlayFrame(
      backdropColor: const Color(0x8C040D1A),
      designWidth: 540,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFA07192E),
          border: Border.all(color: const Color(0xFF34D399), width: 2.5),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: const BoxDecoration(
                color: Color(0xFF0E2D52),
                border: Border(
                  bottom: BorderSide(color: Color(0xFF1E4675), width: 2),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.phone_in_talk_rounded,
                          color: Color(0xFF6EE7B7), size: 18),
                      SizedBox(width: 8),
                      Text(
                        'SUPPORTTELEFON · HMC',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                          color: Color(0xFFA7F3D0),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'ÄRENDE ${call.callNumber}/${call.totalCalls}',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w800,
                      fontSize: 10,
                      color: Color(0xFFFCD34D),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0C2340),
                      border:
                          Border.all(color: const Color(0xFF2A5C94), width: 2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                call.title.toUpperCase(),
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10.5,
                                  color: Color(0xFFFCD34D),
                                ),
                              ),
                            ),
                            Text(
                              call.caller,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF7DD3FC),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '“${call.question}”',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Välj rätt svar:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF6EE7B7),
                        ),
                      ),
                      Text(
                        'Fel svar = -20s & +1 felrapport',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFFCA5A5),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < call.options.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ElevatedButton(
                        onPressed: () => onSelectAnswer(call.options[i].id),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: focusedIndex == i
                              ? const Color(0xFF1D4E89)
                              : const Color(0xFF123057),
                          foregroundColor: const Color(0xFFF1F5F9),
                          padding: const EdgeInsets.all(12),
                          alignment: Alignment.centerLeft,
                          side: BorderSide(
                            color: focusedIndex == i
                                ? const Color(0xFFFDE047)
                                : const Color(0xFF3468A3),
                            width: focusedIndex == i ? 3 : 2,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF08172B),
                                border: Border.all(
                                  color: const Color(0xFF3E77B8),
                                ),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w900,
                                  fontSize: 11,
                                  color: Color(0xFF7DD3FC),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                call.options[i].text,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// SHARED SMALL HELPERS
// ============================================================================

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF0B1C35),
          border: Border.all(color: const Color(0xFF2B4D7A)),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8)),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w900,
                fontSize: 18,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShiftModeButton extends StatelessWidget {
  const _ShiftModeButton({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: 205,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF1A3F73) : const Color(0xCC0B1C35),
          border: Border.all(
            color: selected ? const Color(0xFFFBBF24) : const Color(0xFF2B4D7A),
            width: selected ? 2.2 : 1.5,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          children: [
            Text(
              title,
              style: TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w900,
                fontSize: 11.5,
                color: selected
                    ? const Color(0xFFFDE047)
                    : const Color(0xFFCBD5E1),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 10.5,
                color: selected
                    ? const Color(0xFFBAE6FD)
                    : const Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniToggleChip extends StatelessWidget {
  const _MiniToggleChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.activeColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF163661) : const Color(0xFF0C1A2E),
          border: Border.all(
            color: active ? const Color(0xFF3C69A3) : const Color(0xFF334155),
            width: 1.8,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: active ? activeColor : const Color(0xFF64748B),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w800,
                fontSize: 9.5,
                color: active ? activeColor : const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
