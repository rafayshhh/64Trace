import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../data/models/chess_game.dart';
import '../../accounts/account_controller.dart';
import '../exceptions/engine_exceptions.dart';
import '../models/analysis_progress.dart';
import '../models/engine_configuration.dart';
import '../models/engine_evaluation.dart';
import '../models/game_analysis.dart';
import '../repositories/analysis_repository.dart';
import '../services/chess_engine.dart';
import '../services/engine_factory.dart';
import '../services/game_analysis_pipeline.dart';
import '../services/pgn_replay_service.dart';

final chessEngineProvider = Provider<ChessEngineService>((ref) {
  final engine = createPlatformChessEngine();
  ref.onDispose(() => unawaited(engine.dispose()));
  return engine;
});

final pgnReplayServiceProvider = Provider<PgnReplayService>((ref) {
  return const PgnReplayService();
});

final analysisRepositoryProvider = Provider<AnalysisRepository>((ref) {
  return AnalysisRepository(storage: ref.watch(localStorageProvider));
});

final analysisPipelineProvider = Provider<GameAnalysisPipeline>((ref) {
  return GameAnalysisPipeline(
    replayService: ref.watch(pgnReplayServiceProvider),
  );
});

final analysisConfigProvider = StateProvider<EngineConfiguration>((ref) {
  return const EngineConfiguration();
});

final savedGameAnalysisProvider = Provider.family<GameAnalysis?, String>((
  ref,
  gameId,
) {
  ref.watch(localDataRevisionProvider);
  ref.watch(
    analysisControllerProvider.select(
      (s) => (s.status, s.analysis?.analysisId),
    ),
  );
  ref.watch(accountsControllerProvider);
  return ref.watch(analysisRepositoryProvider).getAnalysis(gameId);
});

final gameHasCheckpointProvider = Provider.family<bool, String>((ref, gameId) {
  ref.watch(localDataRevisionProvider);
  ref.watch(
    analysisControllerProvider.select((s) => (s.status, s.completedPositions)),
  );
  return ref.watch(analysisRepositoryProvider).getCheckpoint(gameId) != null;
});

class AnalysisController extends StateNotifier<AnalysisProgress> {
  AnalysisController(this._ref) : super(const AnalysisProgress());

  final Ref _ref;
  bool _cancelled = false;
  bool _paused = false;

  Future<void> analyzeGame(
    ChessGame game, {
    bool forceReanalyze = false,
    bool resumeFromCheckpoint = false,
  }) async {
    if (state.isRunning || _ref.read(localDataMutationProvider)) return;

    final repo = _ref.read(analysisRepositoryProvider);
    if (!forceReanalyze && !resumeFromCheckpoint) {
      final cached = repo.getAnalysis(game.id);
      if (cached != null) {
        state = AnalysisProgress(
          status: AnalysisStatus.completed,
          gameId: game.id,
          currentPly: cached.moves.length,
          totalPlies: cached.moves.length,
          totalPositions: cached.moves.length + 1,
          completedPositions: cached.moves.length + 1,
          estimatedRemainingTime: Duration.zero,
          analysis: cached,
        );
        return;
      }
    }

    _cancelled = false;
    _paused = false;
    final config = _ref.read(analysisConfigProvider);
    final engine = _ref.read(chessEngineProvider);
    final pipeline = _ref.read(analysisPipelineProvider);

    Map<int, EngineEvaluation>? resumedEvaluations;
    if (resumeFromCheckpoint) {
      final checkpoint = repo.getCheckpoint(game.id);
      if (checkpoint != null && checkpoint.configuration == config) {
        resumedEvaluations = checkpoint.evaluatedByIndex;
      }
    }

    state = AnalysisProgress(
      status: AnalysisStatus.initializingEngine,
      gameId: game.id,
      completedPositions: resumedEvaluations?.length ?? 0,
    );

    try {
      final result = await pipeline.analyzeGame(
        game: game,
        engine: engine,
        configuration: config,
        isCancelled: () => _cancelled,
        isPaused: () => _paused,
        resumedEvaluations: resumedEvaluations,
        onCheckpoint: (cp) => unawaited(repo.saveCheckpoint(cp)),
        onProgress: (progress) {
          if (!_cancelled && !_paused) {
            state = progress;
          }
        },
      );

      await repo.saveAnalysis(result, keepVariants: true);
      await repo.deleteCheckpoint(game.id);
      state = AnalysisProgress(
        status: AnalysisStatus.completed,
        gameId: game.id,
        currentPly: result.moves.length,
        totalPlies: result.moves.length,
        totalPositions: result.moves.length + 1,
        completedPositions: result.moves.length + 1,
        estimatedRemainingTime: Duration.zero,
        analysis: result,
      );
    } on AnalysisPausedFailure {
      state = state.copyWith(
        status: AnalysisStatus.paused,
        gameId: game.id,
        clearEstimatedRemainingTime: true,
      );
    } on AnalysisCancelledFailure {
      await repo.deleteCheckpoint(game.id);
      state = AnalysisProgress(
        status: AnalysisStatus.cancelled,
        gameId: game.id,
        errorMessage: 'Analysis cancelled.',
      );
    } on EngineCancelledException {
      await repo.deleteCheckpoint(game.id);
      state = AnalysisProgress(
        status: AnalysisStatus.cancelled,
        gameId: game.id,
        errorMessage: 'Analysis cancelled.',
      );
    } on AppFailure catch (e) {
      state = AnalysisProgress(
        status: AnalysisStatus.error,
        gameId: game.id,
        errorMessage: e.message,
      );
    } catch (e) {
      state = AnalysisProgress(
        status: AnalysisStatus.error,
        gameId: game.id,
        errorMessage: 'Analysis failed: $e',
      );
    }
  }

  /// Pauses active analysis cleanly after stopping the engine and keeping saved progress.
  Future<void> pauseAnalysis() async {
    if (!state.isRunning) return;
    _paused = true;
    try {
      await _ref.read(chessEngineProvider).stop();
    } catch (_) {
      // Ignore stop errors while pausing.
    }
    state = state.copyWith(
      status: AnalysisStatus.paused,
      clearEstimatedRemainingTime: true,
    );
  }

  /// Resumes a previously paused or checkpointed game analysis if compatible progress exists.
  Future<void> resumeAnalysis(ChessGame game) async {
    await analyzeGame(game, forceReanalyze: true, resumeFromCheckpoint: true);
  }

  Future<void> cancelAnalysis() async {
    if (!state.isRunning && !state.isPaused) return;
    _cancelled = true;
    _paused = false;
    final gameId = state.gameId;
    try {
      await _ref.read(chessEngineProvider).stop();
    } catch (_) {
      // Ignore stop errors during cancellation.
    }
    if (gameId != null) {
      await _ref.read(analysisRepositoryProvider).deleteCheckpoint(gameId);
    }
    state = state.copyWith(
      status: AnalysisStatus.cancelled,
      errorMessage: 'Analysis cancelled.',
      clearMoveLabel: true,
      clearEstimatedRemainingTime: true,
    );
  }
}

final analysisControllerProvider =
    StateNotifierProvider<AnalysisController, AnalysisProgress>((ref) {
      return AnalysisController(ref);
    });
