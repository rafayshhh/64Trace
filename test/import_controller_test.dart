import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/core/storage/local_storage_service.dart';
import 'package:trace64/data/models/chess_game.dart';
import 'package:trace64/data/models/import_metadata.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/data/repositories/game_repository.dart';
import 'package:trace64/data/services/lichess_api_service.dart';
import 'package:trace64/data/services/chess_com_api_service.dart';
import 'package:trace64/features/accounts/account_controller.dart';
import 'package:trace64/features/imports/import_controller.dart';

String pgn(int i) =>
    '[Site "https://lichess.org/g$i"]\n[White "hero"]\n[Black "opponent"]\n[UTCDate "2026.12.01"]\n[Result "1-0"]\n\n1. e4 e5 1-0';

class Accounts extends StateNotifier<AccountsState>
    implements AccountsController {
  Accounts()
    : super(
        AccountsState(
          chessCom: LinkedAccount(
            platform: ChessPlatform.chessCom,
            username: 'hero',
            connectedAt: DateTime.utc(2026),
          ),
          lichess: LinkedAccount(
            platform: ChessPlatform.lichess,
            username: 'hero',
            connectedAt: DateTime.utc(2026),
          ),
        ),
      );
  @override
  Future<bool> connect(ChessPlatform p, String u) async => true;
  @override
  Future<void> disconnect(ChessPlatform p) async {}
  @override
  Future<void> clearAllLocalData() async {}
}

class Api extends LichessApiService {
  int count = 1005;
  bool fail = false;
  int? requestedMax, requestedSince;
  @override
  Stream<String> streamPublicGames(
    String username, {
    int? max,
    int? sinceMs,
    int? untilMs,
    CancelToken? cancelToken,
  }) async* {
    requestedMax = max;
    requestedSince = sinceMs;
    for (var i = 0; i < count; i++) {
      yield pgn(i);
    }
    if (fail) throw StateError('connection lost');
  }
}

class CcApi extends ChessComApiService {
  final requested = <String>[];
  @override
  Future<List<String>> fetchArchiveUrls(
    String username, {
    CancelToken? cancelToken,
  }) async => [
    'https://api.chess.com/pub/player/hero/games/2025/11',
    'https://api.chess.com/pub/player/hero/games/2025/12',
    'https://api.chess.com/pub/player/hero/games/2026/12',
  ];
  @override
  Future<String> fetchMonthlyPgn(String url, {CancelToken? cancelToken}) async {
    requested.add(url);
    if (url.endsWith('2025/12')) {
      return '${pgn(2).replaceAll('2026.12.01', '2025.12.08')}\n\n'
          '${pgn(3).replaceAll('2026.12.01', '2025.12.09')}';
    }
    return pgn(requested.length + 10);
  }
}

class Repo extends GameRepository {
  Repo() : super(storage: LocalStorageService());
  final games = <String, ChessGame>{};
  final sizes = <int>[];
  int metadataWrites = 0;
  Completer<void>? gate;
  final saving = Completer<void>();
  @override
  Future<SaveGamesResult> saveGames(List<ChessGame> incoming) async {
    sizes.add(incoming.length);
    if (!saving.isCompleted) saving.complete();
    if (gate != null) await gate!.future;
    var added = 0;
    for (final g in incoming) {
      if (!games.containsKey(g.id)) {
        games[g.id] = g;
        added++;
      }
    }
    return SaveGamesResult(
      insertedCount: added,
      skippedDuplicates: incoming.length - added,
    );
  }

  @override
  Future<void> saveImportMetadata(ImportMetadata meta) async {
    metadataWrites++;
  }
}

