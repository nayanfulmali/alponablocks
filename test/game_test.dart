import 'dart:math';

import 'package:alpona_blocks/game/board.dart';
import 'package:alpona_blocks/game/game_controller.dart';
import 'package:alpona_blocks/game/generator.dart';
import 'package:alpona_blocks/game/pieces.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Pieces', () {
    test('ids are unique and shapes are non-empty', () {
      final ids = <String>{};
      for (final p in Pieces.all) {
        expect(ids.add(p.id), isTrue, reason: 'duplicate id ${p.id}');
        expect(p.cells, isNotEmpty);
        expect(p.colorIndex, inInclusiveRange(0, 6));
        expect(p.rows, lessThanOrEqualTo(Board.size));
        expect(p.cols, lessThanOrEqualTo(Board.size));
      }
    });
  });

  group('Board', () {
    test('rejects overlap and out-of-bounds placement', () {
      final board = Board();
      final h3 = Pieces.byId['h3']!;
      expect(board.canPlace(h3, 0, 0), isTrue);
      expect(board.canPlace(h3, 0, 6), isFalse);
      expect(board.canPlace(h3, -1, 0), isFalse);
      board.place(h3, 0, 0);
      expect(board.canPlace(h3, 0, 1), isFalse);
    });

    test('clears a full row', () {
      final board = Board();
      board.place(Pieces.byId['h5']!, 0, 0);
      final result = board.place(Pieces.byId['h3']!, 0, 5);
      expect(result.rows, [0]);
      expect(result.cols, isEmpty);
      expect(board.filled, 0);
    });

    test('clears a full column', () {
      final board = Board();
      board.place(Pieces.byId['v5']!, 0, 3);
      final result = board.place(Pieces.byId['v3']!, 5, 3);
      expect(result.cols, [3]);
      expect(board.filled, 0);
    });

    test('a row and a column clear together', () {
      final board = Board();
      // Fill row 0 except column 0, and column 0 except row 0.
      board.place(Pieces.byId['h5']!, 0, 1);
      board.place(Pieces.byId['h2']!, 0, 6);
      board.place(Pieces.byId['v5']!, 1, 0);
      board.place(Pieces.byId['v2']!, 6, 0);
      final result = board.place(Pieces.byId['dot']!, 0, 0);
      expect(result.rows, [0]);
      expect(result.cols, [0]);
      expect(board.filled, 0);
    });

    test('previewClears does not change the board', () {
      final board = Board();
      board.place(Pieces.byId['h5']!, 0, 0);
      final before = board.filled;
      final preview = board.previewClears(Pieces.byId['h3']!, 0, 5);
      expect(preview.rows, [0]);
      expect(board.filled, before);
    });
  });

  group('TrayGenerator', () {
    test('always deals a fully playable hand from an empty board', () {
      final rng = Random(1);
      final board = Board();
      for (var i = 0; i < 200; i++) {
        final tray = TrayGenerator.generate(board, i * 20, rng);
        expect(tray.length, 3);
        expect(TrayGenerator.isSolvable(board, tray), isTrue);
      }
    });

    test('hands stay playable on randomly filled boards', () {
      final rng = Random(7);
      var checked = 0;
      for (var trial = 0; trial < 150; trial++) {
        final board = Board();
        // Drop random pieces to build up a messy board.
        for (var k = 0; k < 14; k++) {
          final piece = Pieces.all[rng.nextInt(Pieces.all.length)];
          final r = rng.nextInt(Board.size);
          final c = rng.nextInt(Board.size);
          if (board.canPlace(piece, r, c)) board.place(piece, r, c);
        }
        if (board.filled > 50) continue;
        final tray = TrayGenerator.generate(board, 500, rng);
        expect(tray.any((p) => board.canPlaceAnywhere(p)), isTrue);
        checked++;
      }
      expect(checked, greaterThan(50));
    });
  });

  group('GameController', () {
    test('placing a piece scores and refills the tray after three', () {
      final game = GameController(mode: GameMode.daily, dailySeed: 20261211);
      expect(game.tray.every((p) => p != null), isTrue);
      var placed = 0;
      for (var i = 0; i < 3; i++) {
        final piece = game.tray[i]!;
        var done = false;
        for (var r = 0; r <= Board.size - piece.rows && !done; r++) {
          for (var c = 0; c <= Board.size - piece.cols && !done; c++) {
            if (game.tryPlace(i, r, c)) {
              placed++;
              done = true;
            }
          }
        }
      }
      expect(placed, 3);
      expect(game.score, greaterThan(0));
      expect(game.tray.every((p) => p != null) || game.gameOver, isTrue);
    });

    test('daily challenge deals the same first hand for the same seed', () {
      final a = GameController(mode: GameMode.daily, dailySeed: 20261211);
      final b = GameController(mode: GameMode.daily, dailySeed: 20261211);
      expect(a.tray.map((p) => p!.id).toList(),
          b.tray.map((p) => p!.id).toList());
    });

    test('undo restores the previous position', () {
      final game = GameController();
      final piece = game.tray[0]!;
      final scoreBefore = game.score;
      expect(game.tryPlace(0, 0, 0), isTrue);
      expect(game.board.filled, piece.size);
      game.undo();
      expect(game.board.filled, 0);
      expect(game.score, scoreBefore);
      expect(game.tray[0]?.id, piece.id);
    });

    test('save and restore keeps the game', () {
      final game = GameController();
      game.tryPlace(0, 0, 0);
      final restored = GameController.fromJson(game.toJson());
      expect(restored, isNotNull);
      expect(restored!.score, game.score);
      expect(restored.board.cells, game.board.cells);
    });

    test('revive clears rows and allows play to continue', () {
      final game = GameController();
      // Fill the board almost completely, leaving no valid move.
      for (var i = 0; i < Board.size * Board.size; i++) {
        game.board.cells[i] = 0;
      }
      game.board.cells[0] = -1; // one hole, only the dot would fit
      for (var i = 0; i < 3; i++) {
        game.tray[i] = Pieces.byId['sq3'];
      }
      game.revive();
      expect(game.revived, isTrue);
      expect(game.gameOver, isFalse);
      expect(game.board.filled, lessThan(Board.size * Board.size));
    });
  });
}
