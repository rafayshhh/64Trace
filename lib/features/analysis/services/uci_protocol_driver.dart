import 'dart:async';

import '../../../core/errors/app_failure.dart';
import '../../../data/models/game_result.dart';
import '../models/engine_configuration.dart';
import '../models/position_evaluation.dart';
import 'chess_engine.dart';
import 'uci_output_parser.dart';

/// Shared UCI protocol state machine backing native and Web Stockfish drivers.
class UciProtocolDriver {
  UciProtocolDriver({
    required this._sendCommand,
    required this._onDisposeTransport,
    this.defaultEngineName = 'Stockfish 19 Lite',
    this.defaultEngineVersion = '19',
    this.supportsThreadsOption = true,
    this.initTimeout = const Duration(seconds: 12),
    this.searchTimeoutPadding = const Duration(seconds: 15),
  });

  final void Function(String command) _sendCommand;
  final Future<void> Function() _onDisposeTransport;
  final String defaultEngineName;
  final String defaultEngineVersion;
  final bool supportsThreadsOption;
  final Duration initTimeout;
  final Duration searchTimeoutPadding;

  final _statusController = StreamController<EngineStatus>.broadcast();
  EngineStatus _status = EngineStatus.uninitialized;
  String _engineName = '';
  String _engineVersion = '';

  int? _configuredHash;
  int? _configuredThreads;
  int? _configuredMultiPv;

  Completer<void>? _uciOkCompleter;
  Completer<void>? _readyOkCompleter;
  _PendingSearch? _pendingSearch;

  EngineStatus get status => _status;
  Stream<EngineStatus> get statusStream => _statusController.stream;
  String get engineName =>
      _engineName.isNotEmpty ? _engineName : defaultEngineName;
  String get engineVersion =>
      _engineVersion.isNotEmpty ? _engineVersion : defaultEngineVersion;

  void _setStatus(EngineStatus next) {
    if (_status == next) return;
    _status = next;
    if (!_statusController.isClosed) {
      _statusController.add(next);
    }
  }

  /// Feeds a raw output line (or multi-line chunk) from the transport.
  void handleOutputLine(String rawChunk) {
    for (final rawLine in rawChunk.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      _processSingleLine(line);
    }
  }

  void _processSingleLine(String line) {
    final idName = UciOutputParser.parseIdName(line);
    if (idName != null) {
      _engineName = idName;
      final versionMatch = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(idName);
      if (versionMatch != null) {
        _engineVersion = versionMatch.group(1)!;
      }
      return;
    }

    if (line == 'uciok') {
      if (_uciOkCompleter != null && !_uciOkCompleter!.isCompleted) {
        _uciOkCompleter!.complete();
      }
      return;
    }

    if (line == 'readyok') {
      if (_readyOkCompleter != null && !_readyOkCompleter!.isCompleted) {
        _readyOkCompleter!.complete();
      }
      return;
    }

    final search = _pendingSearch;
    if (search == null || search.completer.isCompleted) return;

    final info = UciOutputParser.parseInfoLine(line);
    if (info != null) {
      search.recordInfo(info);
      return;
    }

    if (line.startsWith('bestmove ')) {
      final bestMove = UciOutputParser.parseBestMove(line);
      search.completeWithBestMove(bestMove);
      _pendingSearch = null;
      if (_status == EngineStatus.analyzing) {
        _setStatus(EngineStatus.ready);
      }
    }
  }

  /// Reports an unexpected transport failure (e.g., Web Worker error or native exit).
  void handleTransportError(String message) {
    _setStatus(EngineStatus.error);
    final failure = EngineFailure(message);
    if (_uciOkCompleter != null && !_uciOkCompleter!.isCompleted) {
      _uciOkCompleter!.completeError(failure);
    }
    if (_readyOkCompleter != null && !_readyOkCompleter!.isCompleted) {
      _readyOkCompleter!.completeError(failure);
    }
    final search = _pendingSearch;
    if (search != null && !search.completer.isCompleted) {
      search.completer.completeError(failure);
      _pendingSearch = null;
    }
  }

  Future<void> completeHandshake() async {
    _setStatus(EngineStatus.initializing);
    _uciOkCompleter = Completer<void>();
    _sendCommand('uci');
    await _uciOkCompleter!.future.timeout(
      initTimeout,
      onTimeout: () => throw const EngineFailure(
        'Stockfish engine timed out during UCI initialization.',
      ),
    );
    await _awaitReadyOk();
    _setStatus(EngineStatus.ready);
  }

  Future<void> _awaitReadyOk() async {
    _readyOkCompleter = Completer<void>();
    _sendCommand('isready');
    await _readyOkCompleter!.future.timeout(
      initTimeout,
      onTimeout: () => throw const EngineFailure(
        'Stockfish engine did not respond isready.',
      ),
    );
  }

