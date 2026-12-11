import 'dart:math';

import 'package:flutter/material.dart';

import '../game/board.dart';
import '../game/game_controller.dart';
import '../game/pieces.dart';
import 'theme.dart';

/// Draws one rounded block with a soft highlight.
void paintBlock(
  Canvas canvas,
  Rect rect,
  Color color, {
  double opacity = 1.0,
}) {
  final r = RRect.fromRectAndRadius(
    rect.deflate(rect.width * 0.04),
    Radius.circular(rect.width * 0.22),
  );
  // Soft contact shadow under the block gives it a raised, tactile look.
  canvas.drawRRect(
    r.shift(Offset(0, rect.height * 0.05)),
    Paint()..color = Colors.black.withOpacity(0.16 * opacity),
  );
  final paint = Paint()
    ..shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.lerp(color, Colors.white, 0.28)!.withOpacity(opacity),
        color.withOpacity(opacity),
        Color.lerp(color, Colors.black, 0.18)!.withOpacity(opacity),
      ],
      stops: const [0.0, 0.55, 1.0],
    ).createShader(rect);
  canvas.drawRRect(r, paint);

  // Thin light rim.
  canvas.drawRRect(
    r.deflate(rect.width * 0.02),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.0, rect.width * 0.035)
      ..color = Colors.white.withOpacity(0.22 * opacity),
  );

  final shine = RRect.fromRectAndRadius(
    Rect.fromLTWH(
      rect.left + rect.width * 0.18,
      rect.top + rect.height * 0.14,
      rect.width * 0.5,
      rect.height * 0.14,
    ),
    Radius.circular(rect.width * 0.08),
  );
  canvas.drawRRect(
    shine,
    Paint()..color = Colors.white.withOpacity(0.35 * opacity),
  );
}

/// Draws a four-point sparkle star.
void paintSparkle(Canvas canvas, Offset c, double r, Color color) {
  if (r <= 0.5) return;
  final path = Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r);
  canvas.drawPath(path, Paint()..color = color);
}

/// Draws a small eight-petal alpona flower.
void paintFlower(
  Canvas canvas,
  Offset center,
  double radius,
  Color color, {
  int petals = 8,
  double strokeWidth = 1.4,
  bool filled = false,
}) {
  final paint = Paint()
    ..color = color
    ..style = filled ? PaintingStyle.fill : PaintingStyle.stroke
    ..strokeWidth = strokeWidth
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < petals; i++) {
    final angle = 2 * pi * i / petals;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final petal = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(radius * 0.55, -radius * 0.38, radius, 0)
      ..quadraticBezierTo(radius * 0.55, radius * 0.38, 0, 0);
    canvas.drawPath(petal, paint);
    canvas.restore();
  }
  canvas.drawCircle(
    center,
    radius * 0.14,
    Paint()..color = color,
  );
}

/// Draws a lotus-like rosette: rings of petals and dots, the classic alpona
/// look.
void paintRosette(Canvas canvas, Offset center, double radius, Color color) {
  paintFlower(canvas, center, radius, color, petals: 12, strokeWidth: 1.6);
  paintFlower(canvas, center, radius * 0.66, color, petals: 8, strokeWidth: 1.4);
  final dots = Paint()..color = color;
  for (var i = 0; i < 24; i++) {
    final a = 2 * pi * i / 24;
    canvas.drawCircle(
      center + Offset(cos(a), sin(a)) * radius * 1.12,
      radius * 0.035,
      dots,
    );
  }
  canvas.drawCircle(
    center,
    radius * 0.3,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4,
  );
}

/// Soft alpona border with corner rosettes and a running dot-and-vine band.
class AlponaBackgroundPainter extends CustomPainter {
  AlponaBackgroundPainter(this.theme);

  final AlponaTheme theme;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [theme.background, theme.backgroundAlt],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bg);

    final motif = theme.motif.withOpacity(0.55);
    final big = size.width * 0.34;
    paintRosette(canvas, Offset(0, 0), big, motif);
    paintRosette(canvas, Offset(size.width, 0), big, motif);
    paintRosette(canvas, Offset(0, size.height), big, motif);
    paintRosette(canvas, Offset(size.width, size.height), big, motif);

    // Vine band along the bottom.
    final y = size.height - 14;
    final vine = Paint()
      ..color = motif
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()..moveTo(0, y);
    final step = size.width / 14;
    for (var i = 0; i < 14; i++) {
      final x0 = i * step;
      path.quadraticBezierTo(
        x0 + step / 2,
        y + (i.isEven ? -9 : 9),
        x0 + step,
        y,
      );
    }
    canvas.drawPath(path, vine);
    for (var i = 0; i < 14; i++) {
      canvas.drawCircle(
        Offset(i * step + step / 2, y + (i.isEven ? -4 : 4)),
        2,
        Paint()..color = motif,
      );
    }
  }

  @override
  bool shouldRepaint(AlponaBackgroundPainter old) => old.theme.id != theme.id;
}

