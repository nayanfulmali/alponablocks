import 'dart:math';

/// One occupied cell of a piece, relative to the piece's top-left corner.
class Cell {
  const Cell(this.r, this.c);
  final int r;
  final int c;
}

/// A block shape. Pieces cannot be rotated by the player, so every useful
/// rotation is its own entry in [Pieces.all].
class PieceShape {
  const PieceShape._(
    this.id,
    this.colorIndex,
    this.weight,
    this.cells,
    this.rows,
    this.cols,
  );

  /// Builds a shape from a text pattern, '#' = filled, '.' = empty.
  factory PieceShape(
    String id,
    int colorIndex,
    double weight,
    List<String> pattern,
  ) {
    final cells = <Cell>[];
    var width = 0;
    for (var r = 0; r < pattern.length; r++) {
      width = max(width, pattern[r].length);
      for (var c = 0; c < pattern[r].length; c++) {
        if (pattern[r][c] == '#') {
          cells.add(Cell(r, c));
        }
      }
    }
    return PieceShape._(id, colorIndex, weight, cells, pattern.length, width);
  }

  final String id;
  final int colorIndex;
  final double weight;
  final List<Cell> cells;
  final int rows;
  final int cols;

  int get size => cells.length;
}

/// The full catalogue of pieces.
class Pieces {
  static final List<PieceShape> all = _build();

  static final Map<String, PieceShape> byId = {
    for (final p in all) p.id: p,
  };

  static List<PieceShape> _build() {
    final list = <PieceShape>[];
    void add(String id, int color, double weight, List<String> pattern) {
      list.add(PieceShape(id, color, weight, pattern));
    }

    // Single dot
    add('dot', 2, 1.6, ['#']);

    // Straight lines (colour 0)
    add('h2', 0, 3.5, ['##']);
    add('v2', 0, 3.5, ['#', '#']);
    add('h3', 0, 4.5, ['###']);
    add('v3', 0, 4.5, ['#', '#', '#']);
    add('h4', 0, 2.8, ['####']);
    add('v4', 0, 2.8, ['#', '#', '#', '#']);
    add('h5', 0, 1.6, ['#####']);
    add('v5', 0, 1.6, ['#', '#', '#', '#', '#']);

    // Squares and rectangles (colour 1)
    add('sq2', 1, 4.5, ['##', '##']);
    add('sq3', 1, 1.0, ['###', '###', '###']);
    add('r23', 1, 2.0, ['###', '###']);
    add('r32', 1, 2.0, ['##', '##', '##']);

    // Small corners (colour 2)
    add('c1', 2, 3.0, ['#.', '##']);
    add('c2', 2, 3.0, ['.#', '##']);
    add('c3', 2, 3.0, ['##', '#.']);
    add('c4', 2, 3.0, ['##', '.#']);

    // Big corners (colour 3)
    add('b1', 3, 1.2, ['#..', '#..', '###']);
    add('b2', 3, 1.2, ['..#', '..#', '###']);
    add('b3', 3, 1.2, ['###', '#..', '#..']);
    add('b4', 3, 1.2, ['###', '..#', '..#']);

    // T shapes (colour 4)
    add('t1', 4, 2.2, ['###', '.#.']);
    add('t2', 4, 2.2, ['.#.', '###']);
    add('t3', 4, 2.2, ['#.', '##', '#.']);
    add('t4', 4, 2.2, ['.#', '##', '.#']);

    // S / Z shapes (colour 5)
    add('s1', 5, 2.0, ['.##', '##.']);
    add('s2', 5, 2.0, ['##.', '.##']);
    add('s3', 5, 2.0, ['#.', '##', '.#']);
    add('s4', 5, 2.0, ['.#', '##', '#.']);

    // J / L tetrominoes (colour 6)
    add('j1', 6, 2.0, ['#.', '#.', '##']);
    add('j2', 6, 2.0, ['.#', '.#', '##']);
    add('j3', 6, 2.0, ['##', '#.', '#.']);
    add('j4', 6, 2.0, ['##', '.#', '.#']);
    add('j5', 6, 2.0, ['###', '#..']);
    add('j6', 6, 2.0, ['###', '..#']);
    add('j7', 6, 2.0, ['#..', '###']);
    add('j8', 6, 2.0, ['..#', '###']);

    return list;
  }
}
