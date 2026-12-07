import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/core/errors/app_failure.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/features/analysis/models/engine_configuration.dart';
import 'package:trace64/features/analysis/services/chess_engine.dart';
import 'package:trace64/features/analysis/services/uci_output_parser.dart';
import 'package:trace64/features/analysis/services/uci_protocol_driver.dart';

void main() {
  group('UciOutputParser', () {
    test('parses id name and bestmove lines', () {
      expect(
        UciOutputParser.parseIdName('id name Stockfish 19'),
        'Stockfish 19',
      );
      expect(UciOutputParser.parseIdName('id author T. Romstad'), isNull);
      expect(
        UciOutputParser.parseBestMove('bestmove e2e4 ponder e7e5'),
        'e2e4',
      );
      expect(UciOutputParser.parseBestMove('bestmove (none)'), isNull);
    });

    test('parses MultiPV info line and normalizes Black POV to White POV', () {
      const line =
          'info depth 14 seldepth 20 multipv 2 score cp 135 nodes 12345 nps 400000 pv e7e5 g1f3';
      final parsed = UciOutputParser.parseInfoLine(line);
      expect(parsed, isNotNull);
      expect(parsed!.depth, 14);
      expect(parsed.multiPv, 2);
      expect(parsed.cp, 135);
      expect(parsed.nodes, 12345);
      expect(parsed.pv, ['e7e5', 'g1f3']);

      final whiteNorm = UciOutputParser.toWhitePvLine(
        parsed,
        PlayerColor.black,
      );
      expect(whiteNorm.whiteCp, -135);
      expect(whiteNorm.primaryMoveUci, 'e7e5');
    });

    test('detects side to move from FEN', () {
      expect(
        UciOutputParser.sideToMoveFromFen(
          'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
        ),
        PlayerColor.black,
      );
      expect(
        UciOutputParser.sideToMoveFromFen(
          'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
        ),
        PlayerColor.white,
      );
    });
  });

  group('UciProtocolDriver', () {
    test(
      'completes handshake, prefers exact lines over bounds, and stops cleanly',
      () async {
        final sent = <String>[];
        late UciProtocolDriver driver;
        driver = UciProtocolDriver(
          sendCommand: (cmd) {
            sent.add(cmd);
            if (cmd == 'uci') {
              driver.handleOutputLine('id name Stockfish 19\nuciok');
            } else if (cmd == 'isready') {
              driver.handleOutputLine('readyok');
            } else if (cmd.startsWith('go ')) {
              driver.handleOutputLine(
                'info depth 10 multipv 1 score cp 40 upperbound pv e2e4\n'
                'info depth 10 multipv 1 score cp 28 pv e2e4 e7e5\n'
                'bestmove e2e4',
              );
            }
          },
          onDisposeTransport: () async {},
        );

        await driver.completeHandshake();
        expect(driver.status, EngineStatus.ready);
        expect(driver.engineName, 'Stockfish 19');
        expect(driver.engineVersion, '19');

        final eval = await driver.analyzePosition(
          'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
          const EngineConfiguration(depth: 10, multiPv: 1),
        );
        expect(eval.whiteCp, 28);
        expect(eval.bestMoveUci, 'e2e4');

        await driver.dispose();
        expect(driver.status, EngineStatus.disposed);
        expect(sent.last, 'quit');
      },
    );

    test('surfaces transport errors without fabricating evaluations', () async {
      late UciProtocolDriver driver;
      driver = UciProtocolDriver(
        sendCommand: (cmd) {
          if (cmd == 'uci') {
            driver.handleTransportError('Worker crashed');
          }
        },
        onDisposeTransport: () async {},
      );

      await expectLater(
        driver.completeHandshake(),
        throwsA(isA<EngineFailure>()),
      );
      expect(driver.status, EngineStatus.error);
    });
  });
}
