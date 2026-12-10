import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_failure.dart';
import '../../data/models/chess_game.dart';
import '../../data/models/import_metadata.dart';
import '../../data/models/linked_account.dart';
import '../../data/repositories/game_repository.dart';
import '../../data/services/pgn_parser_service.dart';
import '../accounts/account_controller.dart';

final pgnParserProvider = Provider<PgnParserService>((ref) {
  return const PgnParserService();
});

final gameRepositoryProvider = Provider<GameRepository>((ref) {
  return GameRepository(storage: ref.watch(localStorageProvider));
});

final gamesListProvider = Provider<List<ChessGame>>((ref) {
  ref.watch(localDataRevisionProvider);
  ref.watch(importControllerProvider);
  ref.watch(accountsControllerProvider);
  return ref.watch(gameRepositoryProvider).getAllGames();
});

enum ImportScope { recent, lastYear, full }

enum ImportStatus { idle, running, cancelling, completed, cancelled, error }

class ImportState {
  const ImportState({
    this.status = ImportStatus.idle,
    this.activePlatform,
    this.discoveredCount = 0,
    this.importedCount = 0,
    this.skippedDuplicates = 0,
    this.failedParseCount = 0,
    this.statusMessage,
    this.errorMessage,
  });

  final ImportStatus status;
  final ChessPlatform? activePlatform;
  final int discoveredCount;
  final int importedCount;
  final int skippedDuplicates;
  final int failedParseCount;
  final String? statusMessage;
  final String? errorMessage;

  bool get isRunning =>
      status == ImportStatus.running || status == ImportStatus.cancelling;

