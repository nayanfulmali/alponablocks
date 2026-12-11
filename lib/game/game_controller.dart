import 'dart:math';

import 'package:flutter/foundation.dart';

import 'board.dart';
import 'generator.dart';
import 'pieces.dart';

enum GameMode { classic, daily }

/// Describes the result of the most recent move so the UI can animate it.
class MoveEvent {
  const MoveEvent({
    required this.id,
    required this.cleared,
    required this.lines,
    required this.gain,
    required this.streak,
    required this.perfect,
  });

  final int id;
  final List<ClearedCell> cleared;
  final int lines;
  final int gain;
  final int streak;
  final bool perfect;
}

class _Snapshot {
  _Snapshot(
    this.cells,
    this.tray,
    this.score,
    this.streak,
    this.miss,
    this.trayCount,
  );

  final List<int> cells;
  final List<String?> tray;
  final int score;
  final int streak;
  final int miss;
  final int trayCount;
}

/// All game rules and state. The UI only listens and calls [tryPlace],
/// [undo] and [revive].
class GameController extends ChangeNotifier {
  GameController({this.mode = GameMode.classic, this.dailySeed = 0}) {
    _refillTray();
  }

  GameController._blank({required this.mode, required this.dailySeed});

  /// Rebuilds a game saved with [toJson]. Returns null if the data is bad.
  static GameController? fromJson(Map<String, dynamic> json) {
    try {
      final mode = GameMode.values.firstWhere(
        (m) => m.name == json['mode'],
        orElse: () => GameMode.classic,
      );
      final game = GameController._blank(
        mode: mode,
        dailySeed: (json['seed'] as num?)?.toInt() ?? 0,
      );
      final cells =
          (json['cells'] as List<dynamic>).map((e) => (e as num).toInt()).toList();
      if (cells.length != Board.size * Board.size) return null;
      game.board = Board.fromList(cells);
      final tray = json['tray'] as List<dynamic>;
      for (var i = 0; i < game.tray.length && i < tray.length; i++) {
        final id = tray[i] as String?;
        game.tray[i] = id == null ? null : Pieces.byId[id];
      }
      game.score = (json['score'] as num).toInt();
      game.streak = (json['streak'] as num?)?.toInt() ?? 0;
      game._miss = (json['miss'] as num?)?.toInt() ?? 0;
      game._trayCount = (json['trayCount'] as num?)?.toInt() ?? 0;
      game.revived = json['revived'] as bool? ?? false;
      game.undosUsed = (json['undos'] as num?)?.toInt() ?? 0;
      if (game.tray.every((p) => p == null)) game._refillTray();
      game._checkGameOver();
      if (game.gameOver) return null;
      return game;
    } catch (_) {
      return null;
    }
  }

  final GameMode mode;
  final int dailySeed;

  Board board = Board();
  final List<PieceShape?> tray = List<PieceShape?>.filled(3, null);
  int score = 0;
  int streak = 0;
  bool gameOver = false;
  bool revived = false;
  int undosUsed = 0;
  MoveEvent? lastEvent;

  int _miss = 0;
  int _trayCount = 0;
  int _eventId = 0;
  _Snapshot? _undo;
  final Random _rng = Random();

  bool get canUndo => _undo != null && !gameOver;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'mode': mode.name,
        'seed': dailySeed,
        'cells': board.cells,
        'tray': tray.map((p) => p?.id).toList(),
        'score': score,
        'streak': streak,
        'miss': _miss,
        'trayCount': _trayCount,
        'revived': revived,
        'undos': undosUsed,
      };

  void _refillTray() {
    final rng = mode == GameMode.daily
        ? Random(dailySeed * 31 + _trayCount)
        : _rng;
    final next = TrayGenerator.generate(board, score, rng);
    for (var i = 0; i < tray.length; i++) {
      tray[i] = next[i];
    }
    _trayCount++;
  }

  void _checkGameOver() {
    gameOver = !tray.any((p) => p != null && board.canPlaceAnywhere(p));
  }

  _Snapshot _snapshot() => _Snapshot(
        List<int>.of(board.cells),
        tray.map((p) => p?.id).toList(),
        score,
        streak,
        _miss,
        _trayCount,
      );

  /// Places tray piece [index] with its top-left cell at ([row], [col]).
  /// Returns false if the move is not allowed.
  bool tryPlace(int index, int row, int col) {
    if (gameOver) return false;
    final piece = tray[index];
    if (piece == null) return false;
    if (!board.canPlace(piece, row, col)) return false;

    _undo = _snapshot();
    final result = board.place(piece, row, col);
    tray[index] = null;

    var gain = piece.size;
    if (result.lines > 0) {
      _miss = 0;
      streak++;
      final base = 10 * result.lines * (result.lines + 1) ~/ 2;
      final multiplier = min(1.0 + 0.5 * (streak - 1), 4.0);
      gain += (base * multiplier).round();
    } else {
      _miss++;
      if (_miss > 2) streak = 0;
    }
    final perfect = result.lines > 0 && board.filled == 0;
    if (perfect) gain += 150;
    score += gain;

    if (tray.every((p) => p == null)) _refillTray();
    _checkGameOver();

    _eventId++;
    lastEvent = MoveEvent(
      id: _eventId,
      cleared: result.cells,
      lines: result.lines,
      gain: gain,
      streak: streak,
      perfect: perfect,
    );
    notifyListeners();
    return true;
  }

  /// Takes back the last move.
  void undo() {
    final s = _undo;
    if (s == null || gameOver) return;
    board = Board.fromList(s.cells);
    for (var i = 0; i < tray.length; i++) {
      final id = s.tray[i];
      tray[i] = id == null ? null : Pieces.byId[id];
    }
    score = s.score;
    streak = s.streak;
    _miss = s.miss;
    _trayCount = s.trayCount;
    _undo = null;
    undosUsed++;
    lastEvent = null;
    _checkGameOver();
    notifyListeners();
  }

  /// One-time second chance: clears the three fullest rows and deals a fresh
  /// (fair) tray.
  void revive() {
    if (revived) return;
    final counts = List<int>.generate(Board.size, (r) {
      var n = 0;
      for (var c = 0; c < Board.size; c++) {
        if (board.at(r, c) >= 0) n++;
      }
      return n;
    });
    final order = List<int>.generate(Board.size, (i) => i)
      ..sort((a, b) => counts[b].compareTo(counts[a]));
    for (final r in order.take(3)) {
      for (var c = 0; c < Board.size; c++) {
        board.cells[r * Board.size + c] = -1;
      }
    }
    revived = true;
    gameOver = false;
    _undo = null;
    lastEvent = null;
    for (var i = 0; i < tray.length; i++) {
      tray[i] = null;
    }
    _refillTray();
    _checkGameOver();
    notifyListeners();
  }
}
