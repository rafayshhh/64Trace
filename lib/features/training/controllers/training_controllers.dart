import 'dart:async';

import 'package:dartchess_webok/dartchess_webok.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../accounts/account_controller.dart';
import '../../analysis/controllers/analysis_controller.dart';
import '../../analysis/services/chess_engine.dart';
import '../../imports/import_controller.dart';
import '../models/training_enums.dart';
import '../models/training_position.dart';
import '../models/training_records.dart';
import '../repositories/training_repository.dart';
import '../services/mistake_library_service.dart';
import '../services/review_scheduler.dart';
import '../services/training_answer_evaluator.dart';
import '../services/training_position_extractor.dart';

final trainingRepositoryProvider = Provider<TrainingRepository>((ref) {
  return TrainingRepository(storage: ref.watch(localStorageProvider));
});

final trainingPositionExtractorProvider = Provider<TrainingPositionExtractor>(
  (ref) => const TrainingPositionExtractor(),
);

final mistakeLibraryServiceProvider = Provider<MistakeLibraryService>(
  (ref) => const MistakeLibraryService(),
);

final reviewSchedulerProvider = Provider<ReviewScheduler>((ref) {
  return ReviewScheduler(
    libraryService: ref.watch(mistakeLibraryServiceProvider),
  );
});

final trainingAnswerEvaluatorProvider = Provider<TrainingAnswerEvaluator>(
  (ref) => const TrainingAnswerEvaluator(),
);

/// Overridable engine provider for optional live evaluation of uncached training moves.
final trainingLiveEngineProvider = Provider<ChessEngineService?>((ref) {
  return ref.watch(chessEngineProvider);
});

/// Bumped whenever persisted training sessions, attempts, reviews, or preferences mutate.
final trainingDataVersionProvider = StateProvider<int>((ref) => 0);

final trainingPreferencesProvider = Provider<TrainingPreferences>((ref) {
  ref.watch(localDataRevisionProvider);
  ref.watch(trainingDataVersionProvider);
  return ref.watch(trainingRepositoryProvider).getPreferences();
});

final trainingSessionsProvider = Provider<List<TrainingSessionRecord>>((ref) {
  ref.watch(localDataRevisionProvider);
  ref.watch(trainingDataVersionProvider);
  return ref.watch(trainingRepositoryProvider).getAllSessions();
});

final trainingAttemptsProvider = Provider<List<TrainingAttempt>>((ref) {
  ref.watch(localDataRevisionProvider);
  ref.watch(trainingDataVersionProvider);
  return ref.watch(trainingRepositoryProvider).getAllAttempts();
});

final trainingReviewMapProvider = Provider<Map<String, PositionReviewRecord>>((
  ref,
) {
  ref.watch(localDataRevisionProvider);
  ref.watch(trainingDataVersionProvider);
  return ref.watch(trainingRepositoryProvider).getReviewMap();
});

/// All validated training positions extracted from locally analyzed games.
final trainingPositionsProvider = Provider<List<TrainingPosition>>((ref) {
  final games = ref.watch(gamesListProvider);
  ref.watch(
    analysisControllerProvider.select(
      (s) => (s.status, s.analysis?.analysisId),
    ),
  );
  ref.watch(trainingDataVersionProvider);

  final analysisRepo = ref.watch(analysisRepositoryProvider);
  final extractor = ref.watch(trainingPositionExtractorProvider);
  return extractor.extractPositions(
    games: games,
    analysisLookup: analysisRepo.getAnalysis,
  );
});

final trainingDashboardMetricsProvider = Provider<TrainingDashboardMetrics>((
  ref,
) {
  final games = ref.watch(gamesListProvider);
  final positions = ref.watch(trainingPositionsProvider);
  final sessions = ref.watch(trainingSessionsProvider);
  final attempts = ref.watch(trainingAttemptsProvider);
  final reviews = ref.watch(trainingReviewMapProvider);
  final analysisRepo = ref.watch(analysisRepositoryProvider);
  final extractor = ref.watch(trainingPositionExtractorProvider);

  return extractor.computeMetrics(
    games: games,
    analysisLookup: analysisRepo.getAnalysis,
    positions: positions,
    sessions: sessions,
    attempts: attempts,
    reviewByPositionId: reviews,
  );
});

