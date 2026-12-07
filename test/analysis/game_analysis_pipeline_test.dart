import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/core/errors/app_failure.dart';
import 'package:trace64/data/models/chess_game.dart';
import 'package:trace64/data/models/game_player.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/features/analysis/exceptions/engine_exceptions.dart';
import 'package:trace64/features/analysis/models/analysis_progress.dart';
import 'package:trace64/features/analysis/models/engine_analysis_progress.dart';
import 'package:trace64/features/analysis/models/engine_configuration.dart';
import 'package:trace64/features/analysis/models/engine_evaluation.dart';
import 'package:trace64/features/analysis/models/move_classification.dart';
import 'package:trace64/features/analysis/models/position_analysis_result.dart';
import 'package:trace64/features/analysis/models/position_evaluation.dart';
import 'package:trace64/features/analysis/services/chess_engine.dart';
import 'package:trace64/features/analysis/services/game_analysis_pipeline.dart';
import 'package:trace64/features/analysis/services/pgn_replay_service.dart';
import 'package:trace64/features/analysis/services/uci_protocol_driver.dart';

class _MockChessEngine implements ChessEngineService {
  _MockChessEngine({required this.onAnalyze, this.failInit = false});

  final Future<PositionEvaluation> Function(String fen, int callIndex)
  onAnalyze;
  final bool failInit;

  EngineStatus _status = EngineStatus.uninitialized;
  final _statusCtrl = StreamController<EngineStatus>.broadcast();
  final _progressCtrl = StreamController<EngineAnalysisProgress>.broadcast();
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
  Stream<EngineAnalysisProgress> get progressStream => _progressCtrl.stream;

  @override
  Future<bool> isAvailable() async => !failInit;

  @override
  Future<void> initialize() async {
    if (failInit) {
      _status = EngineStatus.error;
      throw const EngineFailure('Mock init failure');
    }
    _status = EngineStatus.ready;
  }

  @override
  Future<void> sendCommand(String command) async {}

  @override
  Future<void> newGame() async {}

  @override
  Future<void> setPosition(String fen) async {}

