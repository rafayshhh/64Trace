import 'game_analysis.dart';

enum AnalysisStatus {
  idle,
  initializingEngine,
  analyzing,
  completed,
  cancelled,
  error,
}

class AnalysisProgress {
  const AnalysisProgress({
    this.status = AnalysisStatus.idle,
    this.gameId,
    this.currentPly = 0,
    this.totalPlies = 0,
    this.currentMoveLabel,
    this.errorMessage,
    this.analysis,
  });

  final AnalysisStatus status;
  final String? gameId;
  final int currentPly;
  final int totalPlies;
  final String? currentMoveLabel;
  final String? errorMessage;
  final GameAnalysis? analysis;

  bool get isRunning =>
      status == AnalysisStatus.initializingEngine ||
      status == AnalysisStatus.analyzing;

  double get fraction =>
      totalPlies > 0 ? (currentPly / totalPlies).clamp(0.0, 1.0) : 0.0;

  AnalysisProgress copyWith({
    AnalysisStatus? status,
    String? gameId,
    int? currentPly,
    int? totalPlies,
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
      currentMoveLabel: clearMoveLabel
          ? null
          : (currentMoveLabel ?? this.currentMoveLabel),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      analysis: clearAnalysis ? null : (analysis ?? this.analysis),
    );
  }
}
