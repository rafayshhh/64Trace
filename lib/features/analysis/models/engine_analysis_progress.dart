import 'engine_evaluation.dart';

/// Lifecycle status of an active or finished single-position engine search.
enum EngineSearchStatus { idle, searching, completed, cancelled, error }

/// Real-time progress snapshot emitted while the chess engine evaluates a position.
class EngineAnalysisProgress {
  const EngineAnalysisProgress({
    required this.currentDepth,
    required this.completionStatus,
    this.currentEvaluation,
    this.currentPrincipalVariation = const [],
    this.nodesSearched = 0,
  });

  /// Deepest ply depth reached so far.
  final int currentDepth;

  /// Latest intermediate or final evaluation snapshot (White-positive).
  final EngineEvaluation? currentEvaluation;

  /// Principal variation UCI moves for the highest-ranked line so far.
  final List<String> currentPrincipalVariation;

  /// Total nodes searched so far.
  final int nodesSearched;

  /// Search completion state.
  final EngineSearchStatus completionStatus;
}
