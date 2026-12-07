import 'package:dartchess_webok/dartchess_webok.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/chess_game.dart';
import '../../../data/models/game_result.dart';
import '../exceptions/pgn_replay_exceptions.dart';
import '../models/game_position.dart';
import '../models/game_position_sequence.dart';
import '../services/pgn_replay_service.dart';
import 'analysis_controller.dart';

/// Immutable UI navigation and read-only board inspection state for [GameAnalyzerScreen].
@immutable
class AnalyzerSessionState {
  const AnalyzerSessionState({
    required this.game,
    this.sequence,
    this.replayError,
    this.selectedPositionIndex = 0,
    this.flipped = false,
    this.selectedSquare,
    this.isExploringVariation = false,
    this.variationSourcePositionIndex,
    this.variationMovesUci = const [],
    this.variationMovesSan = const [],
    this.variationFens = const [],
    this.variationPlyIndex = 0,
  });

  final ChessGame game;
  final GamePositionSequence? sequence;
  final String? replayError;
  final int selectedPositionIndex;
  final bool flipped;
  final Square? selectedSquare;

  // Engine best-move / principal variation exploration state (read-only overlay).
  final bool isExploringVariation;
  final int? variationSourcePositionIndex;
  final List<String> variationMovesUci;
  final List<String> variationMovesSan;

  /// `variationFens[0]` is the starting FEN before `variationMovesUci[0]`;
  /// `variationFens[k]` (`1..len`) is the FEN after `k` variation moves.
  final List<String> variationFens;
  final int variationPlyIndex;

  int get totalPositions => sequence?.positions.length ?? 0;
  int get totalHalfMoves => sequence?.totalHalfMoves ?? 0;

  GamePosition? get currentMainlinePosition =>
      sequence?.positionAt(selectedPositionIndex);

  /// FEN currently rendered on the chessboard (variation overlay takes precedence).
  String get displayedFen {
    if (isExploringVariation &&
        variationPlyIndex >= 0 &&
        variationPlyIndex < variationFens.length) {
      return variationFens[variationPlyIndex];
    }
    return currentMainlinePosition?.fen ??
        'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
  }

  /// Last move UCI highlighted on the chessboard.
  String? get displayedLastMoveUci {
    if (isExploringVariation) {
      if (variationPlyIndex > 0 &&
          variationPlyIndex - 1 < variationMovesUci.length) {
        return variationMovesUci[variationPlyIndex - 1];
      }
      if (variationSourcePositionIndex != null &&
          variationSourcePositionIndex! > 0) {
        return sequence?.positionAt(variationSourcePositionIndex!)?.uciNotation;
      }
      return null;
    }
    return currentMainlinePosition?.uciNotation;
  }

  /// Arrow for the next suggested variation move while exploring, or null.
  String? get variationNextArrowUci {
    if (!isExploringVariation) return null;
    if (variationPlyIndex < variationMovesUci.length) {
      return variationMovesUci[variationPlyIndex];
    }
    return null;
  }

  bool get canGoBack {
    if (isExploringVariation) return variationPlyIndex > 0;
    return selectedPositionIndex > 0;
  }

  bool get canGoForward {
    if (isExploringVariation) {
      return variationPlyIndex < variationMovesUci.length;
    }
    return selectedPositionIndex < totalHalfMoves;
  }

  AnalyzerSessionState copyWith({
    GamePositionSequence? sequence,
    String? replayError,
    bool clearReplayError = false,
    int? selectedPositionIndex,
    bool? flipped,
    Square? selectedSquare,
    bool clearSelectedSquare = false,
    bool? isExploringVariation,
    int? variationSourcePositionIndex,
    bool clearVariationSource = false,
    List<String>? variationMovesUci,
    List<String>? variationMovesSan,
    List<String>? variationFens,
    int? variationPlyIndex,
  }) {
    return AnalyzerSessionState(
      game: game,
      sequence: sequence ?? this.sequence,
      replayError: clearReplayError ? null : (replayError ?? this.replayError),
      selectedPositionIndex:
          selectedPositionIndex ?? this.selectedPositionIndex,
      flipped: flipped ?? this.flipped,
      selectedSquare: clearSelectedSquare
          ? null
          : (selectedSquare ?? this.selectedSquare),
      isExploringVariation: isExploringVariation ?? this.isExploringVariation,
      variationSourcePositionIndex: clearVariationSource
          ? null
          : (variationSourcePositionIndex ?? this.variationSourcePositionIndex),
      variationMovesUci: variationMovesUci ?? this.variationMovesUci,
      variationMovesSan: variationMovesSan ?? this.variationMovesSan,
      variationFens: variationFens ?? this.variationFens,
      variationPlyIndex: variationPlyIndex ?? this.variationPlyIndex,
    );
  }
}

/// Manages selected move index, board orientation, read-only square inspection,
/// and engine principal-variation stepping without mutating [ChessGame].
class AnalyzerSessionController extends StateNotifier<AnalyzerSessionState> {
  AnalyzerSessionController({
    required ChessGame game,
    required PgnReplayService replayService,
  }) : super(
         AnalyzerSessionState(
           game: game,
           flipped: game.playerColor == PlayerColor.black,
         ),
       ) {
    _initialize(replayService);
  }