/// What the player is currently dragging over the board.
class GhostInfo {
  const GhostInfo(this.piece, this.row, this.col, this.valid, this.clears);

  final PieceShape piece;
  final int row;
  final int col;
  final bool valid;
  final ClearResult clears;
}

class _Particle {
  _Particle(this.origin, this.velocity, this.color, this.size);

  final Offset origin;
  final Offset velocity;
  final Color color;
  final double size;
}

/// Paints the board, placed blocks, the placement ghost and clear effects.
class BoardPainter extends CustomPainter {
  BoardPainter({
    required this.board,
    required this.theme,
    required this.ghost,
    required this.event,
    required this.effectT,
  }) : super();

  final Board board;
  final AlponaTheme theme;
  final GhostInfo? ghost;
  final MoveEvent? event;

  /// 0..1 progress of the current clear animation (1 = finished).
  final double effectT;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / Board.size;

    // Board plate.
    final plate = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(cell * 0.35),
    );
    canvas.drawRRect(plate, Paint()..color = theme.boardFill);
    canvas.drawRRect(
      plate,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = theme.boardLine,
    );

    // Faint centre rosette (alpona motif) under the blocks.
    paintRosette(
      canvas,
      size.center(Offset.zero),
      size.width * 0.34,
      theme.boardLine.withOpacity(0.55),
    );

    // Grid lines, with a heavier line between the 4x4 quadrants.
    final grid = Paint()
      ..color = theme.boardLine
      ..strokeWidth = 1;
    for (var i = 1; i < Board.size; i++) {
      final heavy = i == Board.size ~/ 2;
      grid.strokeWidth = heavy ? 2.2 : 1;
      canvas.drawLine(Offset(i * cell, 0), Offset(i * cell, size.height), grid);
      canvas.drawLine(Offset(0, i * cell), Offset(size.width, i * cell), grid);
    }

    // Lines that would clear get a glow under the ghost.
    if (ghost != null && ghost!.valid && ghost!.clears.lines > 0) {
      final glow = Paint()..color = theme.accent.withOpacity(0.18);
      for (final r in ghost!.clears.rows) {
        canvas.drawRect(Rect.fromLTWH(0, r * cell, size.width, cell), glow);
      }
      for (final c in ghost!.clears.cols) {
        canvas.drawRect(Rect.fromLTWH(c * cell, 0, cell, size.height), glow);
      }
    }

    // Placed blocks.
    for (var r = 0; r < Board.size; r++) {
      for (var c = 0; c < Board.size; c++) {
        final v = board.at(r, c);
        if (v < 0) continue;
        paintBlock(
          canvas,
          Rect.fromLTWH(c * cell, r * cell, cell, cell),
          theme.pieces[v],
        );
      }
    }

    // Ghost piece.
    final g = ghost;
    if (g != null) {
      for (final part in g.piece.cells) {
        final rect = Rect.fromLTWH(
          (g.col + part.c) * cell,
          (g.row + part.r) * cell,
          cell,
          cell,
        );
        if (g.valid) {
          paintBlock(canvas, rect, theme.pieces[g.piece.colorIndex],
              opacity: 0.45);
        } else {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
                rect.deflate(cell * 0.08), Radius.circular(cell * 0.2)),
            Paint()..color = Colors.redAccent.withOpacity(0.28),
          );
        }
      }
    }

    // Clear effect: shrinking blocks, expanding petals and sparks.
    final e = event;
    if (e != null && effectT < 1.0 && e.cleared.isNotEmpty) {
      final t = Curves.easeOut.transform(effectT);
      for (final cc in e.cleared) {
        final r = cc.index ~/ Board.size;
        final c = cc.index % Board.size;
        final center = Offset((c + 0.5) * cell, (r + 0.5) * cell);
        final color = theme.pieces[cc.colorIndex];
        final s = (1.0 - t).clamp(0.0, 1.0);
        if (s > 0.02) {
          paintBlock(
            canvas,
            Rect.fromCenter(center: center, width: cell * s, height: cell * s),
            color,
            opacity: s,
          );
        }
        final rng = Random(cc.index * 7 + e.id);
        for (var i = 0; i < 5; i++) {
          final a = rng.nextDouble() * 2 * pi;
          final dist = cell * (0.4 + rng.nextDouble() * 1.1) * t;
          final p = _Particle(
            center,
            Offset(cos(a), sin(a)) * dist,
            color,
            cell * (0.1 + rng.nextDouble() * 0.1),
          );
          canvas.drawCircle(
            p.origin + p.velocity,
            p.size * (1.0 - t),
            Paint()..color = p.color.withOpacity(1.0 - t),
          );
          if (i == 0) {
            paintSparkle(
              canvas,
              p.origin + p.velocity,
              cell * 0.3 * (1.0 - t),
              Colors.white.withOpacity(0.9 * (1.0 - t)),
            );
          }
        }
      }
      // A petal bloom over each cleared line.
      final bloom = Paint()
        ..color = theme.accent.withOpacity(0.35 * (1.0 - t))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      for (final r in _rowsOf(e)) {
        canvas.drawRect(
          Rect.fromLTWH(0, r * cell, size.width, cell).inflate(t * 6),
          bloom,
        );
      }
      for (final c in _colsOf(e)) {
        canvas.drawRect(
          Rect.fromLTWH(c * cell, 0, cell, size.height).inflate(t * 6),
          bloom,
        );
      }
      if (e.lines >= 3 || e.perfect) {
        canvas.drawRRect(
          plate,
          Paint()..color = Colors.white.withOpacity(0.35 * (1.0 - t)),
        );
      }
      if (e.lines >= 2 || e.perfect) {
        paintRosette(
          canvas,
          size.center(Offset.zero),
          size.width * (0.2 + 0.45 * t),
          theme.accent.withOpacity(0.5 * (1.0 - t)),
        );
      }
    }
  }

  Iterable<int> _rowsOf(MoveEvent e) {
    final byRow = <int, int>{};
    for (final c in e.cleared) {
      final r = c.index ~/ Board.size;
      byRow[r] = (byRow[r] ?? 0) + 1;
    }
    return byRow.entries.where((x) => x.value == Board.size).map((x) => x.key);
  }

  Iterable<int> _colsOf(MoveEvent e) {
    final byCol = <int, int>{};
    for (final c in e.cleared) {
      final col = c.index % Board.size;
      byCol[col] = (byCol[col] ?? 0) + 1;
    }
    return byCol.entries.where((x) => x.value == Board.size).map((x) => x.key);
  }

  @override
  bool shouldRepaint(BoardPainter old) => true;
}

