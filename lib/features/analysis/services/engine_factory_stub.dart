import '../exceptions/engine_exceptions.dart';
import '../models/engine_analysis_progress.dart';
import '../models/engine_configuration.dart';
import '../models/engine_evaluation.dart';
import '../models/position_evaluation.dart';
import 'chess_engine.dart';

ChessEngineService createEngine() => _UnsupportedChessEngine();

class _UnsupportedChessEngine implements ChessEngineService {
  static const _unavailableMessage =
      'No local Stockfish engine is available on this platform.';

  @override
  String get engineName => 'Unsupported';

  @override
  String get engineVersion => '0';

  @override
  EngineStatus get status => EngineStatus.error;

  @override
  Stream<EngineStatus> get statusStream => const Stream.empty();

  @override
  Stream<EngineAnalysisProgress> get progressStream => const Stream.empty();

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<void> initialize() async {
    throw const EngineUnavailableException(_unavailableMessage);
  }

  @override
  Future<void> sendCommand(String command) async {
    throw const EngineUnavailableException(_unavailableMessage);
  }

  @override
  Future<void> newGame() async {
    throw const EngineUnavailableException(_unavailableMessage);
  }

  @override
  Future<void> setPosition(String fen) async {
    throw const EngineUnavailableException(_unavailableMessage);
  }

  @override
  Future<EngineEvaluation> evaluatePosition(
    String fen,
    EngineConfiguration config,
  ) async {
    throw const EngineUnavailableException(_unavailableMessage);
  }

  @override
  Future<PositionEvaluation> analyzePosition(
    String fen,
    EngineConfiguration config,
  ) async {
    throw const EngineUnavailableException(_unavailableMessage);
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}