final mistakeFilterProvider = StateProvider<MistakeFilterCriteria>(
  (ref) => const MistakeFilterCriteria(),
);

final filteredMistakesProvider = Provider<List<TrainingPosition>>((ref) {
  final positions = ref.watch(trainingPositionsProvider);
  final filter = ref.watch(mistakeFilterProvider);
  final library = ref.watch(mistakeLibraryServiceProvider);
  return library.filterAndSort(positions, filter);
});

@immutable
class TrainingSessionState {
  const TrainingSessionState({
    this.sessionId = '',
    this.mode = TrainingMode.mixedPractice,
    this.queue = const [],
    this.currentIndex = 0,
    this.selectedSquare,
    this.isEvaluating = false,
    this.feedback,
    this.revealedSolution = false,
    this.resolvedPositionIds = const {},
    this.sessionAttempts = const [],
    this.completedRecord,
    this.statusMessage,
  });

  final String sessionId;
  final TrainingMode mode;
  final List<TrainingPosition> queue;
  final int currentIndex;
  final Square? selectedSquare;
  final bool isEvaluating;
  final TrainingFeedback? feedback;
  final bool revealedSolution;
  final Set<String> resolvedPositionIds;
  final List<TrainingAttempt> sessionAttempts;
  final TrainingSessionRecord? completedRecord;
  final String? statusMessage;

  bool get hasQueue => queue.isNotEmpty;
  bool get isCompleted => completedRecord != null;

  TrainingPosition? get currentPosition =>
      (currentIndex >= 0 && currentIndex < queue.length)
      ? queue[currentIndex]
      : null;

  bool get isCurrentResolved {
    final pos = currentPosition;
    return pos != null && resolvedPositionIds.contains(pos.positionId);
  }

  String get displayedFen {
    final pos = currentPosition;
    if (pos == null) {
      return 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
    }
    return pos.fen;
  }

  TrainingSessionState copyWith({
    String? sessionId,
    TrainingMode? mode,
    List<TrainingPosition>? queue,
    int? currentIndex,
    Square? selectedSquare,
    bool clearSelectedSquare = false,
    bool? isEvaluating,
    TrainingFeedback? feedback,
    bool clearFeedback = false,
    bool? revealedSolution,
    Set<String>? resolvedPositionIds,
    List<TrainingAttempt>? sessionAttempts,
    TrainingSessionRecord? completedRecord,
    bool clearCompletedRecord = false,
    String? statusMessage,
    bool clearStatusMessage = false,
  }) {
    return TrainingSessionState(
      sessionId: sessionId ?? this.sessionId,
      mode: mode ?? this.mode,
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      selectedSquare: clearSelectedSquare
          ? null
          : (selectedSquare ?? this.selectedSquare),
      isEvaluating: isEvaluating ?? this.isEvaluating,
      feedback: clearFeedback ? null : (feedback ?? this.feedback),
      revealedSolution: revealedSolution ?? this.revealedSolution,
      resolvedPositionIds: resolvedPositionIds ?? this.resolvedPositionIds,
      sessionAttempts: sessionAttempts ?? this.sessionAttempts,
      completedRecord: clearCompletedRecord
          ? null
          : (completedRecord ?? this.completedRecord),
      statusMessage: clearStatusMessage
          ? null
          : (statusMessage ?? this.statusMessage),
    );
  }
}

class TrainingSessionController extends StateNotifier<TrainingSessionState> {
  TrainingSessionController(this._ref) : super(const TrainingSessionState());

  final Ref _ref;
  DateTime? _sessionStartedAtUtc;
  DateTime? _positionStartedAtUtc;
  int _sessionCounter = 0;

