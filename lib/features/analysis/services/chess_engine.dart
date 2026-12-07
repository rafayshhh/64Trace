import '../models/engine_configuration.dart';
import '../models/position_evaluation.dart';

enum EngineStatus {
  uninitialized,
  initializing,
  ready,
  analyzing,
  disposed,
  error,
}

/// Platform-agnostic interface for a local UCI chess engine (e.g. Stockfish).
abstract class ChessEngine {
  String get engineName;
  String get engineVersion;
  EngineStatus get status;
  Stream<EngineStatus> get statusStream;

  Future<void> initialize();

  Future<PositionEvaluation> analyzePosition(
    String fen,
    EngineConfiguration config,
  );

  Future<void> stop();

  Future<void> dispose();
}
