import 'dart:async';
import 'dart:io';

import 'package:multistockfish/multistockfish.dart';

import '../../../core/errors/app_failure.dart';
import '../models/engine_configuration.dart';
import '../models/position_evaluation.dart';
import 'chess_engine.dart';
import 'uci_protocol_driver.dart';

/// Native Stockfish 19 engine backed by `multistockfish` (Android & iOS).
class AndroidStockfishEngine implements ChessEngine {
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
      throw const EngineFailure('Native Stockfish is not ready.');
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
  Future<void> initialize() async {
    if (_driver.status == EngineStatus.ready) return;
    if (!Platform.isAndroid && !Platform.isIOS) {
      throw const EngineFailure(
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
      rethrow;
    } catch (e) {
      _driver.handleTransportError('Failed to start native Stockfish: $e');
      throw EngineFailure('Failed to start native Stockfish: $e');
    }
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
