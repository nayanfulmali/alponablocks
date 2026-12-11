import 'package:flutter/material.dart';

/// A colour theme. Piece colours are indexed 0..6 to match [PieceShape].
class AlponaTheme {
  const AlponaTheme({
    required this.id,
    required this.name,
    required this.background,
    required this.backgroundAlt,
    required this.boardFill,
    required this.boardLine,
    required this.accent,
    required this.text,
    required this.textDim,
    required this.pieces,
    required this.motif,
  });

  final String id;
  final String name;
  final Color background;
  final Color backgroundAlt;
  final Color boardFill;
  final Color boardLine;
  final Color accent;
  final Color text;
  final Color textDim;
  final List<Color> pieces;
  final Color motif;

  static const AlponaTheme alpona = AlponaTheme(
    id: 'alpona',
    name: 'Alpona',
    background: Color(0xFFFBF3E4),
    backgroundAlt: Color(0xFFF3E4C8),
    boardFill: Color(0xFFFFFBF2),
    boardLine: Color(0xFFE6D3B0),
    accent: Color(0xFFB3261E),
    text: Color(0xFF3B1F14),
    textDim: Color(0xFF8A6A55),
    motif: Color(0xFFD8BE92),
    pieces: [
      Color(0xFFC62828), // sindoor red
      Color(0xFFEF8F00), // marigold
      Color(0xFF2E7D32), // leaf green
      Color(0xFF1565C0), // indigo
      Color(0xFF8E24AA), // jamun
      Color(0xFF00897B), // peacock teal
      Color(0xFFD81B60), // rose
    ],
  );

  static const AlponaTheme nakshi = AlponaTheme(
    id: 'nakshi',
    name: 'Nakshi Kantha',
    background: Color(0xFF14233D),
    backgroundAlt: Color(0xFF0E1A2E),
    boardFill: Color(0xFF1B2F52),
    boardLine: Color(0xFF2C4673),
    accent: Color(0xFFFFC857),
    text: Color(0xFFF4ECD8),
    textDim: Color(0xFF9FB1CF),
    motif: Color(0xFF2C4673),
    pieces: [
      Color(0xFFFF6B6B),
      Color(0xFFFFC857),
      Color(0xFF6BCB77),
      Color(0xFF4D96FF),
      Color(0xFFC77DFF),
      Color(0xFF2EC4B6),
      Color(0xFFFF8FAB),
    ],
  );

  static const AlponaTheme shapla = AlponaTheme(
    id: 'shapla',
    name: 'Shapla Pond',
    background: Color(0xFFE6F4EE),
    backgroundAlt: Color(0xFFCDE8DC),
    boardFill: Color(0xFFF5FBF8),
    boardLine: Color(0xFFB5D8C8),
    accent: Color(0xFF00695C),
    text: Color(0xFF123A32),
    textDim: Color(0xFF4F7A6E),
    motif: Color(0xFFA9D2C0),
    pieces: [
      Color(0xFFE57373),
      Color(0xFFF2B134),
      Color(0xFF43A047),
      Color(0xFF3F7CAC),
      Color(0xFF9C6ADE),
      Color(0xFF00897B),
      Color(0xFFEC6FA3),
    ],
  );

  static const List<AlponaTheme> all = [alpona, nakshi, shapla];

  static AlponaTheme byId(String id) =>
      all.firstWhere((t) => t.id == id, orElse: () => alpona);

  Brightness get brightness =>
      background.computeLuminance() < 0.4 ? Brightness.dark : Brightness.light;

  ThemeData toMaterial() {
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        brightness: brightness,
      ).copyWith(surface: background),
      textTheme: ThemeData(brightness: brightness)
          .textTheme
          .apply(bodyColor: text, displayColor: text),
    );
  }
}