  void _initialize(PgnReplayService replayService) {
    try {
      final sequence = replayService.replayGame(state.game);
      state = state.copyWith(sequence: sequence, clearReplayError: true);
    } on PgnReplayException catch (e) {
      state = state.copyWith(replayError: e.message);
    } catch (e) {
      state = state.copyWith(replayError: 'Unable to replay PGN: $e');
    }
  }

  void selectPosition(int index) {
    final maxIdx = state.totalHalfMoves;
    if (state.sequence == null) return;
    final clamped = index.clamp(0, maxIdx);
    state = state.copyWith(
      selectedPositionIndex: clamped,
      clearSelectedSquare: true,
      isExploringVariation: false,
      clearVariationSource: true,
      variationMovesUci: const [],
      variationMovesSan: const [],
      variationFens: const [],
      variationPlyIndex: 0,
    );
  }

  void goToFirst() {
    if (state.isExploringVariation) {
      state = state.copyWith(variationPlyIndex: 0, clearSelectedSquare: true);
      return;
    }
    selectPosition(0);
  }

  void goToPrevious() {
    if (state.isExploringVariation) {
      stepVariationBackward();
      return;
    }
    selectPosition(state.selectedPositionIndex - 1);
  }

  void goToNext() {
    if (state.isExploringVariation) {
      stepVariationForward();
      return;
    }
    selectPosition(state.selectedPositionIndex + 1);
  }

  void goToLast() {
    if (state.isExploringVariation) {
      state = state.copyWith(
        variationPlyIndex: state.variationMovesUci.length,
        clearSelectedSquare: true,
      );
      return;
    }
    selectPosition(state.totalHalfMoves);
  }

  void toggleFlip() {
    state = state.copyWith(flipped: !state.flipped);
  }

  void selectSquare(Square? square) {
    if (square == null || state.selectedSquare == square) {
      state = state.copyWith(clearSelectedSquare: true);
      return;
    }
    state = state.copyWith(selectedSquare: square);
  }

  /// Launches read-only variation exploration starting from [branchFromPositionIndex]
  /// along [pvUci], automatically stepping into the first engine move when legal.
  void enterVariation({
    required int branchFromPositionIndex,
    required List<String> pvUci,
  }) {
    final basePos = state.sequence?.positionAt(branchFromPositionIndex);
    if (basePos == null || pvUci.isEmpty) return;

    Position? chessPos;
    try {
      chessPos = Position.setupPosition(
        Rule.chess,
        Setup.parseFen(basePos.fen),
      );
    } catch (_) {
      return;
    }

    final validUci = <String>[];
    final validSan = <String>[];
    final fens = <String>[basePos.fen];

    for (final rawUci in pvUci) {
      final move = Move.fromUci(rawUci);
      if (move == null || !chessPos!.isLegal(move)) break;
      final (nextPos, san) = chessPos.makeSan(move);
      validUci.add(move.uci);
      validSan.add(san);
      fens.add(nextPos.fen);
      chessPos = nextPos;
    }

    if (validUci.isEmpty) return;

    state = state.copyWith(
      isExploringVariation: true,
      variationSourcePositionIndex: branchFromPositionIndex,
      variationMovesUci: List<String>.unmodifiable(validUci),
      variationMovesSan: List<String>.unmodifiable(validSan),
      variationFens: List<String>.unmodifiable(fens),
      variationPlyIndex: 1,
      clearSelectedSquare: true,
    );
  }

  void stepVariationForward() {
    if (!state.isExploringVariation) return;
    final next = (state.variationPlyIndex + 1).clamp(
      0,
      state.variationMovesUci.length,
    );
    state = state.copyWith(variationPlyIndex: next, clearSelectedSquare: true);
  }

  void stepVariationBackward() {
    if (!state.isExploringVariation) return;
    if (state.variationPlyIndex <= 0) {
      exitVariation();
      return;
    }
    state = state.copyWith(
      variationPlyIndex: state.variationPlyIndex - 1,
      clearSelectedSquare: true,
    );
  }

  void stepVariationTo(int ply) {
    if (!state.isExploringVariation) return;
    state = state.copyWith(
      variationPlyIndex: ply.clamp(0, state.variationMovesUci.length),
      clearSelectedSquare: true,
    );
  }

  void exitVariation() {
    if (!state.isExploringVariation) return;
    state = state.copyWith(
      isExploringVariation: false,
      clearVariationSource: true,
      variationMovesUci: const [],
      variationMovesSan: const [],
      variationFens: const [],
      variationPlyIndex: 0,
      clearSelectedSquare: true,
    );
  }
}

final analyzerSessionProvider = StateNotifierProvider.autoDispose
    .family<AnalyzerSessionController, AnalyzerSessionState, ChessGame>((
      ref,
      game,
    ) {
      return AnalyzerSessionController(
        game: game,
        replayService: ref.watch(pgnReplayServiceProvider),
      );
    });