  Future<PositionEvaluation> analyzePosition(
    String fen,
    EngineConfiguration config,
  ) async {
    if (_status == EngineStatus.disposed) {
      throw const EngineFailure('Stockfish engine has been disposed.');
    }
    if (_status != EngineStatus.ready) {
      throw EngineFailure('Stockfish engine is not ready (status: $_status).');
    }

    var optionsChanged = false;
    if (_configuredHash != config.hashMb) {
      _sendCommand('setoption name Hash value ${config.hashMb}');
      _configuredHash = config.hashMb;
      optionsChanged = true;
    }
    if (supportsThreadsOption && _configuredThreads != config.threads) {
      _sendCommand('setoption name Threads value ${config.threads}');
      _configuredThreads = config.threads;
      optionsChanged = true;
    }
    if (_configuredMultiPv != config.multiPv) {
      _sendCommand('setoption name MultiPV value ${config.multiPv}');
      _configuredMultiPv = config.multiPv;
      optionsChanged = true;
    }
    if (optionsChanged) {
      await _awaitReadyOk();
    }

    final sideToMove = UciOutputParser.sideToMoveFromFen(fen);
    final search = _PendingSearch(sideToMove: sideToMove);
    _pendingSearch = search;
    _setStatus(EngineStatus.analyzing);

    _sendCommand('position fen $fen');
    final goCmd = StringBuffer('go depth ${config.depth}');
    if (config.movetimeMs != null && config.movetimeMs! > 0) {
      goCmd.write(' movetime ${config.movetimeMs}');
    }
    _sendCommand(goCmd.toString());

    final maxWait =
        Duration(milliseconds: config.movetimeMs ?? 15000) +
        searchTimeoutPadding;

    try {
      return await search.completer.future.timeout(
        maxWait,
        onTimeout: () {
          _sendCommand('stop');
          _pendingSearch = null;
          if (_status == EngineStatus.analyzing) {
            _setStatus(EngineStatus.ready);
          }
          throw const EngineFailure(
            'Stockfish search timed out before returning bestmove.',
          );
        },
      );
    } catch (e) {
      if (_status == EngineStatus.analyzing) {
        _setStatus(EngineStatus.ready);
      }
      rethrow;
    }
  }

  Future<void> stop() async {
    final search = _pendingSearch;
    if (search == null || search.completer.isCompleted) return;
    search.cancelled = true;
    _sendCommand('stop');
    // Allow a brief grace period for Stockfish to flush bestmove before cancelling.
    try {
      await search.completer.future.timeout(const Duration(milliseconds: 500));
    } catch (_) {
      if (!search.completer.isCompleted) {
        search.completer.completeError(const AnalysisCancelledFailure());
      }
    } finally {
      if (identical(_pendingSearch, search)) {
        _pendingSearch = null;
      }
      if (_status == EngineStatus.analyzing) {
        _setStatus(EngineStatus.ready);
      }
    }
  }

  Future<void> dispose() async {
    if (_status == EngineStatus.disposed) return;
    final search = _pendingSearch;
    if (search != null && !search.completer.isCompleted) {
      search.completer.completeError(const AnalysisCancelledFailure());
    }
    _pendingSearch = null;
    try {
      _sendCommand('quit');
    } catch (_) {
      // Transport may already be closed.
    }
    _setStatus(EngineStatus.disposed);
    await _onDisposeTransport();
    await _statusController.close();
  }
}

class _PendingSearch {
  _PendingSearch({required this.sideToMove});

  final PlayerColor sideToMove;
  final Completer<PositionEvaluation> completer =
      Completer<PositionEvaluation>();
  final Map<int, PvLine> _linesByMultiPv = {};
  final Map<int, bool> _lineIsBound = {};
  bool cancelled = false;

  void recordInfo(UciInfoLine info) {
    final converted = UciOutputParser.toWhitePvLine(info, sideToMove);
    final existing = _linesByMultiPv[info.multiPv];
    final existingBound = _lineIsBound[info.multiPv] ?? false;

    // Prefer deeper lines, and at equal depth prefer exact bounds over upper/lower bounds.
    if (existing == null ||
        converted.depth > existing.depth ||
        (converted.depth == existing.depth && existingBound && !info.isBound)) {
      _linesByMultiPv[info.multiPv] = converted;
      _lineIsBound[info.multiPv] = info.isBound;
    }
  }

  void completeWithBestMove(String? bestMoveUci) {
    if (completer.isCompleted) return;
    if (cancelled) {
      completer.completeError(const AnalysisCancelledFailure());
      return;
    }
    final sortedKeys = _linesByMultiPv.keys.toList()..sort();
    final lines = [for (final k in sortedKeys) _linesByMultiPv[k]!];
    final primary = lines.isNotEmpty ? lines.first : null;
    completer.complete(
      PositionEvaluation(
        whiteCp: primary?.whiteCp,
        whiteMateIn: primary?.whiteMateIn,
        bestMoveUci: bestMoveUci ?? primary?.primaryMoveUci,
        depth: primary?.depth ?? 0,
        nodes: primary?.nodes,
        nps: primary?.nps,
        multiPvLines: lines,
      ),
    );
  }
}
