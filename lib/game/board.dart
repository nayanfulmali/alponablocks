import 'pieces.dart';

/// A cell that was removed by a line clear (used for animations).
class ClearedCell {
  const ClearedCell(this.index, this.colorIndex);
  final int index;
  final int colorIndex;
}

/// What a placement cleared.
class ClearResult {
  const ClearResult(this.rows, this.cols, this.cells);

  final List<int> rows;
  final List<int> cols;
  final List<ClearedCell> cells;

  int get lines => rows.length + cols.length;

  static const ClearResult none = ClearResult([], [], []);
}

/// The 8x8 playing grid. Each entry is -1 (empty) or a colour index 0..6.
class Board {
  Board() : cells = List<int>.filled(size * size, -1);

  Board.fromList(List<int> source) : cells = List<int>.of(source);

  static const int size = 8;

  final List<int> cells;

  Board clone() => Board.fromList(cells);

  int at(int r, int c) => cells[r * size + c];

  int get filled {
    var n = 0;
    for (final v in cells) {
      if (v >= 0) n++;
    }
    return n;
  }

  bool canPlace(PieceShape piece, int row, int col) {
    if (row < 0 || col < 0) return false;
    if (row + piece.rows > size || col + piece.cols > size) return false;
    for (final cell in piece.cells) {
      if (cells[(row + cell.r) * size + (col + cell.c)] >= 0) return false;
    }
    return true;
  }

  bool canPlaceAnywhere(PieceShape piece) {
    for (var r = 0; r <= size - piece.rows; r++) {
      for (var c = 0; c <= size - piece.cols; c++) {
        if (canPlace(piece, r, c)) return true;
      }
    }
    return false;
  }

  /// Places [piece] (caller must have checked [canPlace]) and resolves any
  /// completed rows / columns.
  ClearResult place(PieceShape piece, int row, int col) {
    for (final cell in piece.cells) {
      cells[(row + cell.r) * size + (col + cell.c)] = piece.colorIndex;
    }
    return _resolveClears();
  }

  /// What would be cleared if [piece] were placed here. Does not modify this
  /// board.
  ClearResult previewClears(PieceShape piece, int row, int col) {
    return clone().place(piece, row, col);
  }

  ClearResult _resolveClears() {
    final fullRows = <int>[];
    final fullCols = <int>[];
    for (var r = 0; r < size; r++) {
      var full = true;
      for (var c = 0; c < size; c++) {
        if (cells[r * size + c] < 0) {
          full = false;
          break;
        }
      }
      if (full) fullRows.add(r);
    }
    for (var c = 0; c < size; c++) {
      var full = true;
      for (var r = 0; r < size; r++) {
        if (cells[r * size + c] < 0) {
          full = false;
          break;
        }
      }
      if (full) fullCols.add(c);
    }
    if (fullRows.isEmpty && fullCols.isEmpty) return ClearResult.none;

    final toClear = <int>{};
    for (final r in fullRows) {
      for (var c = 0; c < size; c++) {
        toClear.add(r * size + c);
      }
    }
    for (final c in fullCols) {
      for (var r = 0; r < size; r++) {
        toClear.add(r * size + c);
      }
    }
    final cleared = <ClearedCell>[];
    for (final index in toClear) {
      cleared.add(ClearedCell(index, cells[index]));
      cells[index] = -1;
    }
    return ClearResult(fullRows, fullCols, cleared);
  }
}
