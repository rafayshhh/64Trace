import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/core/errors/app_failure.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/features/analysis/exceptions/engine_exceptions.dart';
import 'package:trace64/features/analysis/models/engine_analysis_progress.dart';
import 'package:trace64/features/analysis/models/engine_configuration.dart';
import 'package:trace64/features/analysis/models/engine_evaluation.dart';
import 'package:trace64/features/analysis/models/position_evaluation.dart';
import 'package:trace64/features/analysis/services/chess_engine.dart';
import 'package:trace64/features/analysis/services/uci_protocol_driver.dart';

class _SimulatedUciEngine implements ChessEngineService {
  _SimulatedUciEngine({
    required this.onCommand,
    this.available = true,
    Duration initTimeout = const Duration(milliseconds: 250),
    Duration searchTimeoutPadding = const Duration(milliseconds: 120),
    Duration stopFenceTimeout = const Duration(milliseconds: 250),
  }) {
    driver = UciProtocolDriver(
      sendCommand: (cmd) {
        sentCommands.add(cmd);
        onCommand(cmd, driver);
      },
      onDisposeTransport: () async {
        transportDisposed = true;
      },
      initTimeout: initTimeout,
      searchTimeoutPadding: searchTimeoutPadding,
      stopFenceTimeout: stopFenceTimeout,
    );
  }

  final void Function(String command, UciProtocolDriver driver) onCommand;
  final bool available;
  final List<String> sentCommands = [];
  bool transportDisposed = false;
  late final UciProtocolDriver driver;

  @override
  String get engineName => driver.engineName;

  @override
  String get engineVersion => driver.engineVersion;

  @override
  EngineStatus get status => driver.status;

  @override
  Stream<EngineStatus> get statusStream => driver.statusStream;

  @override
  Stream<EngineAnalysisProgress> get progressStream => driver.progressStream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<void> initialize() => driver.completeHandshake();

  @override
  Future<void> sendCommand(String command) => driver.sendCommand(command);

  @override
  Future<void> newGame() => driver.newGame();

  @override
  Future<void> setPosition(String fen) => driver.setPosition(fen);

  @override
  Future<EngineEvaluation> evaluatePosition(
    String fen,
    EngineConfiguration config,
  ) {
    return driver.evaluatePosition(fen, config);
  }

  @override
  Future<PositionEvaluation> analyzePosition(
    String fen,
    EngineConfiguration config,
  ) {
    return driver.analyzePosition(fen, config);
  }

  @override
  Future<void> stop() => driver.stop();

  @override
  Future<void> dispose() => driver.dispose();
}

void _replyStandardReady(
  _SimulatedUciEngine engine,
  String cmd,
  UciProtocolDriver d,
) {
  if (cmd == 'uci') {
    scheduleMicrotask(() {
      d.handleOutputLine('id name Stockfish 19 Simulated');
      d.handleOutputLine('uciok');
    });
  } else if (cmd == 'isready') {
    scheduleMicrotask(() => d.handleOutputLine('readyok'));
  }
}