void main() {
  late Api api;
  late Repo repo;
  late ProviderContainer container;
  setUp(() {
    api = Api();
    repo = Repo();
    container = ProviderContainer(
      overrides: [
        accountsControllerProvider.overrideWith((ref) => Accounts()),
        lichessApiProvider.overrideWithValue(api),
        gameRepositoryProvider.overrideWithValue(repo),
      ],
    );
  });
  tearDown(() => container.dispose());
  test(
    'full archive exceeds 1000, batches saves and deduplicates reruns',
    () async {
      final controller = container.read(importControllerProvider.notifier);
      await controller.importRecentGames(
        ChessPlatform.lichess,
        scope: ImportScope.full,
      );
      expect(repo.games.length, 1005);
      expect(api.requestedMax, isNull);
      expect(repo.sizes.every((n) => n <= 100), isTrue);
      await controller.importRecentGames(
        ChessPlatform.lichess,
        scope: ImportScope.full,
      );
      expect(container.read(importControllerProvider).skippedDuplicates, 1005);
      expect(container.read(importControllerProvider).importedCount, 0);
    },
  );
  test(
    'cancel during save blocks restart until settled and cannot complete',
    () async {
      repo.gate = Completer<void>();
      final controller = container.read(importControllerProvider.notifier);
      final task = controller.importRecentGames(
        ChessPlatform.lichess,
        scope: ImportScope.full,
      );
      await repo.saving.future;
      controller.cancelImport();
      await controller.importRecentGames(ChessPlatform.lichess);
      expect(
        container.read(importControllerProvider).status,
        ImportStatus.cancelling,
      );
      repo.gate!.complete();
      await task;
      expect(repo.games.length, 100);
      expect(repo.metadataWrites, 0);
      expect(
        container.read(importControllerProvider).status,
        ImportStatus.cancelled,
      );
      await controller.importRecentGames(ChessPlatform.lichess);
      expect(
        container.read(importControllerProvider).status,
        ImportStatus.completed,
      );
    },
  );
  test(
    'connection failure preserves received games without successful sync',
    () async {
      api.count = 105;
      api.fail = true;
      await container
          .read(importControllerProvider.notifier)
          .importRecentGames(ChessPlatform.lichess);
      expect(repo.games.length, 105);
      expect(repo.metadataWrites, 0);
      expect(
        container.read(importControllerProvider).status,
        ImportStatus.error,
      );
    },
  );
  test('last year uses exact cutoff and clamps leap day', () async {
    api.count = 0;
    await container
        .read(importControllerProvider.notifier)
        .importRecentGames(
          ChessPlatform.lichess,
          scope: ImportScope.lastYear,
          now: DateTime.utc(2024, 2, 29, 12),
        );
    expect(
      api.requestedSince,
      DateTime.utc(2023, 2, 28, 12).millisecondsSinceEpoch,
    );
    expect(api.requestedMax, isNull);
  });
  test(
    'Chess.com last year selects overlapping months and filters exact dates',
    () async {
      final cc = CcApi();
      container.dispose();
      container = ProviderContainer(
        overrides: [
          accountsControllerProvider.overrideWith((ref) => Accounts()),
          lichessApiProvider.overrideWithValue(api),
          gameRepositoryProvider.overrideWithValue(repo),
          chessComApiProvider.overrideWithValue(cc),
        ],
      );
      await container
          .read(importControllerProvider.notifier)
          .importRecentGames(
            ChessPlatform.chessCom,
            scope: ImportScope.lastYear,
            now: DateTime.utc(2026, 12, 9),
          );
      expect(cc.requested.length, 2);
      expect(
        repo.games.values.any(
          (g) => g.playedAtUtc == DateTime.utc(2025, 12, 8),
        ),
        isFalse,
      );
      expect(
        repo.games.values.any(
          (g) => g.playedAtUtc == DateTime.utc(2025, 12, 9),
        ),
        isTrue,
      );
    },
  );
  test('storage mutation prevents imports from starting', () async {
    container.read(localDataMutationProvider.notifier).state = true;
    await container
        .read(importControllerProvider.notifier)
        .importRecentGames(ChessPlatform.lichess);
    expect(repo.games, isEmpty);
    expect(container.read(importControllerProvider).status, ImportStatus.idle);
  });
}
