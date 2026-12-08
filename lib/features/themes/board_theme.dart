import 'dart:convert';

import 'package:material_ui/material_ui.dart';

enum BoardThemePreset {
  classic,
  green,
  blue,
  brown,
  walnut,
  marble,
  slate,
  tournament,
  midnight,
  traceSignature;

  String get displayName => switch (this) {
    BoardThemePreset.classic => 'Classic',
    BoardThemePreset.green => 'Green',
    BoardThemePreset.blue => 'Blue',
    BoardThemePreset.brown => 'Brown',
    BoardThemePreset.walnut => 'Walnut',
    BoardThemePreset.marble => 'Marble',
    BoardThemePreset.slate => 'Slate',
    BoardThemePreset.tournament => 'Tournament',
    BoardThemePreset.midnight => 'Midnight',
    BoardThemePreset.traceSignature => '64Trace Signature',
  };

  Color get lightSquare => switch (this) {
    BoardThemePreset.classic => const Color(0xFFEEEED2),
    BoardThemePreset.green => const Color(0xFFD8E4D4),
    BoardThemePreset.blue => const Color(0xFFDEE3E6),
    BoardThemePreset.brown => const Color(0xFFF0D9B5),
    BoardThemePreset.walnut => const Color(0xFFE6CCB2),
    BoardThemePreset.marble => const Color(0xFFF3F4F6),
    BoardThemePreset.slate => const Color(0xFFCBD5E1),
    BoardThemePreset.tournament => const Color(0xFFE8E6D9),
    BoardThemePreset.midnight => const Color(0xFF94A3B8),
    BoardThemePreset.traceSignature => const Color(0xFFB6C0B5),
  };

  Color get darkSquare => switch (this) {
    BoardThemePreset.classic => const Color(0xFF769656),
    BoardThemePreset.green => const Color(0xFF557A5B),
    BoardThemePreset.blue => const Color(0xFF5D8AA8),
    BoardThemePreset.brown => const Color(0xFFB58863),
    BoardThemePreset.walnut => const Color(0xFF7F5539),
    BoardThemePreset.marble => const Color(0xFF6B7280),
    BoardThemePreset.slate => const Color(0xFF475569),
    BoardThemePreset.tournament => const Color(0xFF4F6454),
    BoardThemePreset.midnight => const Color(0xFF1E293B),
    BoardThemePreset.traceSignature => const Color(0xFF2E4A3B),
  };

  Color get lightCoord => switch (this) {
    BoardThemePreset.classic => const Color(0xFF4D6636),
    BoardThemePreset.green => const Color(0xFF3A543E),
    BoardThemePreset.blue => const Color(0xFF3B5E75),
    BoardThemePreset.brown => const Color(0xFF8C6239),
    BoardThemePreset.walnut => const Color(0xFF5C3A21),
    BoardThemePreset.marble => const Color(0xFF374151),
    BoardThemePreset.slate => const Color(0xFF1E293B),
    BoardThemePreset.tournament => const Color(0xFF3E5042),
    BoardThemePreset.midnight => const Color(0xFF0F172A),
    BoardThemePreset.traceSignature => const Color(0xFF1E3328),
  };

  Color get darkCoord => switch (this) {
    BoardThemePreset.classic => const Color(0xFFF5F5E6),
    BoardThemePreset.green => const Color(0xFFEAF2EA),
    BoardThemePreset.blue => const Color(0xFFEAF2F8),
    BoardThemePreset.brown => const Color(0xFFF5E6D3),
    BoardThemePreset.walnut => const Color(0xFFF3E5D8),
    BoardThemePreset.marble => const Color(0xFFF9FAFB),
    BoardThemePreset.slate => const Color(0xFFF1F5F9),
    BoardThemePreset.tournament => const Color(0xFFEFECE1),
    BoardThemePreset.midnight => const Color(0xFFE2E8F0),
    BoardThemePreset.traceSignature => const Color(0xFFD6E5DC),
  };

  Color get lastMoveHighlight => switch (this) {
    BoardThemePreset.blue ||
    BoardThemePreset.midnight => const Color(0x5538BDF8),
    BoardThemePreset.brown ||
    BoardThemePreset.walnut => const Color(0x55F59E0B),
    _ => const Color(0x5522C55E),
  };