/// Paints a single tray piece scaled to fit its slot.
class PiecePainter extends CustomPainter {
  PiecePainter(this.piece, this.theme, this.cellSize, {this.dim = false});

  final PieceShape piece;
  final AlponaTheme theme;
  final double cellSize;
  final bool dim;

  @override
  void paint(Canvas canvas, Size size) {
    final w = piece.cols * cellSize;
    final h = piece.rows * cellSize;
    final dx = (size.width - w) / 2;
    final dy = (size.height - h) / 2;
    for (final c in piece.cells) {
      paintBlock(
        canvas,
        Rect.fromLTWH(dx + c.c * cellSize, dy + c.r * cellSize, cellSize,
            cellSize),
        theme.pieces[piece.colorIndex],
        opacity: dim ? 0.35 : 1.0,
      );
    }
  }

  @override
  bool shouldRepaint(PiecePainter old) =>
      old.piece.id != piece.id ||
      old.theme.id != theme.id ||
      old.cellSize != cellSize ||
      old.dim != dim;
}

/// Small rosette used as the app logo on the home screen.
class LogoPainter extends CustomPainter {
  LogoPainter(this.theme);

  final AlponaTheme theme;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 * 0.92;
    paintRosette(canvas, center, radius, theme.accent.withOpacity(0.7));

    // Four coloured blocks in the middle.
    final b = radius * 0.34;
    final colors = [
      theme.pieces[0],
      theme.pieces[1],
      theme.pieces[3],
      theme.pieces[2],
    ];
    final offsets = [
      Offset(-b, -b),
      Offset(0, -b),
      Offset(-b, 0),
      Offset(0, 0),
    ];
    for (var i = 0; i < 4; i++) {
      paintBlock(
        canvas,
        Rect.fromLTWH(center.dx + offsets[i].dx, center.dy + offsets[i].dy, b,
            b),
        colors[i],
      );
    }
  }

  @override
  bool shouldRepaint(LogoPainter old) => old.theme.id != theme.id;
}