void main() {
  const startFen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
  const blackAdvantageFen =
      'r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R b KQkq - 2 3';
  const defaultConfig = EngineConfiguration(depth: 10, movetimeMs: 100);

  group('ChessEngineService lifecycle & UCI commands', () {
    test(
      'completes uci/isready handshake and emits status transitions',
      () async {
        late _SimulatedUciEngine engine;
        engine = _SimulatedUciEngine(
          onCommand: (cmd, d) => _replyStandardReady(engine, cmd, d),
        );

        final statuses = <EngineStatus>[];
        final sub = engine.statusStream.listen(statuses.add);

        expect(await engine.isAvailable(), isTrue);
        expect(engine.status, EngineStatus.uninitialized);

        final unavailableEngine = _SimulatedUciEngine(
          onCommand: (_, _) {},
          available: false,
        );
        expect(await unavailableEngine.isAvailable(), isFalse);
        await unavailableEngine.dispose();

        await engine.initialize();
        await Future<void>.delayed(Duration.zero);

        expect(engine.status, EngineStatus.ready);
        expect(engine.engineName, 'Stockfish 19 Simulated');
        expect(engine.engineVersion, '19');
        expect(engine.sentCommands, containsAllInOrder(['uci', 'isready']));
        expect(statuses, [EngineStatus.initializing, EngineStatus.ready]);

        // Idempotent second initialize when ready.
        await engine.initialize();
        expect(engine.sentCommands.where((c) => c == 'uci'), hasLength(1));

        await sub.cancel();
        await engine.dispose();
        expect(engine.status, EngineStatus.disposed);
        expect(engine.transportDisposed, isTrue);
        expect(engine.sentCommands.last, 'quit');
      },
    );

    test(
      'sendCommand and newGame validate readiness and issue UCI commands',
      () async {
        late _SimulatedUciEngine engine;
        engine = _SimulatedUciEngine(
          onCommand: (cmd, d) => _replyStandardReady(engine, cmd, d),
        );

        await expectLater(
          engine.sendCommand('setoption name Ponder value false'),
          throwsA(isA<EngineInitializationException>()),
        );

        await engine.initialize();
        await engine.sendCommand('setoption name Ponder value false');
        await engine.newGame();

        expect(
          engine.sentCommands,
          containsAllInOrder([
            'setoption name Ponder value false',
            'ucinewgame',
            'isready',
          ]),
        );

        await engine.dispose();
        await expectLater(
          engine.sendCommand('isready'),
          throwsA(isA<EngineUnavailableException>()),
        );
      },
    );

    test('rejects concurrent initialize() calls explicitly', () async {
      final engine = _SimulatedUciEngine(
        onCommand: (cmd, d) {
          // Intentionally hold uciok so initialization remains in progress.
        },
        initTimeout: const Duration(seconds: 2),
      );

      final firstInit = engine.initialize();
      await expectLater(
        engine.initialize(),
        throwsA(isA<ConcurrentAnalysisException>()),
      );

      engine.driver.handleTransportError('aborted test cleanup');
      await expectLater(
        firstInit,
        throwsA(isA<EngineInitializationException>()),
      );
      await engine.dispose();
    });
  });

  group('FEN validation', () {
    test(
      'setPosition accepts legal FENs and rejects invalid FEN strings',
      () async {
        late _SimulatedUciEngine engine;
        engine = _SimulatedUciEngine(
          onCommand: (cmd, d) => _replyStandardReady(engine, cmd, d),
        );
        await engine.initialize();

        await engine.setPosition(startFen);
        expect(engine.sentCommands.last, 'position fen $startFen');

        const invalidFens = [
          '',
          'not a valid fen',
          'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR', // missing fields
          '8/8/8/8/8/8/8/8 w - - 0 1', // no kings
          '4k3/8/8/8/8/8/8/4K3 z - - 0 1', // invalid side to move
          'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP w KQkq - 0 1', // 7 ranks
        ];

        for (final badFen in invalidFens) {
          await expectLater(
            engine.setPosition(badFen),
            throwsA(
              allOf(
                isA<InvalidFenException>(),
                isA<EngineException>(),
                isA<EngineFailure>(),
              ),
            ),
          );
          await expectLater(
            engine.evaluatePosition(badFen, defaultConfig),
            throwsA(isA<InvalidFenException>()),
          );
        }

        // None of the invalid FENs were sent over UCI.
        expect(engine.sentCommands.where((c) => c.startsWith('position fen')), [
          'position fen $startFen',
        ]);
        await engine.dispose();
      },
    );
  });

  group('Position evaluation & UCI output handling', () {
    test('normalizes White & Black advantage centipawns and keeps mateScore separate', () async {
      late _SimulatedUciEngine engine;
      engine = _SimulatedUciEngine(
        onCommand: (cmd, d) {
          _replyStandardReady(engine, cmd, d);
          if (cmd.startsWith('go ')) {
            final lastPos = engine.sentCommands.lastWhere(
              (c) => c.startsWith('position fen '),
            );
            scheduleMicrotask(() {
              if (lastPos.contains(startFen)) {
                d.handleOutputLine(
                  'info depth 10 seldepth 14 multipv 1 score cp 42 nodes 12500 nps 250000 pv e2e4 e7e5 g1f3',
                );
                d.handleOutputLine('bestmove e2e4 ponder e7e5');
              } else if (lastPos.contains(' b ')) {
                // Black to move: UCI +320 cp from Black POV => -320 White-positive.
                d.handleOutputLine(
                  'info depth 12 multipv 1 score cp 320 nodes 20000 nps 400000 pv g8f6 b1c3',
                );
                d.handleOutputLine('bestmove g8f6');
              }
            });
          }
        },
      );
      await engine.initialize();

      final whiteEval = await engine.evaluatePosition(startFen, defaultConfig);
      expect(whiteEval.centipawnScore, 42);
      expect(whiteEval.mateScore, isNull);
      expect(whiteEval.sideToMove, PlayerColor.white);
      expect(whiteEval.depth, 10);
      expect(whiteEval.nodes, 12500);
      expect(whiteEval.nodesPerSecond, 250000);
      expect(whiteEval.bestMove, 'e2e4');
      expect(whiteEval.principalVariation, ['e2e4', 'e7e5', 'g1f3']);
      expect(whiteEval.analyzedAtUtc.isUtc, isTrue);

      final blackEval = await engine.evaluatePosition(
        blackAdvantageFen,
        defaultConfig,
      );
      expect(blackEval.centipawnScore, -320);
      expect(blackEval.mateScore, isNull);
      expect(blackEval.sideToMove, PlayerColor.black);
      expect(blackEval.bestMove, 'g8f6');

      await engine.dispose();
    });

    test('reports White-positive mateScore with centipawnScore null and streams progress', () async {
      late _SimulatedUciEngine engine;
      engine = _SimulatedUciEngine(
        onCommand: (cmd, d) {
          _replyStandardReady(engine, cmd, d);
          if (cmd.startsWith('go ')) {
            scheduleMicrotask(() {
              // Non-numeric / malformed UCI lines must be tolerated without throwing.
              d.handleOutputLine(
                'info string NNUE evaluation using nn-test.nnue',
              );
              d.handleOutputLine('info depth nope score cp bad');
              d.handleOutputLine(
                'info depth 4 multipv 1 score cp -180 nodes 400 nps 40000 pv g8f6',
              );
              d.handleOutputLine(
                'info depth 8 multipv 1 score mate -2 nodes 3200 nps 320000 pv h4f7 e8d8',
              );
              d.handleOutputLine('bestmove g8f6');
            });
          }
        },
      );
      await engine.initialize();

      final progressEvents = <EngineAnalysisProgress>[];
      final sub = engine.progressStream.listen(progressEvents.add);

      // Black to move, engine reports mate -2 => White delivers mate in 2 (+2).
      final eval = await engine.evaluatePosition(
        blackAdvantageFen,
        defaultConfig,
      );

      await Future<void>.delayed(Duration.zero);
      expect(eval.mateScore, 2);
      expect(eval.centipawnScore, isNull);
      expect(eval.isMate, isTrue);

      expect(
        progressEvents.first.completionStatus,
        EngineSearchStatus.searching,
      );
      expect(
        progressEvents.any(
          (p) =>
              p.completionStatus == EngineSearchStatus.searching &&
              p.currentDepth == 4 &&
              p.currentEvaluation?.centipawnScore == 180,
        ),
        isTrue,
      );
      expect(
        progressEvents.last.completionStatus,
        EngineSearchStatus.completed,
      );
      expect(progressEvents.last.currentDepth, 8);
      expect(progressEvents.last.currentEvaluation?.mateScore, 2);

      await sub.cancel();
      await engine.dispose();
    });
  });

  group('Timeouts, concurrency, cancellation & recovery', () {
    test(
      'rejects overlapping search requests with ConcurrentAnalysisException',
      () async {
        final firstSearchStalled = Completer<void>();
        late _SimulatedUciEngine engine;
        engine = _SimulatedUciEngine(
          searchTimeoutPadding: const Duration(seconds: 2),
          onCommand: (cmd, d) {
            _replyStandardReady(engine, cmd, d);
            if (cmd.startsWith('go ') && !firstSearchStalled.isCompleted) {
              firstSearchStalled.complete();
              d.handleOutputLine('info depth 1 score cp 10 nodes 10 pv e2e4');
            }
          },
        );
        await engine.initialize();

        final firstFuture = engine.evaluatePosition(startFen, defaultConfig);
        await firstSearchStalled.future;

        await expectLater(
          engine.evaluatePosition(blackAdvantageFen, defaultConfig),
          throwsA(isA<ConcurrentAnalysisException>()),
        );

        engine.driver.handleOutputLine('bestmove e2e4');
        await firstFuture;
        await engine.dispose();
      },
    );

    test('stop() cancels active search, runs isready fence against delayed bestmove, and recovers cleanly', () async {
      var goCount = 0;
      late _SimulatedUciEngine engine;
      engine = _SimulatedUciEngine(
        searchTimeoutPadding: const Duration(seconds: 2),
        onCommand: (cmd, d) {
          if (cmd == 'uci') {
            scheduleMicrotask(() => d.handleOutputLine('uciok'));
          } else if (cmd == 'isready') {
            scheduleMicrotask(() => d.handleOutputLine('readyok'));
          } else if (cmd.startsWith('go ')) {
            goCount++;
            final currentGo = goCount;
            if (currentGo == 1) {
              scheduleMicrotask(
                () => d.handleOutputLine(
                  'info depth 3 score cp 15 nodes 90 pv e2e4',
                ),
              );
            } else if (currentGo == 2) {
              scheduleMicrotask(() {
                d.handleOutputLine(
                  'info depth 10 score cp 55 nodes 9000 pv d2d4 d7d5',
                );
                d.handleOutputLine('bestmove d2d4');
              });
            }
          } else if (cmd == 'stop') {
            // Simulate a late bestmove flushing right before readyok from the stop fence.
            d.handleOutputLine('info depth 5 score cp 999 nodes 500 pv a2a4');
            d.handleOutputLine('bestmove a2a4');
          }
        },
      );
      await engine.initialize();

      final progress = <EngineSearchStatus>[];
      final sub = engine.progressStream.listen(
        (event) => progress.add(event.completionStatus),
      );

      final firstFuture = engine.evaluatePosition(startFen, defaultConfig);
      // Expect rejection cleanly once stop() runs.
      final cancelAssertion = expectLater(
        firstFuture,
        throwsA(isA<EngineCancelledException>()),
      );

      await Future<void>.delayed(const Duration(milliseconds: 5));
      await engine.stop();
      await cancelAssertion;

      expect(engine.status, EngineStatus.ready);
      expect(progress, contains(EngineSearchStatus.cancelled));
      expect(engine.sentCommands.last, 'isready');

      // Subsequent search receives only its own lines, zero leakage from the cancelled search.
      final nextEval = await engine.evaluatePosition(startFen, defaultConfig);
      expect(nextEval.bestMove, 'd2d4');
      expect(nextEval.centipawnScore, 55);
      expect(nextEval.depth, 10);

      await sub.cancel();
      await engine.dispose();
    });

    test(
      'throws EngineTimeoutException on handshake or search timeout',
      () async {
        final stalledInitEngine = _SimulatedUciEngine(
          onCommand: (_, _) {},
          initTimeout: const Duration(milliseconds: 50),
        );
        await expectLater(
          stalledInitEngine.initialize(),
          throwsA(isA<EngineTimeoutException>()),
        );
        await stalledInitEngine.dispose();

        late _SimulatedUciEngine stalledSearchEngine;
        stalledSearchEngine = _SimulatedUciEngine(
          onCommand: (cmd, d) =>
              _replyStandardReady(stalledSearchEngine, cmd, d),
          searchTimeoutPadding: const Duration(milliseconds: 50),
        );
        await stalledSearchEngine.initialize();

        await expectLater(
          stalledSearchEngine.evaluatePosition(
            startFen,
            const EngineConfiguration(depth: 10, movetimeMs: 20),
          ),
          throwsA(isA<EngineTimeoutException>()),
        );
        expect(stalledSearchEngine.sentCommands, contains('stop'));
        expect(stalledSearchEngine.status, EngineStatus.ready);
        await stalledSearchEngine.dispose();
      },
    );
  });
}
