import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local settings and progress. Everything stays on the device.
class Storage extends ChangeNotifier {
  Storage._(this._prefs);

  final SharedPreferences _prefs;

  static Future<Storage> load() async {
    final prefs = await SharedPreferences.getInstance();
    return Storage._(prefs);
  }

  int get highScore => _prefs.getInt('high') ?? 0;
  int get gamesPlayed => _prefs.getInt('games') ?? 0;
  int get totalLines => _prefs.getInt('lines') ?? 0;

  bool get sound => _prefs.getBool('sound') ?? true;
  bool get haptics => _prefs.getBool('haptics') ?? true;
  String get themeId => _prefs.getString('theme') ?? 'alpona';
  bool get removeAds => _prefs.getBool('removeAds') ?? false;

  /// Required for personalised-ads consent flows in some regions.
  bool get seenTutorial => _prefs.getBool('tutorial') ?? false;

  Future<void> setSound(bool v) async {
    await _prefs.setBool('sound', v);
    notifyListeners();
  }

  Future<void> setHaptics(bool v) async {
    await _prefs.setBool('haptics', v);
    notifyListeners();
  }

  Future<void> setTheme(String id) async {
    await _prefs.setString('theme', id);
    notifyListeners();
  }

  Future<void> setRemoveAds(bool v) async {
    await _prefs.setBool('removeAds', v);
    notifyListeners();
  }

  Future<void> setSeenTutorial() async {
    await _prefs.setBool('tutorial', true);
  }

  /// Returns true if [score] is a new high score.
  Future<bool> recordGame(int score, int lines) async {
    await _prefs.setInt('games', gamesPlayed + 1);
    await _prefs.setInt('lines', totalLines + lines);
    if (score > highScore) {
      await _prefs.setInt('high', score);
      notifyListeners();
      return true;
    }
    notifyListeners();
    return false;
  }

  // ---- Daily challenge -------------------------------------------------

  static String dayKey(DateTime d) =>
      '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

  int dailyBest(DateTime d) => _prefs.getInt('daily_${dayKey(d)}') ?? 0;

  bool dailyDone(DateTime d) => _prefs.containsKey('daily_${dayKey(d)}');

  Future<void> setDailyScore(DateTime d, int score) async {
    final key = 'daily_${dayKey(d)}';
    final old = _prefs.getInt(key) ?? 0;
    if (score > old) await _prefs.setInt(key, score);
    await _updateStreak(d);
    notifyListeners();
  }

  int get dailyStreak => _prefs.getInt('dstreak') ?? 0;

  Future<void> _updateStreak(DateTime d) async {
    final today = dayKey(d);
    final last = _prefs.getString('dlast');
    if (last == today) return;
    final yesterday = dayKey(d.subtract(const Duration(days: 1)));
    final streak = (last == yesterday) ? dailyStreak + 1 : 1;
    await _prefs.setInt('dstreak', streak);
    await _prefs.setString('dlast', today);
  }

  // ---- Saved game ------------------------------------------------------

  Map<String, dynamic>? get savedGame {
    final raw = _prefs.getString('saved');
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveGame(Map<String, dynamic> json) async {
    await _prefs.setString('saved', jsonEncode(json));
  }

  Future<void> clearSavedGame() async {
    await _prefs.remove('saved');
  }
}