  @override
  Future<EngineEvaluation> evaluatePosition(
    String fen,
    EngineConfiguration config,
  ) async {
    final posEval = await analyzePosition(fen, config);
    final isBlack = fen.split(RegExp(r'\s+')).elementAtOrNull(1) == 'b';
    return EngineEvaluation.fromPositionEvaluation(
      fen: fen,
      sideToMove: isBlack ? PlayerColor.black : PlayerColor.white,
      evaluation: posEval,
    );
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
    await _progressCtrl.close();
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
    expect(analysis.analysisId, startsWith('${foolsMateGame.id}:'));
    expect(analysis.engineName, 'MockStockfish');
    expect(analysis.moves[3].isCheckmate, isTrue);
    expect(analysis.moves[3].classification, MoveClassification.best);
    expect(analysis.moves[2].classification, MoveClassification.blunder);
    expect(analysis.moves[2].explanation, contains('forced checkmate'));
    expect(analysis.whiteAvgCpLoss, isNotNull);
    expect(analysis.blackAvgCpLoss, equals(0.0));
    expect(analysis.whiteAccuracy, isNotNull);
    expect(analysis.blackAccuracy, equals(100.0));
    expect(analysis.insights?.totalMovesAnalyzed, 4);
    expect(analysis.insights?.blunders, 1);
    expect(analysis.criticalMoments, isNotEmpty);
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

  group('Phase 2 position-sequence pipeline', () {
    const replayService = PgnReplayService();

    test('evaluates initial and non-terminal positions with indexed association, ETA, and depth progress', () async {
      final seq = replayService.replayPgn('1. e4 e5 2. Nf3 *', gameId: 'open');
      final progressEvents = <AnalysisProgress>[];
      EngineConfiguration? observedConfig;

      late _MockChessEngine engine;
      engine = _MockChessEngine(
        onAnalyze: (fen, idx) async {
          engine._progressCtrl.add(
            EngineAnalysisProgress(
              currentDepth: 6,
              currentEvaluation: EngineEvaluation(
                fen: fen,
                sideToMove: PlayerColor.white,
                depth: 6,
                analyzedAtUtc: DateTime.now().toUtc(),
                centipawnScore: 10 + idx,
              ),
              completionStatus: EngineSearchStatus.searching,
            ),
          );
          await Future<void>.delayed(const Duration(milliseconds: 5));
          return PositionEvaluation(
            whiteCp: idx == 2 ? null : 15 + idx,
            whiteMateIn: idx == 2 ? -3 : null,
            depth: 14,
            bestMoveUci: 'e2e4',
          );
        },
      );

      final customConfig = const EngineConfiguration(
        depth: 14,
        movetimeMs: 900,
        multiPv: 2,
      );

      // Capture exact config passed through evaluatePosition.
      final recordingEngine = _ConfigCapturingEngine(
        delegate: engine,
        onConfig: (c) => observedConfig = c,
      );

      final result = await pipeline.analyzePositionSequence(
        sequence: seq,
        engine: recordingEngine,
        configuration: customConfig,
        onProgress: progressEvents.add,
      );

      expect(observedConfig, customConfig);
      expect(result.entries, hasLength(4));
      expect(result.isComplete, isTrue);
      for (var i = 0; i < seq.positions.length; i++) {
        expect(result.entries[i].position.positionIndex, i);
        expect(result.entries[i].evaluation.fen, seq.positions[i].fen);
      }

      // Initial position (0) was analyzed.
      expect(result.entryForPosition(0)!.position.isInitial, isTrue);
      expect(result.entryForPosition(0)!.evaluation.centipawnScore, 15);
      // Mate score preserved strictly separately from centipawnScore.
      expect(result.entryForPosition(2)!.evaluation.mateScore, -3);
      expect(result.entryForPosition(2)!.evaluation.centipawnScore, isNull);

      expect(
        progressEvents.any((p) => p.currentDepth == 6 && p.totalPositions == 4),
        isTrue,
      );
      expect(
        progressEvents.any((p) => p.estimatedRemainingTime != null),
        isTrue,
      );
      expect(progressEvents.last.completedPositions, 4);
      expect(progressEvents.last.percentageCompleted, 100.0);
    });

    test(
      'rejects mismatched FEN responses instead of misaligning positions',
      () async {
        final seq = replayService.replayPgn('1. e4 e5 *', gameId: 'mismatch');
        final badEngine = _StaticEvaluationEngine(
          returningFen: '4k3/8/8/8/8/8/8/4K3 w - - 0 1',
        );

        await expectLater(
          pipeline.analyzePositionSequence(
            sequence: seq,
            engine: badEngine,
            configuration: const EngineConfiguration(),
          ),
          throwsA(isA<EngineException>()),
        );
      },
    );

    test(
      'enforces maxTotalDurationMs budget with EngineTimeoutException',
      () async {
        final seq = replayService.replayPgn(
          '1. e4 e5 2. Nf3 Nc6 3. Bb5 *',
          gameId: 'budget',
        );
        final slowEngine = _MockChessEngine(
          onAnalyze: (_, _) async {
            await Future<void>.delayed(const Duration(milliseconds: 25));
            return const PositionEvaluation(whiteCp: 0, depth: 8);
          },
        );

        await expectLater(
          pipeline.analyzePositionSequence(
            sequence: seq,
            engine: slowEngine,
            configuration: const EngineConfiguration(
              depth: 8,
              maxTotalDurationMs: 20,
            ),
          ),
          throwsA(isA<EngineTimeoutException>()),
        );
        expect(slowEngine.stopped, isTrue);
      },
    );

    test('supports pause checkpointing and resuming remaining positions only', () async {
      final seq = replayService.replayPgn('1. e4 e5 2. Nf3 *', gameId: 'pause');
      var paused = false;
      AnalysisCheckpoint? savedCheckpoint;
      final queriedFens = <String>[];

      final engine = _MockChessEngine(
        onAnalyze: (fen, idx) async {
          queriedFens.add(fen);
          if (queriedFens.length == 2) paused = true;
          return PositionEvaluation(whiteCp: 20 + idx, depth: 10);
        },
      );

      await expectLater(
        pipeline.analyzePositionSequence(
          sequence: seq,
          engine: engine,
          configuration: const EngineConfiguration(depth: 10),
          isPaused: () => paused,
          onCheckpoint: (cp) => savedCheckpoint = cp,
        ),
        throwsA(isA<AnalysisPausedFailure>()),
      );

      expect(engine.stopped, isTrue);
      expect(savedCheckpoint, isNotNull);
      expect(savedCheckpoint!.evaluatedByIndex.keys, [0, 1]);

      // Resume from saved checkpoint: only positions 2 and 3 should be queried.
      paused = false;
      final queriedOnResume = <String>[];
      final resumeEngine = _MockChessEngine(
        onAnalyze: (fen, idx) async {
          queriedOnResume.add(fen);
          return PositionEvaluation(whiteCp: 30 + idx, depth: 10);
        },
      );

      final resumed = await pipeline.analyzePositionSequence(
        sequence: seq,
        engine: resumeEngine,
        configuration: const EngineConfiguration(depth: 10),
        resumedEvaluations: savedCheckpoint!.evaluatedByIndex,
      );

      expect(queriedOnResume, hasLength(2));
      expect(resumed.entries, hasLength(4));
      expect(resumed.entries[0].evaluation.centipawnScore, 20);
      expect(resumed.entries[1].evaluation.centipawnScore, 21);
      expect(resumed.entries[2].evaluation.centipawnScore, 30);
      expect(resumed.entries[3].evaluation.centipawnScore, 31);
    });

    test(
      'integration: drives full GamePositionSequence through UciProtocolDriver',
      () async {
        final seq = replayService.replayPgn(
          '1. e4 e5 2. Qh5 Nc6 3. Bc4 Nf6 4. Qxf7# 1-0',
        );
        final driverEngine = _UciDriverIntegrationEngine();

        final result = await pipeline.analyzePositionSequence(
          sequence: seq,
          engine: driverEngine,
          configuration: const EngineConfiguration(depth: 10, movetimeMs: 100),
        );

        expect(result.isComplete, isTrue);
        expect(result.entries, hasLength(8));
        // Positions 0..6 analyzed via UCI (`go depth 10`), position 7 skipped as terminal checkmate.
        expect(result.entries.first.evaluation.centipawnScore, 30);
        expect(result.entries[1].evaluation.centipawnScore, -25);
        expect(result.entries.last.evaluation.isTerminal, isTrue);
        expect(result.entries.last.evaluation.matedSide, PlayerColor.black);
        await driverEngine.dispose();
      },
    );
  });
}

class _ConfigCapturingEngine implements ChessEngineService {
  _ConfigCapturingEngine({required this.delegate, required this.onConfig});