  Color get selectedSquareHighlight => switch (this) {
    BoardThemePreset.blue ||
    BoardThemePreset.midnight => const Color(0x660EA5E9),
    _ => const Color(0x663B82F6),
  };

  Color get legalMoveColor => const Color(0x47000000);

  Color get checkHighlightColor => const Color(0x88EF4444);

  Color get boardBorderColor => darkSquare.withValues(alpha: 0.7);

  static BoardThemePreset fromName(String? name) {
    return switch (name) {
      'classicGreen' => BoardThemePreset.green,
      'ocean' => BoardThemePreset.blue,
      'highContrast' => BoardThemePreset.slate,
      _ => BoardThemePreset.values.firstWhere(
        (e) => e.name == name,
        orElse: () => BoardThemePreset.traceSignature,
      ),
    };
  }
}

enum PieceThemePreset {
  classicStaunton,
  modern,
  minimal,
  neo,
  tournament,
  glass,
  traceSignature;

  String get displayName => switch (this) {
    PieceThemePreset.classicStaunton => 'Classic Staunton',
    PieceThemePreset.modern => 'Modern',
    PieceThemePreset.minimal => 'Minimal',
    PieceThemePreset.neo => 'Neo',
    PieceThemePreset.tournament => 'Tournament',
    PieceThemePreset.glass => 'Glass',
    PieceThemePreset.traceSignature => '64Trace Signature',
  };

  static PieceThemePreset fromName(String? name) {
    return switch (name) {
      'staunton' => PieceThemePreset.classicStaunton,
      _ => PieceThemePreset.values.firstWhere(
        (e) => e.name == name,
        orElse: () => PieceThemePreset.classicStaunton,
      ),
    };
  }
}

@immutable
class BoardCustomization {
  const BoardCustomization({
    this.boardTheme = BoardThemePreset.traceSignature,
    this.pieceTheme = PieceThemePreset.classicStaunton,
    this.showCoordinates = true,
    this.showLegalMoves = true,
    this.highlightLastMove = true,
    this.highlightSelectedSquare = true,
    this.animatePieces = true,
  });

  final BoardThemePreset boardTheme;
  final PieceThemePreset pieceTheme;
  final bool showCoordinates;
  final bool showLegalMoves;
  final bool highlightLastMove;
  final bool highlightSelectedSquare;
  final bool animatePieces;

  BoardCustomization copyWith({
    BoardThemePreset? boardTheme,
    PieceThemePreset? pieceTheme,
    bool? showCoordinates,
    bool? showLegalMoves,
    bool? highlightLastMove,
    bool? highlightSelectedSquare,
    bool? animatePieces,
  }) {
    return BoardCustomization(
      boardTheme: boardTheme ?? this.boardTheme,
      pieceTheme: pieceTheme ?? this.pieceTheme,
      showCoordinates: showCoordinates ?? this.showCoordinates,
      showLegalMoves: showLegalMoves ?? this.showLegalMoves,
      highlightLastMove: highlightLastMove ?? this.highlightLastMove,
      highlightSelectedSquare:
          highlightSelectedSquare ?? this.highlightSelectedSquare,
      animatePieces: animatePieces ?? this.animatePieces,
    );
  }

  Map<String, dynamic> toJson() => {
    'boardTheme': boardTheme.name,
    'pieceTheme': pieceTheme.name,
    'showCoordinates': showCoordinates,
    'showLegalMoves': showLegalMoves,
    'highlightLastMove': highlightLastMove,
    'highlightSelectedSquare': highlightSelectedSquare,
    'animatePieces': animatePieces,
  };

  factory BoardCustomization.fromJson(Map<String, dynamic> json) {
    return BoardCustomization(
      boardTheme: BoardThemePreset.fromName(json['boardTheme'] as String?),
      pieceTheme: PieceThemePreset.fromName(json['pieceTheme'] as String?),
      showCoordinates: json['showCoordinates'] as bool? ?? true,
      showLegalMoves: json['showLegalMoves'] as bool? ?? true,
      highlightLastMove: json['highlightLastMove'] as bool? ?? true,
      highlightSelectedSquare: json['highlightSelectedSquare'] as bool? ?? true,
      animatePieces: json['animatePieces'] as bool? ?? true,
    );
  }

  String toJsonString() => jsonEncode(toJson());

  factory BoardCustomization.fromJsonString(String raw) =>
      BoardCustomization.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
