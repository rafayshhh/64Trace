import 'dart:async';

import 'package:dartchess_webok/dartchess_webok.dart';

import '../../../data/models/game_result.dart';
import '../exceptions/engine_exceptions.dart';
import '../models/engine_analysis_progress.dart';
import '../models/engine_configuration.dart';
import '../models/engine_evaluation.dart';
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
    this.stopFenceTimeout = const Duration(seconds: 2),
  });

  final void Function(String command) _sendCommand;
  final Future<void> Function() _onDisposeTransport;
  final String defaultEngineName;
  final String defaultEngineVersion;
  final bool supportsThreadsOption;
  final Duration initTimeout;
  final Duration searchTimeoutPadding;
  final Duration stopFenceTimeout;

  final _statusController = StreamController<EngineStatus>.broadcast();
  final _progressController =
      StreamController<EngineAnalysisProgress>.broadcast();

  EngineStatus _status = EngineStatus.uninitialized;
  String _engineName = '';
  String _engineVersion = '';

  int? _configuredHash;
  int? _configuredThreads;
  int? _configuredMultiPv;
  String? _activeFen;

  Completer<void>? _uciOkCompleter;
  Completer<void>? _readyOkCompleter;
  _PendingSearch? _pendingSearch;

  EngineStatus get status => _status;
  Stream<EngineStatus> get statusStream => _statusController.stream;
  Stream<EngineAnalysisProgress> get progressStream =>
      _progressController.stream;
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

  void _emitProgress(EngineAnalysisProgress progress) {
    if (!_progressController.isClosed) {
      _progressController.add(progress);
    }
  }

  /// Validates [fen] strictly with `dartchess_webok` and returns `(normalizedFen, sideToMove)`.
  static ({String fen, PlayerColor sideToMove}) validateFen(String fen) {
    final normalized = fen.trim();
    if (normalized.isEmpty) {
      throw InvalidFenException(fen, 'empty FEN');
    }

    final parts = normalized.split(RegExp(r'\s+'));
    if (parts.length != 4 && parts.length != 6) {
      throw InvalidFenException(
        fen,
        'expected 4 or 6 whitespace-separated FEN fields',
      );
    }
    if (parts[0].split('/').length != 8) {
      throw InvalidFenException(fen, 'expected 8 board ranks');
    }
    if (parts[1] != 'w' && parts[1] != 'b') {
      throw InvalidFenException(fen, 'active side must be "w" or "b"');
    }

    try {
      final setup = Setup.parseFen(normalized);
      final position = Position.setupPosition(Rule.chess, setup);
      final sideToMove = position.turn == Side.white
          ? PlayerColor.white
          : PlayerColor.black;
      return (fen: normalized, sideToMove: sideToMove);
    } on FenError catch (e) {
      throw InvalidFenException(fen, e.message);
    } on PositionError catch (e) {
      throw InvalidFenException(fen, e.cause.name);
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
    if (search == null || search.completer.isCompleted) {
      return;
    }

    if (!search.cancelled) {
      final info = UciOutputParser.parseInfoLine(line);
      if (info != null) {
        final snapshot = search.recordInfo(info);
        if (snapshot != null) {
          _emitProgress(snapshot);
        }
        return;
      }
    }

    if (line.startsWith('bestmove ')) {
      final bestMove = UciOutputParser.parseBestMove(line);
      final evaluation = search.completeWithBestMove(bestMove);
      _pendingSearch = null;
      if (_status == EngineStatus.analyzing) {
        _setStatus(EngineStatus.ready);
      }
      if (evaluation != null) {
        _emitProgress(
          EngineAnalysisProgress(
            currentDepth: evaluation.depth,
            currentEvaluation: evaluation,
            currentPrincipalVariation: evaluation.principalVariation,
            nodesSearched: evaluation.nodes,
            completionStatus: EngineSearchStatus.completed,
          ),
        );
      }
    }
  }

  /// Reports an unexpected transport failure (e.g., Web Worker error or native exit).
  void handleTransportError(String message) {
    final wasInitializing = _status == EngineStatus.initializing;
    final wasAnalyzing = _status == EngineStatus.analyzing;
    _setStatus(EngineStatus.error);

    final failure = wasInitializing
        ? EngineInitializationException(message)
        : EngineException(message);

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
    if (wasAnalyzing) {
      _emitProgress(
        EngineAnalysisProgress(
          currentDepth: search?.maxDepth ?? 0,
          currentEvaluation: search?.latestSnapshot,
          currentPrincipalVariation:
              search?.latestSnapshot?.principalVariation ?? const [],
          nodesSearched: search?.latestSnapshot?.nodes ?? 0,
          completionStatus: EngineSearchStatus.error,
        ),
      );
    }
  }

  Future<void> completeHandshake() async {
    if (_status == EngineStatus.disposed) {
      throw const EngineInitializationException(
        'Cannot initialize a disposed Stockfish engine.',
      );
    }
    if (_status == EngineStatus.initializing) {
      throw const ConcurrentAnalysisException(
        'Stockfish engine initialization is already in progress.',
      );
    }
    if (_status == EngineStatus.ready) return;

    _setStatus(EngineStatus.initializing);
    _uciOkCompleter = Completer<void>();
    _sendCommand('uci');
    try {
      await _uciOkCompleter!.future.timeout(
        initTimeout,
        onTimeout: () => throw const EngineTimeoutException(
          'Stockfish engine timed out during UCI initialization.',
        ),
      );
      await _awaitReadyOk();
      _setStatus(EngineStatus.ready);
    } catch (_) {
      if (_status == EngineStatus.initializing) {
        _setStatus(EngineStatus.error);
      }
      rethrow;
    }
  }

  Future<void> _awaitReadyOk({Duration? timeout}) async {
    _readyOkCompleter = Completer<void>();
    _sendCommand('isready');
    await _readyOkCompleter!.future.timeout(
      timeout ?? initTimeout,
      onTimeout: () => throw const EngineTimeoutException(
        'Stockfish engine did not respond to isready.',
      ),
    );
  }

  Future<void> sendCommand(String command) async {
    if (_status == EngineStatus.disposed) {
      throw const EngineUnavailableException(
        'Cannot send UCI command to a disposed engine.',
      );
    }
    if (_status == EngineStatus.uninitialized ||
        _status == EngineStatus.error) {
      throw EngineInitializationException(
        'Stockfish engine is not ready for UCI commands (status: $_status).',
      );
    }
    final trimmed = command.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(command, 'command', 'UCI command is empty.');
    }
    _sendCommand(trimmed);
  }

  Future<void> newGame() async {
    if (_status == EngineStatus.disposed) {
      throw const EngineUnavailableException(
        'Stockfish engine has been disposed.',
      );
    }
    if (_status == EngineStatus.analyzing || _pendingSearch != null) {
      throw const ConcurrentAnalysisException(
        'Cannot start a new UCI game while a search is running.',
      );
    }
    if (_status != EngineStatus.ready) {
      throw EngineInitializationException(
        'Stockfish engine is not ready (status: $_status).',
      );
    }
    _activeFen = null;
    _sendCommand('ucinewgame');
    await _awaitReadyOk();
  }

  Future<void> setPosition(String fen) async {
    if (_status == EngineStatus.disposed) {
      throw const EngineUnavailableException(
        'Stockfish engine has been disposed.',
      );
    }
    if (_status == EngineStatus.analyzing || _pendingSearch != null) {
      throw const ConcurrentAnalysisException(
        'Cannot change position while a search is active.',
      );
    }
    if (_status != EngineStatus.ready) {
      throw EngineInitializationException(
        'Stockfish engine is not ready (status: $_status).',
      );
    }

    final validated = validateFen(fen);
    _activeFen = validated.fen;
    _sendCommand('position fen ${validated.fen}');
  }

  Future<EngineEvaluation> evaluatePosition(
    String fen,
    EngineConfiguration config,
  ) async {
    if (_status == EngineStatus.disposed) {
      throw const EngineUnavailableException(
        'Stockfish engine has been disposed.',
      );
    }
    if (_status == EngineStatus.analyzing || _pendingSearch != null) {
      throw const ConcurrentAnalysisException();
    }
    if (_status != EngineStatus.ready) {
      throw EngineInitializationException(
        'Stockfish engine is not ready (status: $_status).',
      );
    }

    final validated = validateFen(fen);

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

    final search = _PendingSearch(
      fen: validated.fen,
      sideToMove: validated.sideToMove,
    );
    _pendingSearch = search;
    _activeFen = validated.fen;
    _setStatus(EngineStatus.analyzing);
    _emitProgress(
      const EngineAnalysisProgress(
        currentDepth: 0,
        completionStatus: EngineSearchStatus.searching,
      ),
    );

    _sendCommand('position fen ${validated.fen}');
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
        onTimeout: () async {
          search.cancelled = true;
          _sendCommand('stop');
          try {
            await search.completer.future.timeout(
              const Duration(milliseconds: 500),
            );
          } catch (_) {
            // Ignore delayed bestmove or cancellation errors during timeout recovery.
          }
          var fenceOk = true;
          try {
            if (_status != EngineStatus.disposed &&
                _status != EngineStatus.error) {
              await _awaitReadyOk(timeout: stopFenceTimeout);
            }
          } catch (_) {
            fenceOk = false;
          }
          if (identical(_pendingSearch, search)) {
            _pendingSearch = null;
          }
          if (!fenceOk) {
            _setStatus(EngineStatus.error);
          } else if (_status == EngineStatus.analyzing) {
            _setStatus(EngineStatus.ready);
          }
          _emitProgress(
            EngineAnalysisProgress(
              currentDepth: search.maxDepth,
              currentEvaluation: search.latestSnapshot,
              currentPrincipalVariation:
                  search.latestSnapshot?.principalVariation ?? const [],
              nodesSearched: search.latestSnapshot?.nodes ?? 0,
              completionStatus: EngineSearchStatus.error,
            ),
          );
          throw const EngineTimeoutException(
            'Stockfish search timed out before returning bestmove.',
          );
        },
      );
    } catch (_) {
      if (identical(_pendingSearch, search)) {
        _pendingSearch = null;
      }
      if (_status == EngineStatus.analyzing) {
        _setStatus(EngineStatus.ready);
      }
      rethrow;
    }
  }

  Future<PositionEvaluation> analyzePosition(
    String fen,
    EngineConfiguration config,
  ) async {
    final evaluation = await evaluatePosition(fen, config);
    return evaluation.toPositionEvaluation();
  }

  String? get activeFen => _activeFen;

  Future<void> stop() async {
    final search = _pendingSearch;
    if (search == null || search.completer.isCompleted) return;
    search.cancelled = true;
    _sendCommand('stop');

    // Allow a brief grace period for Stockfish to flush bestmove before completing cancellation.
    try {
      await search.completer.future.timeout(const Duration(milliseconds: 500));
    } catch (_) {
      if (!search.completer.isCompleted) {
        search.completer.completeError(const EngineCancelledException());
      }
    }

    // Wait for `readyok` before restoring `ready` so any delayed `bestmove` cannot bleed into the next search.
    try {
      if (_status != EngineStatus.disposed && _status != EngineStatus.error) {
        await _awaitReadyOk(timeout: stopFenceTimeout);
      }
    } catch (_) {
      // If transport fails or times out during stop cleanup, continue resetting state.
    } finally {
      if (identical(_pendingSearch, search)) {
        _pendingSearch = null;
      }
      _emitProgress(
        EngineAnalysisProgress(
          currentDepth: search.maxDepth,
          currentEvaluation: search.latestSnapshot,
          currentPrincipalVariation:
              search.latestSnapshot?.principalVariation ?? const [],
          nodesSearched: search.latestSnapshot?.nodes ?? 0,
          completionStatus: EngineSearchStatus.cancelled,
        ),
      );
      if (_status == EngineStatus.analyzing) {
        _setStatus(EngineStatus.ready);
      }
    }
  }

  Future<void> dispose() async {
    if (_status == EngineStatus.disposed) return;
    final search = _pendingSearch;
    if (search != null && !search.completer.isCompleted) {
      search.cancelled = true;
      search.completer.completeError(const EngineCancelledException());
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
    await _progressController.close();
  }
}