  ImportState copyWith({
    ImportStatus? status,
    ChessPlatform? activePlatform,
    int? discoveredCount,
    int? importedCount,
    int? skippedDuplicates,
    int? failedParseCount,
    String? statusMessage,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ImportState(
      status: status ?? this.status,
      activePlatform: activePlatform ?? this.activePlatform,
      discoveredCount: discoveredCount ?? this.discoveredCount,
      importedCount: importedCount ?? this.importedCount,
      skippedDuplicates: skippedDuplicates ?? this.skippedDuplicates,
      failedParseCount: failedParseCount ?? this.failedParseCount,
      statusMessage: statusMessage ?? this.statusMessage,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ImportController extends StateNotifier<ImportState> {
  ImportController(this._ref) : super(const ImportState());

  final Ref _ref;
  CancelToken? _cancelToken;

  void cancelImport() {
    _cancelToken?.cancel('Cancelled by user');
    if (mounted && state.isRunning) {
      state = state.copyWith(
        status: ImportStatus.cancelling,
        statusMessage: 'Finishing the current save before stopping...',
      );
    }
  }

  @override
  void dispose() {
    _cancelToken?.cancel('Import controller disposed');
    super.dispose();
  }

  Future<void> importRecentGames(
    ChessPlatform platform, {
    int maxArchives = 2,
    int maxLichessGames = 50,
    ImportScope scope = ImportScope.recent,
    DateTime? now,
  }) async {
    if (_cancelToken != null || _ref.read(localDataMutationProvider)) return;
    final accounts = _ref.read(accountsControllerProvider);
    final account = platform == ChessPlatform.chessCom
        ? accounts.chessCom
        : accounts.lichess;
    if (account == null) {
      state = ImportState(
        status: ImportStatus.error,
        activePlatform: platform,
        errorMessage: 'No ${platform.displayName} account linked.',
      );
      return;
    }
    final token = CancelToken();
    _cancelToken = token;
    final end = (now ?? DateTime.now()).toUtc();
    // Clamp leap day to the last valid day of the same month last year.
    final lastDay = DateTime.utc(end.year - 1, end.month + 1, 0).day;
    final since = scope == ImportScope.lastYear
        ? DateTime.utc(
            end.year - 1,
            end.month,
            end.day > lastDay ? lastDay : end.day,
            end.hour,
            end.minute,
            end.second,
            end.millisecond,
          )
        : null;
    bool active() =>
        mounted && identical(_cancelToken, token) && !token.isCancelled;
    state = ImportState(
      status: ImportStatus.running,
      activePlatform: platform,
      statusMessage: 'Fetching games for @${account.username}...',
    );
    final repo = _ref.read(gameRepositoryProvider);
    final parser = _ref.read(pgnParserProvider);
    var discovered = 0, imported = 0, skipped = 0, failed = 0;
    final batch = <ChessGame>[];
    Future<void> flush() async {
      if (batch.isEmpty || !active()) return;
      final saved = await repo.saveGames(List.of(batch));
      batch.clear();
      imported += saved.insertedCount;
      skipped += saved.skippedDuplicates;
      if (!mounted || !identical(_cancelToken, token)) return;
      state = state.copyWith(
        discoveredCount: discovered,
        importedCount: imported,
        skippedDuplicates: skipped,
        failedParseCount: failed,
      );
    }

    Future<void> consume(String pgn) async {
      final parsed = parser.parseMultiGamePgn(
        rawPgn: pgn,
        platform: platform,
        linkedUsername: account.username,
      );
      failed += parsed.errors.length;
      discovered += parsed.errors.length;
      for (final game in parsed.games) {
        if (!active()) return;
        if (since != null &&
            (game.playedAtUtc == null || game.playedAtUtc!.isBefore(since))) {
          continue;
        }
        discovered++;
        batch.add(game);
        if (batch.length >= 100) await flush();
      }
    }

    try {
      String? latestArchive;
      if (platform == ChessPlatform.chessCom) {
        final api = _ref.read(chessComApiProvider);
        final urls = await api.fetchArchiveUrls(
          account.username,
          cancelToken: token,
        );
        if (!active()) return;
        var archives = urls.reversed.toList();
        if (scope == ImportScope.recent) {
          archives = archives.take(maxArchives).toList();
        } else if (since != null) {
          archives = archives.where((url) {
            final parts = Uri.parse(url).pathSegments;
            final year = int.tryParse(parts[parts.length - 2]);
            final month = int.tryParse(parts.last);
            return year != null &&
                month != null &&
                !DateTime.utc(
                  year,
                  month,
                ).isBefore(DateTime.utc(since.year, since.month));
          }).toList();
        }
        latestArchive = archives.firstOrNull;
        for (var i = 0; i < archives.length; i++) {
          if (!active()) return;
          state = state.copyWith(
            statusMessage:
                'Importing archive ${i + 1} of ${archives.length}...',
          );
          final pgn = await api.fetchMonthlyPgn(
            archives[i],
            cancelToken: token,
          );
          if (!active()) return;
          await consume(pgn);
          await flush();
        }
      } else {
        final api = _ref.read(lichessApiProvider);
        await for (final pgn in api.streamPublicGames(
          account.username,
          max: scope == ImportScope.recent ? maxLichessGames : null,
          sinceMs: since?.millisecondsSinceEpoch,
          untilMs: end.millisecondsSinceEpoch,
          cancelToken: token,
        )) {
          if (!active()) return;
          await consume(pgn);
        }
      }
      await flush();
      if (!active()) return;
      await repo.saveImportMetadata(
        ImportMetadata(
          platform: platform,
          username: account.username,
          lastSyncUtc: end,
          lastArchiveUrl: latestArchive,
        ),
      );
      if (!active()) return;
      state = state.copyWith(
        status: ImportStatus.completed,
        discoveredCount: discovered,
        failedParseCount: failed,
        statusMessage: discovered == 0
            ? 'No games found in this range.'
            : '${platform.displayName} import complete.',
      );
    } catch (e) {
      if (active()) {
        // Preserve the complete games received before a connection failure.
        try {
          await flush();
        } catch (_) {
          /* The original error is reported below. */
        }
        if (active()) {
          state = state.copyWith(
            status: ImportStatus.error,
            errorMessage: e is AppFailure ? e.message : 'Import failed: $e',
            statusMessage: 'Saved games are preserved. Retry to continue; duplicates are skipped.',
          );
        }
      }
    } finally {
      if (mounted && identical(_cancelToken, token) && token.isCancelled) {
        state = state.copyWith(
          status: ImportStatus.cancelled,
          statusMessage: 'Import cancelled. Saved games were preserved.',
        );
      }
      if (identical(_cancelToken, token)) _cancelToken = null;
    }
  }
}

final importControllerProvider =
    StateNotifierProvider<ImportController, ImportState>((ref) {
      return ImportController(ref);
    });
