import 'package:dartchess_webok/dartchess_webok.dart';

import '../../../data/models/chess_game.dart';
import '../../../data/models/game_result.dart';
import 'pgn_replay_service.dart';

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

/// Parses a [ChessGame]'s PGN using [PgnReplayService] and adapts the replayed
/// sequence into sequential [ReconstructedPly] entries for game-level classification.
class PgnPositionReconstructor {
  const PgnPositionReconstructor({
    this.replayService = const PgnReplayService(),
  });

  final PgnReplayService replayService;

  ReconstructedGame reconstruct(ChessGame game) {
    final trace = replayService.replayGameWithTrace(game);
    final seq = trace.sequence;
    final chessPositions = trace.positions;
    final plies = <ReconstructedPly>[];

    for (var i = 1; i < seq.positions.length; i++) {
      final posBeforeModel = seq.positions[i - 1];
      final posAfterModel = seq.positions[i];
      final chessBefore = chessPositions[i - 1];
      final chessAfter = chessPositions[i];

      plies.add(
        ReconstructedPly(
          ply: i,
          moveNumber: posAfterModel.moveNumber,
          side: posAfterModel.playedBy ?? posBeforeModel.sideToMove,
          fenBefore: posBeforeModel.fen,
          fenAfter: posAfterModel.fen,
          playedMoveSan: posAfterModel.sanNotation ?? '',
          playedMoveUci: posAfterModel.uciNotation ?? '',
          positionBefore: chessBefore,
          positionAfter: chessAfter,
          isCheckmate: chessAfter.isCheckmate,
          isStalemate: chessAfter.isStalemate,
          isDraw: chessAfter.isStalemate || chessAfter.isInsufficientMaterial,
        ),
      );
    }

    return ReconstructedGame(
      startingFen: seq.startingFen,
      plies: plies,
      finalPosition: chessPositions.last,
    );
  }
}