  void startSession({
    required TrainingMode mode,
    MistakeFilterCriteria? customFilter,
    int? limit,
    bool? ignoreSchedule,
    List<TrainingPosition>? explicitPositions,
  }) {
    final prefs = _ref.read(trainingPreferencesProvider);
    final allPositions = _ref.read(trainingPositionsProvider);
    final reviews = _ref.read(trainingReviewMapProvider);
    final scheduler = _ref.read(reviewSchedulerProvider);

    final selected = explicitPositions != null && explicitPositions.isNotEmpty
        ? List<TrainingPosition>.of(explicitPositions)
        : scheduler.selectPositions(
            allPositions: allPositions,
            mode: mode,
            reviewByPositionId: reviews,
            limit: limit ?? prefs.sessionLength,
            ignoreSchedule: ignoreSchedule ?? prefs.ignoreScheduleForPractice,
            customFilter: customFilter,
          );

    final nowUtc = DateTime.now().toUtc();
    _sessionCounter++;
    _sessionStartedAtUtc = nowUtc;
    _positionStartedAtUtc = nowUtc;

    state = TrainingSessionState(
      sessionId:
          'live_${nowUtc.millisecondsSinceEpoch}_${mode.name}_$_sessionCounter',
      mode: mode,
      queue: selected,
      currentIndex: 0,
      statusMessage: selected.isEmpty
          ? 'No eligible positions match this training mode yet.'
          : null,
    );
  }

  Future<void> updatePreferences(TrainingPreferences prefs) async {
    await _ref.read(trainingRepositoryProvider).savePreferences(prefs);
    _ref.read(trainingDataVersionProvider.notifier).state++;
  }

  void selectSquare(Square? sq) {
    if (state.isEvaluating ||
        state.isCompleted ||
        state.revealedSolution ||
        (state.feedback != null && state.feedback!.outcome.isPass)) {
      return;
    }
    final current = state.currentPosition;
    if (current == null || sq == null || state.selectedSquare == sq) {
      state = state.copyWith(clearSelectedSquare: true);
      return;
    }

    try {
      final pos = Position.setupPosition(
        Rule.chess,
        Setup.parseFen(current.fen),
      );
      final piece = pos.board.pieceAt(sq);
      if (piece == null || piece.color != pos.turn) {
        state = state.copyWith(clearSelectedSquare: true);
        return;
      }
      state = state.copyWith(selectedSquare: sq);
    } catch (_) {
      state = state.copyWith(clearSelectedSquare: true);
    }
  }

  Future<void> submitCandidateMove(NormalMove move) async {
    final posModel = state.currentPosition;
    if (posModel == null || state.isEvaluating || state.isCompleted) return;

    state = state.copyWith(
      isEvaluating: true,
      clearSelectedSquare: true,
      clearStatusMessage: true,
    );

    try {
      final prefs = _ref.read(trainingPreferencesProvider);
      final evaluator = _ref.read(trainingAnswerEvaluatorProvider);
      final liveEngine = _ref.read(trainingLiveEngineProvider);

      final feedback = await evaluator.evaluateCandidateMove(
        position: posModel,
        candidateMove: move,
        acceptableCpTolerance: prefs.acceptableCpTolerance,
        liveEngine: liveEngine,
      );

      await _recordResolutionIfNeeded(
        posModel: posModel,
        outcome: feedback.outcome,
        moveUci: feedback.attemptedMoveUci,
        moveSan: feedback.attemptedMoveSan,
      );

      state = state.copyWith(
        isEvaluating: false,
        feedback: feedback,
        revealedSolution: feedback.outcome.isPass,
      );
    } catch (e) {
      state = state.copyWith(
        isEvaluating: false,
        statusMessage: 'Unable to evaluate move: $e',
      );
    }
  }

  Future<void> revealSolution() async {
    final posModel = state.currentPosition;
    if (posModel == null || state.isEvaluating || state.isCompleted) return;

    final evaluator = _ref.read(trainingAnswerEvaluatorProvider);
    final feedback = evaluator.buildRevealFeedback(posModel);

    await _recordResolutionIfNeeded(
      posModel: posModel,
      outcome: TrainingOutcome.incorrect,
      moveUci: '',
      moveSan: 'Revealed',
    );

    state = state.copyWith(
      feedback: feedback,
      revealedSolution: true,
      clearSelectedSquare: true,
    );
  }

