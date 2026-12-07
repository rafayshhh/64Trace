import 'engine_evaluation.dart';
import 'game_analysis.dart';

/// Lifecycle states for a full-game or position-sequence analysis run.
enum AnalysisStatus {
  idle,
  initializingEngine,
  analyzing,
  paused,
  completed,
  cancelled,
  error,
}

/// Real-time progress snapshot for whole-game PGN replay & engine evaluation.
class AnalysisProgress {
  const AnalysisProgress({
    this.status = AnalysisStatus.idle,
    this.gameId,
    this.currentPly = 0,
    this.totalPlies = 0,
    this.totalPositions = 0,
    this.completedPositions = 0,
    this.currentMoveNumber = 0,
    this.currentDepth = 0,
    this.currentEvaluation,
    this.estimatedRemainingTime,
    this.currentMoveLabel,
    this.errorMessage,
    this.analysis,
  });

  final AnalysisStatus status;
  final String? gameId;
  final int currentPly;
  final int totalPlies;

  /// Total positions to evaluate (`totalHalfMoves + 1` including initial position).
  final int totalPositions;

  /// Number of positions whose evaluation has completed so far.
  final int completedPositions;

  /// Current full-move number under evaluation.
  final int currentMoveNumber;

  /// Latest reported search depth from the active engine search.
  final int currentDepth;

  /// Latest intermediate or completed White-positive engine evaluation.
  final EngineEvaluation? currentEvaluation;

  /// Rolling estimate of remaining analysis duration once >= 1 position completes.
  final Duration? estimatedRemainingTime;

  final String? currentMoveLabel;
  final String? errorMessage;
  final GameAnalysis? analysis;

  bool get isRunning =>
      status == AnalysisStatus.initializingEngine ||
      status == AnalysisStatus.analyzing;

  bool get isPaused => status == AnalysisStatus.paused;

  /// Normalized completion fraction in `[0.0, 1.0]`.
  double get fraction {
    if (status == AnalysisStatus.completed &&
        (totalPositions > 0 || totalPlies > 0)) {
      return 1.0;
    }
    if (totalPositions > 0) {
      return (completedPositions / totalPositions).clamp(0.0, 1.0);
    }
    if (totalPlies > 0) {
      return (currentPly / totalPlies).clamp(0.0, 1.0);
    }
    return 0.0;
  }

  /// Completion percentage in `[0.0, 100.0]`.
  double get percentageCompleted => fraction * 100.0;

  AnalysisProgress copyWith({
    AnalysisStatus? status,
    String? gameId,
    int? currentPly,
    int? totalPlies,
    int? totalPositions,
    int? completedPositions,
    int? currentMoveNumber,
    int? currentDepth,
    EngineEvaluation? currentEvaluation,
    bool clearCurrentEvaluation = false,
    Duration? estimatedRemainingTime,
    bool clearEstimatedRemainingTime = false,
    String? currentMoveLabel,
    bool clearMoveLabel = false,
    String? errorMessage,
    bool clearError = false,
    GameAnalysis? analysis,
    bool clearAnalysis = false,
  }) {
    return AnalysisProgress(
      status: status ?? this.status,
      gameId: gameId ?? this.gameId,
      currentPly: currentPly ?? this.currentPly,
      totalPlies: totalPlies ?? this.totalPlies,
      totalPositions: totalPositions ?? this.totalPositions,
      completedPositions: completedPositions ?? this.completedPositions,
      currentMoveNumber: currentMoveNumber ?? this.currentMoveNumber,
      currentDepth: currentDepth ?? this.currentDepth,
      currentEvaluation: clearCurrentEvaluation
          ? null
          : (currentEvaluation ?? this.currentEvaluation),
      estimatedRemainingTime: clearEstimatedRemainingTime
          ? null
          : (estimatedRemainingTime ?? this.estimatedRemainingTime),
      currentMoveLabel: clearMoveLabel
          ? null
          : (currentMoveLabel ?? this.currentMoveLabel),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      analysis: clearAnalysis ? null : (analysis ?? this.analysis),
    );
  }
}
