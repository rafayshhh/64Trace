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

enum ImportStatus { idle, running, completed, cancelled, error }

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

  bool get isRunning => status == ImportStatus.running;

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
    if (state.isRunning) {
      state = state.copyWith(
        status: ImportStatus.cancelled,
        statusMessage:
            'Import cancelled. Already imported games were preserved.',
      );
    }
  }

  Future<void> importRecentGames(
    ChessPlatform platform, {
    int maxArchives = 2,
    int maxLichessGames = 50,
  }) async {
    if (state.isRunning) return;

    final accounts = _ref.read(accountsControllerProvider);
    final account = platform == ChessPlatform.chessCom
        ? accounts.chessCom
        : accounts.lichess;

    if (account == null) {
      state = state.copyWith(
        status: ImportStatus.error,
        activePlatform: platform,
        errorMessage: 'No ${platform.displayName} account linked.',
      );
      return;
    }

    _cancelToken = CancelToken();
    state = ImportState(
      status: ImportStatus.running,
      activePlatform: platform,
      statusMessage:
          'Fetching ${platform.displayName} games for @${account.username}...',
    );

    try {
      final parser = _ref.read(pgnParserProvider);
      final repo = _ref.read(gameRepositoryProvider);

      if (platform == ChessPlatform.chessCom) {
        final api = _ref.read(chessComApiProvider);
        final archives = await api.fetchArchiveUrls(
          account.username,
          cancelToken: _cancelToken,
        );
        if (archives.isEmpty) {
          state = state.copyWith(
            status: ImportStatus.completed,
            statusMessage:
                'No monthly archives found for @${account.username}.',
          );
          return;
        }

        final recentArchives = archives.reversed.take(maxArchives).toList();
        var discovered = 0;
        var imported = 0;
        var skipped = 0;
        var failed = 0;

        for (final url in recentArchives) {
          if (_cancelToken?.isCancelled ?? false) break;
          final rawPgn = await api.fetchMonthlyPgn(
            url,
            cancelToken: _cancelToken,
          );
          final parsed = parser.parseMultiGamePgn(
            rawPgn: rawPgn,
            platform: ChessPlatform.chessCom,
            linkedUsername: account.username,
          );
          final saved = await repo.saveGames(parsed.games);
          discovered += parsed.games.length + parsed.errors.length;
          imported += saved.insertedCount;
          skipped += saved.skippedDuplicates;
          failed += parsed.errors.length;

          state = state.copyWith(
            discoveredCount: discovered,
            importedCount: imported,
            skippedDuplicates: skipped,
            failedParseCount: failed,
          );
        }

        if (!(_cancelToken?.isCancelled ?? false)) {
          await repo.saveImportMetadata(
            ImportMetadata(
              platform: ChessPlatform.chessCom,
              username: account.username,
              lastSyncUtc: DateTime.now().toUtc(),
              lastArchiveUrl: recentArchives.first,
            ),
          );
          state = state.copyWith(
            status: ImportStatus.completed,
            statusMessage: 'Chess.com import complete.',
          );
        }
      } else {
        final api = _ref.read(lichessApiProvider);
        final rawPgn = await api.exportPublicGames(
          account.username,
          max: maxLichessGames,
          cancelToken: _cancelToken,
        );
        if (_cancelToken?.isCancelled ?? false) return;

        final parsed = parser.parseMultiGamePgn(
          rawPgn: rawPgn,
          platform: ChessPlatform.lichess,
          linkedUsername: account.username,
        );
        final saved = await repo.saveGames(parsed.games);

        await repo.saveImportMetadata(
          ImportMetadata(
            platform: ChessPlatform.lichess,
            username: account.username,
            lastSyncUtc: DateTime.now().toUtc(),
          ),
        );

        state = state.copyWith(
          status: ImportStatus.completed,
          discoveredCount: parsed.games.length + parsed.errors.length,
          importedCount: saved.insertedCount,
          skippedDuplicates: saved.skippedDuplicates,
          failedParseCount: parsed.errors.length,
          statusMessage: 'Lichess import complete.',
        );
      }
    } on AppFailure catch (e) {
      if (_cancelToken?.isCancelled ?? false) return;
      state = state.copyWith(
        status: ImportStatus.error,
        errorMessage: e.message,
      );
    } catch (e) {
      if (_cancelToken?.isCancelled ?? false) return;
      state = state.copyWith(
        status: ImportStatus.error,
        errorMessage: 'Import failed: $e',
      );
    }
  }
}

final importControllerProvider =
    StateNotifierProvider<ImportController, ImportState>((ref) {
      return ImportController(ref);
    });
