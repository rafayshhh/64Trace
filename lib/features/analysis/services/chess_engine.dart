import '../models/engine_analysis_progress.dart';
import '../models/engine_configuration.dart';
import '../models/engine_evaluation.dart';
import '../models/position_evaluation.dart';

/// Lifecycle states for a local UCI chess engine instance.
enum EngineStatus {
  uninitialized,
  initializing,
  ready,
  analyzing,
  disposed,
  error,
}

/// Platform-agnostic interface for a local UCI chess engine (e.g. Stockfish).
abstract class ChessEngineService {
  String get engineName;
  String get engineVersion;
  EngineStatus get status;
  Stream<EngineStatus> get statusStream;

  /// Broadcast stream of real-time search progress while evaluating a position.
  Stream<EngineAnalysisProgress> get progressStream;

  /// Returns whether a local engine runtime is available on the current platform.
  Future<bool> isAvailable();

  /// Starts the engine and completes the `uci` / `isready` handshake.
  Future<void> initialize();

  /// Sends a raw UCI command line to an initialized engine.
  Future<void> sendCommand(String command);

  /// Resets engine search tables via `ucinewgame` and synchronizes with `isready`.
  Future<void> newGame();

  /// Validates [fen] and stages the board state in the engine via `position fen`.
  Future<void> setPosition(String fen);

  /// Evaluates [fen] using [config] and returns a rich [EngineEvaluation] snapshot.
  Future<EngineEvaluation> evaluatePosition(
    String fen,
    EngineConfiguration config,
  );

  /// Evaluates [fen] using [config] and returns a normalized [PositionEvaluation].
  Future<PositionEvaluation> analyzePosition(
    String fen,
    EngineConfiguration config,
  );

  /// Cancels any active search safely via UCI `stop` and synchronizes engine state.
  Future<void> stop();

  /// Shuts down the engine cleanly (`quit`) and releases native/worker resources.
  Future<void> dispose();
}

/// Backwards-compatible alias for existing pipeline and provider callers.
typedef ChessEngine = ChessEngineService;
