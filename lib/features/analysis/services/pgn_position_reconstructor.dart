import 'package:dartchess_webok/dartchess_webok.dart';

import '../../../core/errors/app_failure.dart';
import '../../../data/models/chess_game.dart';
import '../../../data/models/game_result.dart';

class ReconstructedPly {
  const ReconstructedPly({
    required this.ply,
    required this.moveNumber,
    required this.side,
    required this.fenBefore,
    required this.fenAfter,
    required this.playedMoveSan,
    required this.playedMoveUci,
    required this.positionBefore,
    required this.positionAfter,
    required this.isCheckmate,
    required this.isStalemate,
    required this.isDraw,
  });

  final int ply;
  final int moveNumber;
  final PlayerColor side;
  final String fenBefore;
  final String fenAfter;
  final String playedMoveSan;
  final String playedMoveUci;
  final Position positionBefore;
  final Position positionAfter;
  final bool isCheckmate;
  final bool isStalemate;
  final bool isDraw;

  /// Converts a UCI engine move from [positionBefore] to SAN notation if legal.
  String? uciToSan(String? uci) {
    if (uci == null || uci.isEmpty) return null;
    final move = Move.fromUci(uci);
    if (move == null || !positionBefore.isLegal(move)) return null;
    try {
      return positionBefore.makeSan(move).$2;
    } catch (_) {
      return null;
    }
  }
}

class ReconstructedGame {
  const ReconstructedGame({
    required this.startingFen,
    required this.plies,
    required this.finalPosition,
  });

  final String startingFen;
  final List<ReconstructedPly> plies;
  final Position finalPosition;
}

/// Parses a [ChessGame]'s PGN using `dartchess_webok` and reconstructs
/// sequential legal positions for engine evaluation.
class PgnPositionReconstructor {
  const PgnPositionReconstructor();

  ReconstructedGame reconstruct(ChessGame game) {
    if (game.pgn.trim().isEmpty) {
      throw const AnalysisFailure('Game has no PGN moves to analyze.');
    }

    final List<PgnGame<PgnNodeData>> pgnGames;
    try {
      pgnGames = PgnGame.parseMultiGamePgn(game.pgn);
    } catch (e) {
      throw AnalysisFailure('Failed to parse game PGN: $e');
    }

    if (pgnGames.isEmpty) {
      throw const AnalysisFailure('Game PGN contains no valid game data.');
    }

    final pgnGame = pgnGames.first;
    Position position;
    try {
      position = PgnGame.startingPosition(pgnGame.headers);
    } catch (e) {
      throw AnalysisFailure(
        'Unsupported variant or invalid starting FEN in PGN: $e',
      );
    }

    final startingFen = position.fen;
    final plies = <ReconstructedPly>[];

    var plyIndex = 0;
    for (final node in pgnGame.moves.mainline()) {
      plyIndex++;
      final move = position.parseSan(node.san);
      if (move == null) {
        throw AnalysisFailure(
          'Invalid or illegal PGN move "${node.san}" at ply $plyIndex.',
        );
      }

      final side = position.turn == Side.white
          ? PlayerColor.white
          : PlayerColor.black;
      final moveNumber = position.fullmoves;
      final fenBefore = position.fen;
      final (nextPos, normalizedSan) = position.makeSan(move);

      plies.add(
        ReconstructedPly(
          ply: plyIndex,
          moveNumber: moveNumber,
          side: side,
          fenBefore: fenBefore,
          fenAfter: nextPos.fen,
          playedMoveSan: normalizedSan,
          playedMoveUci: move.uci,
          positionBefore: position,
          positionAfter: nextPos,
          isCheckmate: nextPos.isCheckmate,
          isStalemate: nextPos.isStalemate,
          isDraw: nextPos.isStalemate || nextPos.isInsufficientMaterial,
        ),
      );
      position = nextPos;
    }

    if (plies.isEmpty) {
      throw const AnalysisFailure('Game contains no moves to analyze.');
    }

    return ReconstructedGame(
      startingFen: startingFen,
      plies: plies,
      finalPosition: position,
    );
  }
}
