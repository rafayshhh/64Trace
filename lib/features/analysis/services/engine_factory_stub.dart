import '../../../core/errors/app_failure.dart';
import '../models/engine_configuration.dart';
import '../models/position_evaluation.dart';
import 'chess_engine.dart';

ChessEngine createEngine() => _UnsupportedChessEngine();

class _UnsupportedChessEngine implements ChessEngine {
  @override
  String get engineName => 'Unsupported';

  @override
  String get engineVersion => '0';

  @override
  EngineStatus get status => EngineStatus.error;

  @override
  Stream<EngineStatus> get statusStream => const Stream.empty();

  @override
  Future<void> initialize() async {
    throw const EngineFailure(
      'No local Stockfish engine is available on this platform.',
    );
  }

  @override
  Future<PositionEvaluation> analyzePosition(
    String fen,
    EngineConfiguration config,
  ) async {
    throw const EngineFailure(
      'No local Stockfish engine is available on this platform.',
    );
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}
