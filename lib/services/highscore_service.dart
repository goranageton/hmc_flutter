import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/game_models.dart';

class HighScoreService {
  static const String _storageKeyFull = 'hmc_arcade_highscores_v1';
  static const String _storageKeyQuick = 'hmc_arcade_highscores_quick_v1';
  static const int _maxEntries = 8;

  static const List<HighScoreEntry> defaultScores = [
    HighScoreEntry(
      id: 'seed-1',
      name: 'M. LIND',
      score: 2680,
      completedItems: 16,
      completedOrders: 3,
      date: '2026-10-14',
    ),
    HighScoreEntry(
      id: 'seed-2',
      name: 'K. BERG',
      score: 2140,
      completedItems: 13,
      completedOrders: 2,
      date: '2026-10-19',
    ),
    HighScoreEntry(
      id: 'seed-3',
      name: 'S. HOLM',
      score: 1650,
      completedItems: 10,
      completedOrders: 2,
      date: '2026-10-22',
    ),
    HighScoreEntry(
      id: 'seed-4',
      name: 'A. EK',
      score: 1210,
      completedItems: 8,
      completedOrders: 1,
      date: '2026-11-01',
    ),
    HighScoreEntry(
      id: 'seed-5',
      name: 'J. NYMAN',
      score: 840,
      completedItems: 6,
      completedOrders: 0,
      date: '2026-11-08',
    ),
  ];

  static const List<HighScoreEntry> defaultQuickScores = [
    HighScoreEntry(
      id: 'qseed-1',
      name: 'E. STRÖM',
      score: 1420,
      completedItems: 8,
      completedOrders: 2,
      date: '2026-11-12',
    ),
    HighScoreEntry(
      id: 'qseed-2',
      name: 'L. HOLM',
      score: 980,
      completedItems: 6,
      completedOrders: 1,
      date: '2026-11-15',
    ),
    HighScoreEntry(
      id: 'qseed-3',
      name: 'O. BERG',
      score: 640,
      completedItems: 4,
      completedOrders: 1,
      date: '2026-11-18',
    ),
  ];

  static String _keyFor(ShiftMode mode) =>
      mode == ShiftMode.quick3Min ? _storageKeyQuick : _storageKeyFull;

  static List<HighScoreEntry> _defaultsFor(ShiftMode mode) =>
      mode == ShiftMode.quick3Min ? defaultQuickScores : defaultScores;

  static Future<List<HighScoreEntry>> load({
    ShiftMode mode = ShiftMode.full10Min,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keyFor(mode));
      if (raw == null || raw.isEmpty) {
        return List<HighScoreEntry>.from(_defaultsFor(mode));
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return List<HighScoreEntry>.from(_defaultsFor(mode));
      }
      final list = decoded
          .whereType<Map>()
          .map((e) => HighScoreEntry.fromJson(Map<String, dynamic>.from(e)))
          .toList()
        ..sort((a, b) => b.score.compareTo(a.score));
      final trimmed = list.take(_maxEntries).toList();
      return trimmed.isEmpty
          ? List<HighScoreEntry>.from(_defaultsFor(mode))
          : trimmed;
    } catch (_) {
      return List<HighScoreEntry>.from(_defaultsFor(mode));
    }
  }

  static Future<List<HighScoreEntry>> save({
    required String name,
    required int score,
    required int completedItems,
    required int completedOrders,
    ShiftMode mode = ShiftMode.full10Min,
  }) async {
    final existing = await load(mode: mode);
    var cleanName = name.trim().toUpperCase();
    if (cleanName.length > 10) cleanName = cleanName.substring(0, 10);
    if (cleanName.isEmpty) cleanName = 'TEKNIKER';

    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final entry = HighScoreEntry(
      id: 'hs-${now.millisecondsSinceEpoch}',
      name: cleanName,
      score: score < 0 ? 0 : score,
      completedItems: completedItems < 0 ? 0 : completedItems,
      completedOrders: completedOrders < 0 ? 0 : completedOrders,
      date: dateStr,
    );

    final merged = [...existing, entry]
      ..sort((a, b) => b.score.compareTo(a.score));
    final trimmed = merged.take(_maxEntries).toList();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _keyFor(mode),
        jsonEncode(trimmed.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}

    return trimmed;
  }

  static bool isQualifyingScore(int score, List<HighScoreEntry> list) {
    if (score <= 0) return false;
    if (list.length < _maxEntries) return true;
    return score > list.last.score;
  }
}