  final ChessEngineService delegate;
  final void Function(EngineConfiguration config) onConfig;

  @override
  String get engineName => delegate.engineName;

  @override
  String get engineVersion => delegate.engineVersion;

  @override
  EngineStatus get status => delegate.status;

  @override
  Stream<EngineStatus> get statusStream => delegate.statusStream;

  @override
  Stream<EngineAnalysisProgress> get progressStream => delegate.progressStream;

  @override
  Future<bool> isAvailable() => delegate.isAvailable();

  @override
  Future<void> initialize() => delegate.initialize();

  @override
  Future<void> sendCommand(String command) => delegate.sendCommand(command);

  @override
  Future<void> newGame() => delegate.newGame();

  @override
  Future<void> setPosition(String fen) => delegate.setPosition(fen);

  @override
  Future<EngineEvaluation> evaluatePosition(
    String fen,
    EngineConfiguration config,
  ) {
    onConfig(config);
    return delegate.evaluatePosition(fen, config);
  }

  @override
  Future<PositionEvaluation> analyzePosition(
    String fen,
    EngineConfiguration config,
  ) {
    onConfig(config);
    return delegate.analyzePosition(fen, config);
  }

  @override
  Future<void> stop() => delegate.stop();

  @override
  Future<void> dispose() => delegate.dispose();
}

class _StaticEvaluationEngine implements ChessEngineService {
  _StaticEvaluationEngine({required this.returningFen});