  void retryCurrentPosition() {
    if (state.isEvaluating || state.isCompleted) return;
    _positionStartedAtUtc = DateTime.now().toUtc();
    state = state.copyWith(
      clearFeedback: true,
      revealedSolution: false,
      clearSelectedSquare: true,
    );
  }

  Future<void> nextPosition() async {
    if (!state.hasQueue || state.isEvaluating || state.isCompleted) return;

    if (state.currentIndex + 1 < state.queue.length) {
      _positionStartedAtUtc = DateTime.now().toUtc();
      state = state.copyWith(
        currentIndex: state.currentIndex + 1,
        clearSelectedSquare: true,
        clearFeedback: true,
        revealedSolution: false,
        clearStatusMessage: true,
      );
      return;
    }

    await finishSession();
  }

  Future<void> finishSession() async {
    if (!state.hasQueue || state.isCompleted) return;
    final completedAt = DateTime.now().toUtc();
    final elapsedMs = _sessionStartedAtUtc == null
        ? 0
        : completedAt.difference(_sessionStartedAtUtc!).inMilliseconds;

    var correct = 0;
    var alternative = 0;
    var incorrect = 0;
    for (final attempt in state.sessionAttempts) {
      switch (attempt.outcome) {
        case TrainingOutcome.correct:
          correct++;
        case TrainingOutcome.acceptableAlternative:
          alternative++;
        case TrainingOutcome.incorrect:
          incorrect++;
      }
    }

    final record = TrainingSessionRecord(
      mode: state.mode,
      positionIds: state.queue.map((p) => p.positionId).toList(),
      positionsAttempted: state.sessionAttempts.length,
      correctAttempts: correct,
      alternativeAttempts: alternative,
      incorrectAttempts: incorrect,
      totalTimeSpentMs: elapsedMs > 0 ? elapsedMs : 1,
      completedAtUtc: completedAt,
    );

    await _ref.read(trainingRepositoryProvider).saveSession(record);
    _ref.read(trainingDataVersionProvider.notifier).state++;
    state = state.copyWith(completedRecord: record);
  }

  Future<void> _recordResolutionIfNeeded({
    required TrainingPosition posModel,
    required TrainingOutcome outcome,
    required String moveUci,
    required String moveSan,
  }) async {
    if (state.resolvedPositionIds.contains(posModel.positionId)) return;

    final nowUtc = DateTime.now().toUtc();
    final timeSpentMs = _positionStartedAtUtc == null
        ? 0
        : nowUtc
              .difference(_positionStartedAtUtc!)
              .inMilliseconds
              .clamp(0, 3600000);

    final attempt = TrainingAttempt(
      sessionId: state.sessionId,
      positionId: posModel.positionId,
      gameId: posModel.gameId,
      mode: state.mode,
      classification: posModel.classification,
      outcome: outcome,
      attemptedMoveUci: moveUci,
      attemptedMoveSan: moveSan,
      timeSpentMs: timeSpentMs,
      attemptedAtUtc: nowUtc,
    );

    final repo = _ref.read(trainingRepositoryProvider);
    final scheduler = _ref.read(reviewSchedulerProvider);
    final prevReview = repo.getReview(posModel.positionId);
    final updatedReview = scheduler.updateReviewRecord(
      previous: prevReview,
      position: posModel,
      outcome: outcome,
      attemptedAtUtc: nowUtc,
    );

    await repo.saveAttempt(attempt);
    await repo.saveReviewRecord(updatedReview);
    _ref.read(trainingDataVersionProvider.notifier).state++;

    state = state.copyWith(
      resolvedPositionIds: {...state.resolvedPositionIds, posModel.positionId},
      sessionAttempts: [...state.sessionAttempts, attempt],
    );
  }
}

final trainingSessionControllerProvider =
    StateNotifierProvider<TrainingSessionController, TrainingSessionState>((
      ref,
    ) {
      return TrainingSessionController(ref);
    });
