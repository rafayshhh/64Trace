import '../../core/storage/local_storage_service.dart';
import '../models/chess_game.dart';
import '../models/import_metadata.dart';
import '../models/linked_account.dart';

class SaveGamesResult {
  const SaveGamesResult({
    required this.insertedCount,
    required this.skippedDuplicates,
  });

  final int insertedCount;
  final int skippedDuplicates;
}

class GameRepository {
  GameRepository({required LocalStorageService storage}) : _storage = storage;

  final LocalStorageService _storage;

  /// Returns all valid locally stored games, sorted newest-first by default.
  /// Safely skips any corrupt records without crashing.
  List<ChessGame> getAllGames() {
    final games = <ChessGame>[];
    for (final raw in _storage.gamesBox.values) {
      try {
        games.add(ChessGame.fromJsonString(raw));
      } catch (_) {
        // Skip corrupt record safely.
      }
    }
    games.sort((a, b) {
      final aTime = a.playedAtUtc ?? a.importedAtUtc;
      final bTime = b.playedAtUtc ?? b.importedAtUtc;
      return bTime.compareTo(aTime);
    });
    return games;
  }

  int countByPlatform(ChessPlatform platform) {
    return getAllGames().where((g) => g.platform == platform).length;
  }

  /// Saves games in a single batch using deterministic IDs. Never duplicates existing games.
  Future<SaveGamesResult> saveGames(List<ChessGame> incoming) async {
    var inserted = 0;
    var skipped = 0;
    final box = _storage.gamesBox;
    final batch = <String, String>{};

    for (final game in incoming) {
      if (box.containsKey(game.id) || batch.containsKey(game.id)) {
        skipped++;
        continue;
      }
      batch[game.id] = game.toJsonString();
      inserted++;
    }

    if (batch.isNotEmpty) {
      await box.putAll(batch);
    }

    return SaveGamesResult(insertedCount: inserted, skippedDuplicates: skipped);
  }

  ImportMetadata? getImportMetadata(ChessPlatform platform) {
    final raw = _storage.importMetaBox.get(platform.name);
    if (raw == null || raw.isEmpty) return null;
    try {
      return ImportMetadata.fromJsonString(raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveImportMetadata(ImportMetadata meta) async {
    await _storage.importMetaBox.put(meta.platform.name, meta.toJsonString());
  }

  Future<void> deleteGame(String id) async {
    await _storage.gamesBox.delete(id);
  }

  Future<void> clearAllGames() async {
    await _storage.gamesBox.clear();
    await _storage.importMetaBox.clear();
  }
}
