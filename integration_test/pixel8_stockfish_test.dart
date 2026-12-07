import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/features/analysis/models/engine_configuration.dart';
import 'package:trace64/features/analysis/services/android_stockfish_engine.dart';
import 'package:trace64/features/analysis/services/chess_engine.dart';

void main() {
  testWidgets('Real Stockfish 19 executes on physical Pixel 8', (tester) async {
    final engine = AndroidStockfishEngine();
    expect(await engine.isAvailable(), isTrue);

    await engine.initialize();
    expect(engine.status, EngineStatus.ready);
    // ignore: avoid_print
    print('ENGINE_NAME=${engine.engineName}');
    // ignore: avoid_print
    print('ENGINE_VERSION=${engine.engineVersion}');

    var progressCount = 0;
    final sub = engine.progressStream.listen((_) => progressCount++);

    const testFen =
        'r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R b KQkq - 3 3';
    final eval = await engine.evaluatePosition(
      testFen,
      const EngineConfiguration(depth: 8, movetimeMs: 1500, multiPv: 1),
    );
    await sub.cancel();

    // ignore: avoid_print
    print(
      'STOCKFISH_EVAL: depth=${eval.depth}, bestMove=${eval.bestMove}, '
      'cp=${eval.centipawnScore}, mate=${eval.mateScore}, progressEvents=$progressCount',
    );
    expect(eval.bestMove, isNotNull);
    expect(eval.depth, greaterThanOrEqualTo(1));
    expect(progressCount, greaterThan(0));

    // Stop and re-initialize lifecycle check
    await engine.stop();
    expect(engine.status, EngineStatus.ready);
    await engine.dispose();
    expect(engine.status, EngineStatus.disposed);
  });
}
