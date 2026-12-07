import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import '../../../core/errors/app_failure.dart';
import '../exceptions/engine_exceptions.dart';
import '../models/engine_analysis_progress.dart';
import '../models/engine_configuration.dart';
import '../models/engine_evaluation.dart';
import '../models/position_evaluation.dart';
import 'chess_engine.dart';
import 'uci_protocol_driver.dart';

/// WebAssembly Stockfish 19 engine executing inside a dedicated Web Worker.
class WebStockfishEngine implements ChessEngineService {
  WebStockfishEngine({
    this.workerScriptPath = 'stockfish/stockfish-19-lite-single.js',
  });

  final String workerScriptPath;
  web.Worker? _worker;

  late final UciProtocolDriver _driver = UciProtocolDriver(
    sendCommand: _sendLine,
    onDisposeTransport: _disposeWorker,
    defaultEngineName: 'Stockfish 19 Lite WASM',
    defaultEngineVersion: '19',
    supportsThreadsOption: false,
    initTimeout: const Duration(seconds: 25),
  );

  void _sendLine(String command) {
    final worker = _worker;
    if (worker == null) {
      throw const EngineInitializationException(
        'Stockfish Web Worker is not running.',
      );
    }
    worker.postMessage(command.toJS);
  }

  Future<void> _disposeWorker() async {
    final worker = _worker;
    _worker = null;
    if (worker != null) {
      worker.onmessage = null;
      worker.onerror = null;
      worker.terminate();
    }
  }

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
  Future<bool> isAvailable() async => globalContext.has('Worker');

  @override
  Future<void> initialize() async {
    if (_driver.status == EngineStatus.ready) return;
    if (_driver.status == EngineStatus.initializing) {
      throw const ConcurrentAnalysisException(
        'Stockfish Web Worker initialization is already in progress.',
      );
    }
    if (!await isAvailable()) {
      throw const EngineUnavailableException(
        'Web Workers are unavailable in this browser context.',
      );
    }
    try {
      final worker = web.Worker(workerScriptPath.toJS);
      _worker = worker;

      worker.onmessage = ((web.MessageEvent event) {
        final data = event.data;
        if (data != null && data.isA<JSString>()) {
          _driver.handleOutputLine((data as JSString).toDart);
        }
      }).toJS;

      worker.onerror = ((web.ErrorEvent event) {
        final msg = event.message.isNotEmpty
            ? event.message
            : 'Stockfish Web Worker failed to load or execute.';
        _driver.handleTransportError(msg);
      }).toJS;

      await _driver.completeHandshake();
    } on AppFailure {
      await _disposeWorker();
      rethrow;
    } catch (e) {
      await _disposeWorker();
      _driver.handleTransportError('Failed to initialize Web Stockfish: $e');
      throw EngineInitializationException(
        'Failed to initialize Web Stockfish: $e',
      );
    }
  }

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
  ) {
    return _driver.evaluatePosition(fen, config);
  }

  @override
  Future<PositionEvaluation> analyzePosition(
    String fen,
    EngineConfiguration config,
  ) {
    return _driver.analyzePosition(fen, config);
  }

  @override
  Future<void> stop() => _driver.stop();

  @override
  Future<void> dispose() => _driver.dispose();
}
