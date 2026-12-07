import 'dart:convert';

import 'package:material_ui/material_ui.dart';

enum BoardThemePreset {
  classicGreen,
  walnut,
  ocean,
  midnight,
  highContrast;

  String get displayName => switch (this) {
    BoardThemePreset.classicGreen => 'Classic Green',
    BoardThemePreset.walnut => 'Tournament Walnut',
    BoardThemePreset.ocean => 'Ocean Blue',
    BoardThemePreset.midnight => 'Midnight Slate',
    BoardThemePreset.highContrast => 'High Contrast',
  };

  Color get lightSquare => switch (this) {
    BoardThemePreset.classicGreen => const Color(0xFFB6C0B5),
    BoardThemePreset.walnut => const Color(0xFFF0D9B5),
    BoardThemePreset.ocean => const Color(0xFFDEE3E6),
    BoardThemePreset.midnight => const Color(0xFF94A3B8),
    BoardThemePreset.highContrast => const Color(0xFFFFFFFF),
  };

  Color get darkSquare => switch (this) {
    BoardThemePreset.classicGreen => const Color(0xFF4F6454),
    BoardThemePreset.walnut => const Color(0xFFB58863),
    BoardThemePreset.ocean => const Color(0xFF5D8AA8),
    BoardThemePreset.midnight => const Color(0xFF334155),
    BoardThemePreset.highContrast => const Color(0xFF1E293B),
  };

  Color get lightCoord => switch (this) {
    BoardThemePreset.classicGreen => const Color(0xFF3E5042),
    BoardThemePreset.walnut => const Color(0xFF8C6239),
    BoardThemePreset.ocean => const Color(0xFF3B5E75),
    BoardThemePreset.midnight => const Color(0xFF1E293B),
    BoardThemePreset.highContrast => const Color(0xFF0F172A),
  };

  Color get darkCoord => switch (this) {
    BoardThemePreset.classicGreen => const Color(0xFFD6E0D6),
    BoardThemePreset.walnut => const Color(0xFFF5E6D3),
    BoardThemePreset.ocean => const Color(0xFFEAF2F8),
    BoardThemePreset.midnight => const Color(0xFFE2E8F0),
    BoardThemePreset.highContrast => const Color(0xFFF8FAFC),
  };
}

enum PieceThemePreset {
  staunton,
  minimal,
  neo;

  String get displayName => switch (this) {
    PieceThemePreset.staunton => 'Classic Staunton',
    PieceThemePreset.minimal => 'Minimal',
    PieceThemePreset.neo => 'Neo Bold',
  };
}

@immutable
class BoardCustomization {
  const BoardCustomization({
    this.boardTheme = BoardThemePreset.classicGreen,
    this.pieceTheme = PieceThemePreset.staunton,
    this.showCoordinates = true,
  });

  final BoardThemePreset boardTheme;
  final PieceThemePreset pieceTheme;
  final bool showCoordinates;

  BoardCustomization copyWith({
    BoardThemePreset? boardTheme,
    PieceThemePreset? pieceTheme,
    bool? showCoordinates,
  }) {
    return BoardCustomization(
      boardTheme: boardTheme ?? this.boardTheme,
      pieceTheme: pieceTheme ?? this.pieceTheme,
      showCoordinates: showCoordinates ?? this.showCoordinates,
    );
  }

  Map<String, dynamic> toJson() => {
    'boardTheme': boardTheme.name,
    'pieceTheme': pieceTheme.name,
    'showCoordinates': showCoordinates,
  };

  String toJsonString() => jsonEncode(toJson());

  factory BoardCustomization.fromJson(Map<String, dynamic> json) {
    return BoardCustomization(
      boardTheme: BoardThemePreset.values.byName(
        (json['boardTheme'] as String?) ?? BoardThemePreset.classicGreen.name,
      ),
      pieceTheme: PieceThemePreset.values.byName(
        (json['pieceTheme'] as String?) ?? PieceThemePreset.staunton.name,
      ),
      showCoordinates: (json['showCoordinates'] as bool?) ?? true,
    );
  }

  factory BoardCustomization.fromJsonString(String raw) =>
      BoardCustomization.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
