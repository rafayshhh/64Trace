import '../../../core/errors/app_failure.dart';
import '../../../data/models/game_result.dart';

/// Base failure for PGN replay and position reconstruction errors.
base class PgnReplayException extends AnalysisFailure {
  const PgnReplayException(
    super.message, {
    this.moveIndex,
    this.moveNumber,
    this.side,
    this.token,
    this.fen,
  });

  /// 1-based half-move (ply) index where replay failed, if applicable.
  final int? moveIndex;

  /// Full-move number in PGN where replay failed, if applicable.
  final int? moveNumber;

  /// Side to move at the failing ply, if applicable.
  final PlayerColor? side;

  /// Offending PGN token or SAN string, if applicable.
  final String? token;

  /// Board FEN immediately prior to the failing move, if applicable.
  final String? fen;
}

/// Thrown when a game has empty/missing PGN text or contains zero moves.
final class MissingPgnException extends PgnReplayException {
  const MissingPgnException([
    super.message = 'Game has no PGN moves to replay.',
  ]);
}

/// Thrown when PGN syntax, headers, delimiters, or move tokens are malformed.
final class InvalidPgnException extends PgnReplayException {
  const InvalidPgnException(
    super.message, {
    super.moveIndex,
    super.moveNumber,
    super.side,
    super.token,
  });
}

/// Thrown when a PGN `[FEN "..."]` header is malformed or defines an illegal board setup.
final class InvalidStartingFenException extends PgnReplayException {
  const InvalidStartingFenException(super.message, {super.fen, super.token});
}

/// Thrown when a PGN specifies a non-standard chess variant unsupported by the analyzer.
final class UnsupportedVariantException extends PgnReplayException {
  const UnsupportedVariantException(this.variant, [String? detail])
    : super(
        detail ??
            'Unsupported chess variant "$variant". Only standard chess is supported.',
        token: variant,
      );

  final String variant;
}

/// Thrown when a move in the PGN cannot be parsed or is illegal in the current position.
final class IllegalMoveException extends PgnReplayException {
  const IllegalMoveException({
    required String san,
    required int moveIndex,
    required int moveNumber,
    required PlayerColor side,
    required String fen,
    String reason = 'Illegal or ambiguous move in standard chess.',
  }) : super(
         'Illegal move "$san" at move $moveNumber (${side == PlayerColor.white ? 'White' : 'Black'}, ply $moveIndex): $reason',
         moveIndex: moveIndex,
         moveNumber: moveNumber,
         side: side,
         token: san,
         fen: fen,
       );
}