class _PendingSearch {
  _PendingSearch({required this.fen, required this.sideToMove});

  final String fen;
  final PlayerColor sideToMove;
  final Completer<EngineEvaluation> completer = Completer<EngineEvaluation>();
  final Map<int, PvLine> _linesByMultiPv = {};
  final Map<int, bool> _lineIsBound = {};
  bool cancelled = false;
  int maxDepth = 0;
  EngineEvaluation? latestSnapshot;

  EngineAnalysisProgress? recordInfo(UciInfoLine info) {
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

    if (converted.depth > maxDepth) {
      maxDepth = converted.depth;
    }

    final primary = _linesByMultiPv[1] ?? converted;
    final sortedKeys = _linesByMultiPv.keys.toList()..sort();
    final lines = [for (final k in sortedKeys) _linesByMultiPv[k]!];

    latestSnapshot = EngineEvaluation(
      fen: fen,
      centipawnScore: primary.whiteMateIn != null ? null : primary.whiteCp,
      mateScore: primary.whiteMateIn,
      sideToMove: sideToMove,
      depth: primary.depth,
      nodes: primary.nodes ?? 0,
      nodesPerSecond: primary.nps ?? 0,
      principalVariation: List<String>.unmodifiable(primary.movesUci),
      bestMove: primary.primaryMoveUci,
      analyzedAtUtc: DateTime.now().toUtc(),
      multiPvLines: List<PvLine>.unmodifiable(lines),
    );

    return EngineAnalysisProgress(
      currentDepth: primary.depth,
      currentEvaluation: latestSnapshot,
      currentPrincipalVariation: primary.movesUci,
      nodesSearched: primary.nodes ?? 0,
      completionStatus: EngineSearchStatus.searching,
    );
  }

  EngineEvaluation? completeWithBestMove(String? bestMoveUci) {
    if (completer.isCompleted) return null;
    if (cancelled) {
      completer.completeError(const EngineCancelledException());
      return null;
    }
    final sortedKeys = _linesByMultiPv.keys.toList()..sort();
    final lines = [for (final k in sortedKeys) _linesByMultiPv[k]!];
    final primary = lines.isNotEmpty ? lines.first : null;
    final evaluation = EngineEvaluation(
      fen: fen,
      centipawnScore: primary?.whiteMateIn != null ? null : primary?.whiteCp,
      mateScore: primary?.whiteMateIn,
      sideToMove: sideToMove,
      depth: primary?.depth ?? 0,
      nodes: primary?.nodes ?? 0,
      nodesPerSecond: primary?.nps ?? 0,
      principalVariation: List<String>.unmodifiable(
        primary?.movesUci ?? const [],
      ),
      bestMove: bestMoveUci ?? primary?.primaryMoveUci,
      analyzedAtUtc: DateTime.now().toUtc(),
      multiPvLines: List<PvLine>.unmodifiable(lines),
    );
    completer.complete(evaluation);
    return evaluation;
  }
}
