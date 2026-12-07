import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/core/errors/app_failure.dart';
import 'package:trace64/data/models/chess_game.dart';
import 'package:trace64/data/models/game_player.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/features/analysis/models/analysis_progress.dart';
import 'package:trace64/features/analysis/models/engine_configuration.dart';
import 'package:trace64/features/analysis/models/move_classification.dart';
import 'package:trace64/features/analysis/models/position_evaluation.dart';
import 'package:trace64/features/analysis/services/chess_engine.dart';
import 'package:trace64/features/analysis/services/game_analysis_pipeline.dart';

class _MockChessEngine implements ChessEngine {
  _MockChessEngine({required this.onAnalyze, this.failInit = false});

  final Future<PositionEvaluation> Function(String fen, int callIndex)
  onAnalyze;
  final bool failInit;

  EngineStatus _status = EngineStatus.uninitialized;
  final _statusCtrl = StreamController<EngineStatus>.broadcast();
  int _calls = 0;
  bool stopped = false;

  @override
  String get engineName => 'MockStockfish';

  @override
  String get engineVersion => '19-test';

  @override
  EngineStatus get status => _status;

  @override
  Stream<EngineStatus> get statusStream => _statusCtrl.stream;

  @override
  Future<void> initialize() async {
    if (failInit) {
      _status = EngineStatus.error;
      throw const EngineFailure('Mock init failure');
    }
    _status = EngineStatus.ready;
  }

  @override
  Future<PositionEvaluation> analyzePosition(
    String fen,
    EngineConfiguration config,
  ) {
    return onAnalyze(fen, _calls++);
  }

  @override
  Future<void> stop() async {
    stopped = true;
  }

  @override
  Future<void> dispose() async {
    _status = EngineStatus.disposed;
    await _statusCtrl.close();
  }
}

void main() {
  const pipeline = GameAnalysisPipeline();

  final foolsMateGame = ChessGame(
    id: 'chessCom:fools',
    platform: ChessPlatform.chessCom,
    white: const GamePlayer(username: 'White'),
    black: const GamePlayer(username: 'Black'),
    result: GameResult.blackWin,
    pgn: '1. f3 e5 2. g4 Qh4# 0-1',
    importedAtUtc: DateTime.utc(2026, 12, 7),
  );

  test('analyzes full game, skips engine on terminal mate, and computes ACPL', () async {
    // 4 plies => 4 non-terminal positions (5th position is terminal checkmate)
    final mockEvals = [
      const PositionEvaluation(whiteCp: 20, bestMoveUci: 'e2e4'),
      const PositionEvaluation(whiteCp: -40, bestMoveUci: 'e7e5'),
      const PositionEvaluation(whiteCp: -50, bestMoveUci: 'd2d4'),
      const PositionEvaluation(whiteMateIn: -1, bestMoveUci: 'd8h4'),
    ];
    final engine = _MockChessEngine(
      onAnalyze: (fen, idx) async => mockEvals[idx],
    );
    final progressEvents = <AnalysisProgress>[];

    final analysis = await pipeline.analyzeGame(
      game: foolsMateGame,
      engine: engine,
      configuration: const EngineConfiguration(depth: 10),
      isCancelled: () => false,
      onProgress: progressEvents.add,
    );

    expect(analysis.moves, hasLength(4));
    expect(analysis.engineName, 'MockStockfish');
    expect(analysis.moves[3].isCheckmate, isTrue);
    expect(analysis.moves[3].classification, MoveClassification.best);
    expect(analysis.moves[2].classification, MoveClassification.blunder);
    expect(analysis.whiteAvgCpLoss, isNotNull);
    expect(analysis.blackAvgCpLoss, equals(0.0));
    expect(
      progressEvents.any((p) => p.status == AnalysisStatus.analyzing),
      isTrue,
    );
  });

  test(
    'propagates cancellation cleanly without returning partial result',
    () async {
      var cancelled = false;
      final engine = _MockChessEngine(
        onAnalyze: (fen, idx) async {
          if (idx == 1) cancelled = true;
          return const PositionEvaluation(whiteCp: 0);
        },
      );

      await expectLater(
        pipeline.analyzeGame(
          game: foolsMateGame,
          engine: engine,
          configuration: const EngineConfiguration(),
          isCancelled: () => cancelled,
          onProgress: (_) {},
        ),
        throwsA(isA<AnalysisCancelledFailure>()),
      );
      expect(engine.stopped, isTrue);
    },
  );

  test('propagates EngineFailure when engine fails to initialize', () async {
    final engine = _MockChessEngine(
      failInit: true,
      onAnalyze: (_, _) async => const PositionEvaluation(whiteCp: 0),
    );

    await expectLater(
      pipeline.analyzeGame(
        game: foolsMateGame,
        engine: engine,
        configuration: const EngineConfiguration(),
        isCancelled: () => false,
        onProgress: (_) {},
      ),
      throwsA(isA<EngineFailure>()),
    );
  });
}
