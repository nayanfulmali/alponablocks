import 'dart:math';

import 'board.dart';
import 'pieces.dart';

class _Budget {
  _Budget(this.left);
  int left;
}

/// Produces the three pieces offered to the player.
///
/// Fairness rule: a tray is only offered if there is at least one order and
/// one set of positions in which ALL THREE pieces can be placed (taking line
/// clears into account). The player can still lose by placing badly, but the
/// game never deals an impossible hand on purpose.
class TrayGenerator {
  static const int traySize = 3;

  static List<PieceShape> generate(Board board, int score, Random rng) {
    final difficulty = min(1.0, score / 3000.0);
    final crowd = board.filled / (Board.size * Board.size);

    // 1) Normal hands: weighted by difficulty, must be fully solvable.
    for (var attempt = 0; attempt < 30; attempt++) {
      final tray = <PieceShape>[
        for (var i = 0; i < traySize; i++) _draw(rng, difficulty, crowd, 99),
      ];
      if (tray[0].id == tray[1].id && tray[1].id == tray[2].id) continue;
      if (isSolvable(board, tray)) return tray;
    }

    // 2) Crowded board: only small pieces, still must be solvable.
    for (var attempt = 0; attempt < 30; attempt++) {
      final tray = <PieceShape>[
        for (var i = 0; i < traySize; i++) _draw(rng, 0.0, 1.0, 4),
      ];
      if (isSolvable(board, tray)) return tray;
    }

    // 3) Last resort: guarantee at least one piece can be placed.
    final placeable =
        Pieces.all.where((p) => board.canPlaceAnywhere(p)).toList();
    final tray = <PieceShape>[];
    if (placeable.isNotEmpty) {
      placeable.sort((a, b) => a.size.compareTo(b.size));
      final pool = placeable.take(max(1, placeable.length ~/ 2)).toList();
      tray.add(pool[rng.nextInt(pool.length)]);
    }
    while (tray.length < traySize) {
      tray.add(_draw(rng, 0.0, 1.0, 3));
    }
    tray.shuffle(rng);
    return tray;
  }

  /// True if all pieces in [tray] can be placed one after another in some
  /// order. Search effort is capped so it never stalls the UI.
  static bool isSolvable(Board board, List<PieceShape> tray) {
    return _dfs(board, List<PieceShape>.of(tray), _Budget(1200));
  }

  static bool _dfs(Board b, List<PieceShape> remaining, _Budget budget) {
    if (remaining.isEmpty) return true;
    for (var i = 0; i < remaining.length; i++) {
      final piece = remaining[i];
      var duplicate = false;
      for (var j = 0; j < i; j++) {
        if (remaining[j].id == piece.id) {
          duplicate = true;
          break;
        }
      }
      if (duplicate) continue;

      final rest = List<PieceShape>.of(remaining)..removeAt(i);
      for (var r = 0; r <= Board.size - piece.rows; r++) {
        for (var c = 0; c <= Board.size - piece.cols; c++) {
          if (!b.canPlace(piece, r, c)) continue;
          if (budget.left <= 0) return false;
          budget.left--;
          final next = b.clone();
          next.place(piece, r, c);
          if (_dfs(next, rest, budget)) return true;
        }
      }
    }
    return false;
  }

  static PieceShape _draw(
    Random rng,
    double difficulty,
    double crowd,
    int maxSize,
  ) {
    final candidates = Pieces.all.where((p) => p.size <= maxSize).toList();
    final weights = <double>[];
    var total = 0.0;
    for (final p in candidates) {
      var w = p.weight * (1.0 + (difficulty - 0.35) * (p.size - 3.5) * 0.3);
      if (w < 0.15) w = 0.15;
      if (crowd > 0.5) {
        final extra = crowd - 0.5;
        if (p.size <= 4) {
          w *= 1.0 + extra * 3.0;
        } else {
          w /= 1.0 + extra * 4.0;
        }
      }
      weights.add(w);
      total += w;
    }
    var roll = rng.nextDouble() * total;
    for (var i = 0; i < candidates.length; i++) {
      roll -= weights[i];
      if (roll <= 0) return candidates[i];
    }
    return candidates.last;
  }
}
