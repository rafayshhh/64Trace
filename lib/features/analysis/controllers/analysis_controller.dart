import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../data/models/chess_game.dart';
import '../../accounts/account_controller.dart';
import '../models/analysis_progress.dart';
import '../models/engine_configuration.dart';
import '../models/game_analysis.dart';
import '../repositories/analysis_repository.dart';
import '../services/chess_engine.dart';
import '../services/engine_factory.dart';
import '../services/game_analysis_pipeline.dart';

final chessEngineProvider = Provider<ChessEngine>((ref) {
  final engine = createPlatformChessEngine();
  ref.onDispose(() => unawaited(engine.dispose()));
  return engine;
});

final analysisRepositoryProvider = Provider<AnalysisRepository>((ref) {
  return AnalysisRepository(storage: ref.watch(localStorageProvider));
});

final analysisPipelineProvider = Provider<GameAnalysisPipeline>((ref) {
  return const GameAnalysisPipeline();
});

final analysisConfigProvider = StateProvider<EngineConfiguration>((ref) {
  return const EngineConfiguration();
});

final savedGameAnalysisProvider = Provider.family<GameAnalysis?, String>((
  ref,
  gameId,
) {
  ref.watch(analysisControllerProvider);
  ref.watch(accountsControllerProvider);
  return ref.watch(analysisRepositoryProvider).getAnalysis(gameId);
});

class AnalysisController extends StateNotifier<AnalysisProgress> {
  AnalysisController(this._ref) : super(const AnalysisProgress());

  final Ref _ref;
  bool _cancelled = false;

  Future<void> analyzeGame(
    ChessGame game, {
    bool forceReanalyze = false,
  }) async {
    if (state.isRunning) return;

    final repo = _ref.read(analysisRepositoryProvider);
    if (!forceReanalyze) {
      final cached = repo.getAnalysis(game.id);
      if (cached != null) {
        state = AnalysisProgress(
          status: AnalysisStatus.completed,
          gameId: game.id,
          currentPly: cached.moves.length,
          totalPlies: cached.moves.length,
          analysis: cached,
        );
        return;
      }
    }

    _cancelled = false;
    final config = _ref.read(analysisConfigProvider);
    final engine = _ref.read(chessEngineProvider);
    final pipeline = _ref.read(analysisPipelineProvider);

    state = AnalysisProgress(
      status: AnalysisStatus.initializingEngine,
      gameId: game.id,
    );

    try {
      final result = await pipeline.analyzeGame(
        game: game,
        engine: engine,
        configuration: config,
        isCancelled: () => _cancelled,
        onProgress: (progress) {
          if (!_cancelled) {
            state = progress;
          }
        },
      );

      await repo.saveAnalysis(result);
      state = AnalysisProgress(
        status: AnalysisStatus.completed,
        gameId: game.id,
        currentPly: result.moves.length,
        totalPlies: result.moves.length,
        analysis: result,
      );
    } on AnalysisCancelledFailure {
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

  Future<void> cancelAnalysis() async {
    if (!state.isRunning) return;
    _cancelled = true;
    try {
      await _ref.read(chessEngineProvider).stop();
    } catch (_) {
      // Ignore stop errors during cancellation.
    }
    state = state.copyWith(
      status: AnalysisStatus.cancelled,
      errorMessage: 'Analysis cancelled.',
      clearMoveLabel: true,
    );
  }
}

final analysisControllerProvider =
    StateNotifierProvider<AnalysisController, AnalysisProgress>((ref) {
      return AnalysisController(ref);
    });