  final String returningFen;

  @override
  String get engineName => 'Static';

  @override
  String get engineVersion => '1';

  @override
  EngineStatus get status => EngineStatus.ready;

  @override
  Stream<EngineStatus> get statusStream => const Stream.empty();

  @override
  Stream<EngineAnalysisProgress> get progressStream => const Stream.empty();

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> sendCommand(String command) async {}

  @override
  Future<void> newGame() async {}

  @override
  Future<void> setPosition(String fen) async {}

  @override
  Future<EngineEvaluation> evaluatePosition(
    String fen,
    EngineConfiguration config,
  ) async {
    return EngineEvaluation(
      fen: returningFen,
      sideToMove: PlayerColor.white,
      depth: 8,
      analyzedAtUtc: DateTime.now().toUtc(),
      centipawnScore: 0,
    );
  }

  @override
  Future<PositionEvaluation> analyzePosition(
    String fen,
    EngineConfiguration config,
  ) async => const PositionEvaluation(whiteCp: 0);

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

class _UciDriverIntegrationEngine implements ChessEngineService {
  _UciDriverIntegrationEngine() {
    String? lastFen;
    _driver = UciProtocolDriver(
      sendCommand: (cmd) {
        if (cmd == 'uci') {
          scheduleMicrotask(() {
            _driver.handleOutputLine('id name Stockfish 19 Integration');
            _driver.handleOutputLine('uciok');
          });
        } else if (cmd == 'isready') {
          scheduleMicrotask(() => _driver.handleOutputLine('readyok'));
        } else if (cmd.startsWith('position fen ')) {
          lastFen = cmd.substring('position fen '.length);
        } else if (cmd.startsWith('go ')) {
          final isBlackTurn = lastFen?.contains(' b ') ?? false;
          final cpFromSidePov = isBlackTurn ? 25 : 30;
          scheduleMicrotask(() {
            _driver.handleOutputLine(
              'info depth 10 multipv 1 score cp $cpFromSidePov nodes 500 nps 10000 pv e2e4',
            );
            _driver.handleOutputLine('bestmove e2e4');
          });
        }
      },
      onDisposeTransport: () async {},
    );
  }

  late final UciProtocolDriver _driver;

  @override
  String get engineName => _driver.engineName;

  @override
  String get engineVersion => _driver.engineVersion;

  @override
  EngineStatus get status => _driver.status;

  @override
  Stream<EngineStatus> get statusStream => _driver.statusStream;

  @override
  Stream<EngineAnalysisProgress> get progressStream => _driver.progressStream;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<void> initialize() => _driver.completeHandshake();

  @override
  Future<void> sendCommand(String command) => _driver.sendCommand(command);

  @override
  Future<void> newGame() => _driver.newGame();

  @override
  Future<void> setPosition(String fen) => _driver.setPosition(fen);

  @override
  Future<EngineEvaluation> evaluatePosition(
    String fen,
    EngineConfiguration config,
  ) => _driver.evaluatePosition(fen, config);

  @override
  Future<PositionEvaluation> analyzePosition(
    String fen,
    EngineConfiguration config,
  ) => _driver.analyzePosition(fen, config);

  @override
  Future<void> stop() => _driver.stop();

  @override
  Future<void> dispose() => _driver.dispose();
}
