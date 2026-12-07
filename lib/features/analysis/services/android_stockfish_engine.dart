import 'dart:async';
import 'dart:io';

import 'package:multistockfish/multistockfish.dart';

import '../../../core/errors/app_failure.dart';
import '../exceptions/engine_exceptions.dart';
import '../models/engine_analysis_progress.dart';
import '../models/engine_configuration.dart';
import '../models/engine_evaluation.dart';
import '../models/position_evaluation.dart';
import 'chess_engine.dart';
import 'uci_protocol_driver.dart';

/// Native Stockfish 19 engine backed by `multistockfish` (Android & iOS).
class AndroidStockfishEngine implements ChessEngineService {
  Stockfish? _stockfish;
  late final UciProtocolDriver _driver = UciProtocolDriver(
    sendCommand: _sendLine,
    onDisposeTransport: _disposeNative,
    defaultEngineName: 'Stockfish 19 Light',
    defaultEngineVersion: '19',
    supportsThreadsOption: true,
  );

  void _sendLine(String command) {
    final sf = _stockfish;
    if (sf == null || sf.state.value != StockfishState.ready) {
      throw const EngineInitializationException(
        'Native Stockfish is not ready.',
      );
    }
    sf.stdin = command;
  }

  Future<void> _disposeNative() async {
    final sf = _stockfish;
    _stockfish = null;
    if (sf != null) {
      sf.state.removeListener(_onNativeStateChanged);
      await sf.dispose();
    }
  }

  void _onNativeStateChanged() {
    final sf = _stockfish;
    if (sf == null) return;
    if (sf.state.value == StockfishState.error) {
      _driver.handleTransportError(
        sf.diagnostics.lastError ?? 'Native Stockfish exited unexpectedly.',
      );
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
  Future<bool> isAvailable() async => Platform.isAndroid || Platform.isIOS;

  @override
  Future<void> initialize() async {
    if (_driver.status == EngineStatus.ready) return;
    if (_driver.status == EngineStatus.initializing) {
      throw const ConcurrentAnalysisException(
        'Native Stockfish initialization is already in progress.',
      );
    }
    if (!await isAvailable()) {
      throw const EngineUnavailableException(
        'Native Stockfish engine is only bundled for Android and iOS.',
      );
    }
    try {
      final sf = await Stockfish.create(
        flavor: StockfishFlavor.light,
        onStdout: _driver.handleOutputLine,
      );
      _stockfish = sf;
      sf.state.addListener(_onNativeStateChanged);
      await _driver.completeHandshake();
    } on AppFailure {
      await _disposeNative();
      rethrow;
    } catch (e) {
      await _disposeNative();
      _driver.handleTransportError('Failed to start native Stockfish: $e');
      throw EngineInitializationException(
        'Failed to start native Stockfish: $e',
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
