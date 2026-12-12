import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';

class SoundService {
  SoundService._();
  static final SoundService instance = SoundService._();

  static const List<String> _sfxFiles = [
    'pickup.wav',
    'drop.wav',
    'error.wav',
    'rekond_tick.wav',
    'pack_tick.wav',
    'computer_tick.wav',
    'shelf_open.wav',
    'shelf_store.wav',
    'shelf_take.wav',
    'step_complete.wav',
    'portal_prompt.wav',
    'portal_unlink.wav',
    'registered.wav',
    'order_bonus.wav',
    'belt_warning.wav',
    'estop_on.wav',
    'estop_off.wav',
    'penalty.wav',
    'button_click.wav',
    'break_start.wav',
    'break_end.wav',
    'phone_ring.wav',
    'game_over.wav',
  ];

  final Map<String, AudioPool> _pools = {};

  bool _sfxEnabled = true;
  bool _musicEnabled = true;
  bool _musicRequested = false;
  bool _initialized = false;

  bool get sfxEnabled => _sfxEnabled;
  bool get musicEnabled => _musicEnabled;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      FlameAudio.bgm.initialize();
      // Preload each SFX once into an AudioPool (Android SoundPool: zero runtime decoder allocations!)
      for (final file in _sfxFiles) {
        try {
          _pools[file] = await FlameAudio.createPool(
            file,
            minPlayers: 1,
            maxPlayers: 2,
          );
        } catch (e) {
          debugPrint('AudioPool create warning ($file): $e');
        }
      }
    } catch (e) {
      debugPrint('SoundService init warning: $e');
    }
  }

  void setSfxEnabled(bool enabled) {
    _sfxEnabled = enabled;
  }

  void setMusicEnabled(bool enabled) {
    _musicEnabled = enabled;
    if (!enabled) {
      _stopBgmSafe();
    } else if (_musicRequested) {
      _startBgmSafe();
    }
  }

  void startMusic() {
    _musicRequested = true;
    if (_musicEnabled) {
      _startBgmSafe();
    }
  }

  void stopMusic() {
    _musicRequested = false;
    _stopBgmSafe();
  }

  void _startBgmSafe() {
    if (!_initialized) return;
    try {
      if (!FlameAudio.bgm.isPlaying) {
        FlameAudio.bgm.play('bgm.wav', volume: 0.35).then((_) {}, onError: (_) {});
      }
    } catch (_) {}
  }

  void _stopBgmSafe() {
    if (!_initialized) return;
    try {
      if (FlameAudio.bgm.isPlaying) {
        FlameAudio.bgm.stop().then((_) {}, onError: (_) {});
      }
    } catch (_) {}
  }

  void _play(String file, {double volume = 0.65}) {
    if (!_sfxEnabled) return;
    final pool = _pools[file];
    if (pool == null) return;
    try {
      pool.start(volume: volume).then((_) {}, onError: (_) {});
    } catch (_) {}
  }

  void playPickup() => _play('pickup.wav', volume: 0.6);
  void playDrop() => _play('drop.wav', volume: 0.6);
  void playError() => _play('error.wav', volume: 0.65);
  void playRekondTick() => _play('rekond_tick.wav', volume: 0.5);
  void playPackTick() => _play('pack_tick.wav', volume: 0.5);
  void playComputerTick() => _play('computer_tick.wav', volume: 0.45);
  void playShelfOpen() => _play('shelf_open.wav', volume: 0.6);
  void playShelfStore() => _play('shelf_store.wav', volume: 0.6);
  void playShelfTake() => _play('shelf_take.wav', volume: 0.6);
  void playStepComplete() => _play('step_complete.wav', volume: 0.7);
  void playPortalPrompt() => _play('portal_prompt.wav', volume: 0.7);
  void playPortalUnlink() => _play('portal_unlink.wav', volume: 0.75);
  void playRegistered() => _play('registered.wav', volume: 0.75);
  void playOrderBonus() => _play('order_bonus.wav', volume: 0.8);
  void playBeltWarning() => _play('belt_warning.wav', volume: 0.7);
  void playEmergencyStop(bool engaged) =>
      _play(engaged ? 'estop_on.wav' : 'estop_off.wav', volume: 0.7);
  void playPenalty() => _play('penalty.wav', volume: 0.85);
  void playButtonClick() => _play('button_click.wav', volume: 0.55);
  void playBreakStart() => _play('break_start.wav', volume: 0.7);
  void playBreakEnd() => _play('break_end.wav', volume: 0.7);
  void playPhoneRing() => _play('phone_ring.wav', volume: 0.75);
  void playGameOver() => _play('game_over.wav', volume: 0.8);
}
