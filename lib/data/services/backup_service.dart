import 'dart:convert';

import '../../core/constants/app_constants.dart';
import '../../core/storage/local_storage_service.dart';
import '../models/chess_game.dart';
import '../repositories/game_repository.dart';

class BackupRestoreResult {
  const BackupRestoreResult({
    required this.restoredGames,
    required this.skippedDuplicates,
    required this.restoredAccounts,
  });

  final int restoredGames;
  final int skippedDuplicates;
  final int restoredAccounts;
}

class BackupService {
  BackupService({
    required LocalStorageService storage,
    required GameRepository gameRepository,
  }) : _storage = storage,
       _gameRepository = gameRepository;

  final LocalStorageService _storage;
  final GameRepository _gameRepository;

  static const int currentSchemaVersion = 1;

  String exportJsonBackup() {
    final payload = {
      'schemaVersion': currentSchemaVersion,
      'appName': AppConstants.appName,
      'appVersion': AppConstants.appVersion,
      'exportedAtUtc': DateTime.now().toUtc().toIso8601String(),
      'accounts': _storage.accountsBox.toMap(),
      'games': _storage.gamesBox.values
          .map((raw) {
            try {
              return jsonDecode(raw);
            } catch (_) {
              return null;
            }
          })
          .whereType<Map<String, dynamic>>()
          .toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<BackupRestoreResult> restoreJsonBackup(String rawJson) async {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Backup root must be a JSON object.');
    }
    final version = decoded['schemaVersion'];
    if (version is! int || version > currentSchemaVersion) {
      throw FormatException('Unsupported backup schema version: $version');
    }

    var restoredAccounts = 0;
    final accounts = decoded['accounts'];
    if (accounts is Map<String, dynamic>) {
      for (final entry in accounts.entries) {
        if (entry.value is String &&
            !_storage.accountsBox.containsKey(entry.key)) {
          await _storage.accountsBox.put(entry.key, entry.value as String);
          restoredAccounts++;
        }
      }
    }

    final incomingGames = <ChessGame>[];
    final rawGames = decoded['games'];
    if (rawGames is List<dynamic>) {
      for (final item in rawGames) {
        if (item is Map<String, dynamic>) {
          try {
            incomingGames.add(ChessGame.fromJson(item));
          } catch (_) {
            // Skip malformed game entry safely.
          }
        }
      }
    }

    final saveResult = await _gameRepository.saveGames(incomingGames);
    return BackupRestoreResult(
      restoredGames: saveResult.insertedCount,
      skippedDuplicates: saveResult.skippedDuplicates,
      restoredAccounts: restoredAccounts,
    );
  }
}
