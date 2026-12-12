import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'game/hmc_game.dart';
import 'models/game_models.dart';
import 'widgets/game_hud.dart';
import 'widgets/mobile_controls.dart';
import 'widgets/overlays.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Landscape + immersive mode on mobile (Android/iOS), free window on Windows
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  runApp(const HmcApp());
}

class HmcApp extends StatelessWidget {
  const HmcApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HMC - Hjälpmedelscentralen',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0A1B33),
      ),
      home: const HmcGameScreen(),
    );
  }
}

class HmcGameScreen extends StatefulWidget {
  const HmcGameScreen({super.key});

  @override
  State<HmcGameScreen> createState() => _HmcGameScreenState();
}

class _HmcGameScreenState extends State<HmcGameScreen> {
  late final HmcGame _game;
  late final bool _isMobile;
  late bool _showFullGamepad;
  bool _hideTouchForGamepad = false;

  @override
  void initState() {
    super.initState();
    _game = HmcGame();
    _isMobile = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    // Mobile starts in clean Smart Touch + 2 tactile helper buttons; gamepad icon toggles full joystick + ARBETA
    _showFullGamepad = false;
    _game.gamepadActiveNotifier.addListener(_onGamepadActiveChanged);
  }

  void _onGamepadActiveChanged() {
    if (!mounted) return;
    if (_game.gamepadActiveNotifier.value) {
      setState(() {
        _hideTouchForGamepad = true;
        _showFullGamepad = false;
      });
    }
  }

