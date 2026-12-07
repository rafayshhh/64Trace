import 'package:flutter/foundation.dart';

import 'game_position.dart';

/// Replay outcome classification for a [GamePositionSequence].
enum ReplayValidationStatus { valid, validWithWarnings, invalid }

/// Complete, ordered sequence of legal positions replayed from a PGN game.
@immutable
class GamePositionSequence {
  const GamePositionSequence({
    required this.gameId,
    required this.startingFen,
    required this.positions,
    required this.totalHalfMoves,
    required this.validationStatus,
    this.warnings = const [],
    this.headers = const {},
    this.isFinalCheckmate = false,
    this.isFinalStalemate = false,
    this.isFinalInsufficientMaterial = false,
  });

  /// Identifier of the source [ChessGame] (or caller-supplied ID for standalone PGNs).
  final String gameId;

  /// Canonical starting FEN validated prior to move replay.
  final String startingFen;

  /// Ordered immutable list of positions `[0..totalHalfMoves]`.
  final List<GamePosition> positions;

  /// Total mainline half-moves (plies) in the replayed game (`positions.length - 1`).
  final int totalHalfMoves;

  /// Validation status produced during PGN parsing and legal move replay.
  final ReplayValidationStatus validationStatus;

  /// Non-fatal warnings recorded during replay (e.g. skipped variations, comments, NAGs).
  final List<String> warnings;

  /// Normalized PGN header tags parsed from the game.
  final Map<String, String> headers;

  /// Whether the final position is checkmate.
  final bool isFinalCheckmate;

  /// Whether the final position is stalemate.
  final bool isFinalStalemate;

  /// Whether the final position is draw by insufficient material.
  final bool isFinalInsufficientMaterial;

  /// True when no legal moves exist or material is strictly insufficient at the end.
  bool get isFinalTerminal =>
      isFinalCheckmate || isFinalStalemate || isFinalInsufficientMaterial;

  /// Returns the [GamePosition] at deterministic [index], or null if out of range.
  GamePosition? positionAt(int index) {
    if (index < 0 || index >= positions.length) return null;
    return positions[index];
  }
}