  @override
  void dispose() {
    _game.gamepadActiveNotifier.removeListener(_onGamepadActiveChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A1B33),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Flame 960x540 Fixed-Resolution Workshop Canvas
          GameWidget<HmcGame>(game: _game),

          // Reactive Flutter HUD & Overlays driven by HmcGame.hudNotifier
          ValueListenableBuilder<HudSnapshot>(
            valueListenable: _game.hudNotifier,
            builder: (context, hud, _) {
              final isPlaying = hud.phase == GamePhase.playing;
              final hasModal = hud.portalPrompt != null ||
                  hud.supportCall != null ||
                  hud.shelfOpen ||
                  hud.activeBreak != null;

              return Stack(
                fit: StackFit.expand,
                children: [
                  // Mobile tactile helper buttons (auto-hidden when physical gamepad is active; restored via gamepad icon)
                  if (isPlaying &&
                      !hasModal &&
                      !_hideTouchForGamepad &&
                      (_isMobile || _showFullGamepad))
                    MobileControlsOverlay(
                      game: _game,
                      showFullGamepad: _showFullGamepad,
                      beltPaused: hud.beltPaused,
                      beltEmergencyStopped: hud.beltEmergencyStopped,
                      isCarrying: hud.carriedDevice != null,
                    ),

                  // Active Game HUD
                  if (hud.phase == GamePhase.playing ||
                      hud.phase == GamePhase.paused)
                    ValueListenableBuilder<bool>(
                      valueListenable: _game.sfxEnabledNotifier,
                      builder: (context, sfxOn, _) {
                        return ValueListenableBuilder<bool>(
                          valueListenable: _game.musicEnabledNotifier,
                          builder: (context, musicOn, _) {
                            return GameHud(
                              hud: hud,
                              sfxEnabled: sfxOn,
                              musicEnabled: musicOn,
                              touchControlsVisible: _showFullGamepad,
                              isMobile: _isMobile,
                              onToggleSfx: _game.toggleSfx,
                              onToggleMusic: _game.toggleMusic,
                              onToggleTouchControls: () => setState(() {
                                if (_hideTouchForGamepad) {
                                  _hideTouchForGamepad = false;
                                  _showFullGamepad = false;
                                } else {
                                  _showFullGamepad = !_showFullGamepad;
                                }
                              }),
                              onPause: () => _game.setPaused(true),
                              onSkipBreak: _game.skipActiveBreak,
                              onAnswerPhone: _game.answerSupportPhone,
                              onDrinkCoffee: _game.requestCoffeeAction,
                            );
                          },
                        );
                      },
                    ),

                  // Support Telephone Overlay
                  if (isPlaying && hud.supportCall != null)
                    ValueListenableBuilder<int>(
                      valueListenable: _game.menuFocusNotifier,
                      builder: (context, focusIdx, _) {
                        return SupportPhoneOverlay(
                          call: hud.supportCall!,
                          focusedIndex: _game.gamepadActiveNotifier.value
                              ? focusIdx
                              : null,
                          onSelectAnswer: _game.selectSupportAnswer,
                        );
                      },
                    ),

                  // Leverantörsportal Overlay
                  if (isPlaying &&
                      hud.portalPrompt != null &&
                      hud.supportCall == null)
                    ValueListenableBuilder<int>(
                      valueListenable: _game.menuFocusNotifier,
                      builder: (context, focusIdx, _) {
                        return PortalTerminalOverlay(
                          portal: hud.portalPrompt!,
                          focusedIndex: _game.gamepadActiveNotifier.value
                              ? focusIdx
                              : null,
                          onSelectName: _game.selectPortalOption,
                          onClose: _game.closePortal,
                        );
                      },
                    ),

                  // Mellanlager Shelf Overlay (Non-Pausing)
                  if (isPlaying &&
                      hud.shelfOpen &&
                      hud.portalPrompt == null &&
                      hud.supportCall == null)
                    ValueListenableBuilder<int>(
                      valueListenable: _game.menuFocusNotifier,
                      builder: (context, focusIdx, _) {
                        return ShelfStorageOverlay(
                          items: hud.shelfItems,
                          focusedIndex: _game.gamepadActiveNotifier.value
                              ? focusIdx
                              : null,
                          onTakeItem: _game.takeItemFromShelf,
                          onClose: _game.closeShelfStorage,
                        );
                      },
                    ),

                  // Title Overlay
                  if (hud.phase == GamePhase.titleMenu)
                    ValueListenableBuilder<List<HighScoreEntry>>(
                      valueListenable: _game.highScoresNotifier,
                      builder: (context, scores, _) {
                        return ValueListenableBuilder<bool>(
                          valueListenable: _game.sfxEnabledNotifier,
                          builder: (context, sfxOn, _) {
                            return ValueListenableBuilder<bool>(
                              valueListenable: _game.musicEnabledNotifier,
                              builder: (context, musicOn, _) {
                                return TitleOverlay(
                                  highScores: scores,
                                  shiftMode: hud.shiftMode,
                                  sfxEnabled: sfxOn,
                                  musicEnabled: musicOn,
                                  onSelectShiftMode: _game.setShiftMode,
                                  onStart: _game.startNewGame,
                                  onToggleSfx: _game.toggleSfx,
                                  onToggleMusic: _game.toggleMusic,
                                );
                              },
                            );
                          },
                        );
                      },
                    ),

                  // Pause Overlay
                  if (hud.phase == GamePhase.paused)
                    ValueListenableBuilder<bool>(
                      valueListenable: _game.sfxEnabledNotifier,
                      builder: (context, sfxOn, _) {
                        return ValueListenableBuilder<bool>(
                          valueListenable: _game.musicEnabledNotifier,
                          builder: (context, musicOn, _) {
                            return ValueListenableBuilder<int>(
                              valueListenable: _game.menuFocusNotifier,
                              builder: (context, focusIdx, _) {
                                return PauseOverlay(
                                  sfxEnabled: sfxOn,
                                  musicEnabled: musicOn,
                                  focusedIndex:
                                      _game.gamepadActiveNotifier.value
                                          ? focusIdx
                                          : null,
                                  onResume: () => _game.setPaused(false),
                                  onRestart: _game.startNewGame,
                                  onReturnTitle: _game.returnToTitle,
                                  onToggleSfx: _game.toggleSfx,
                                  onToggleMusic: _game.toggleMusic,
                                );
                              },
                            );
                          },
                        );
                      },
                    ),

                  // Game Over Overlay
                  if (hud.phase == GamePhase.gameOver)
                    ValueListenableBuilder<List<HighScoreEntry>>(
                      valueListenable: _game.highScoresNotifier,
                      builder: (context, scores, _) {
                        return ValueListenableBuilder<int>(
                          valueListenable: _game.menuFocusNotifier,
                          builder: (context, focusIdx, _) {
                            return GameOverOverlay(
                              summary: hud,
                              highScores: scores,
                              focusedIndex: _game.gamepadActiveNotifier.value
                                  ? focusIdx
                                  : null,
                              onSaveScore: _game.saveHighScore,
                              onPlayAgain: _game.startNewGame,
                              onReturnTitle: _game.returnToTitle,
                            );
                          },
                        );
                      },
                    ),
                ],
              );
            },
          ),

          // Subtle physical gamepad signal indicator (auto-fades after 4s)
          ValueListenableBuilder<String?>(
            valueListenable: _game.gamepadSignalNotifier,
            builder: (context, signal, _) {
              if (signal == null) return const SizedBox.shrink();
              return Positioned(
                left: 10,
                bottom: 8,
                child: IgnorePointer(
                  child: SafeArea(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xCC071529),
                        border: Border.all(color: const Color(0x9938BDF8)),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.sports_esports_rounded,
                            size: 13,
                            color: Color(0xFF7DD3FC),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            signal,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w700,
                              fontSize: 10,
                              color: Color(0xFFE0F2FE),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
