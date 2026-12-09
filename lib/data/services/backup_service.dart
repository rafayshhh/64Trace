import 'dart:convert';

import 'package:hive_ce_flutter/hive_flutter.dart';

import '../../core/constants/app_constants.dart';
import '../../core/storage/local_storage_service.dart';
import '../models/chess_game.dart';
import '../repositories/game_repository.dart';

enum BackupRestoreMode { merge, replace }

class ValidatedBackup {
  const ValidatedBackup({
    required this.schemaVersion,
    required this.accounts,
    required this.games,
    required this.analyses,
    required this.training,
    required this.importMetadata,
    required this.settings,
  });

  final int schemaVersion;
  final Map<String, String> accounts;
  final List<ChessGame> games;
  final Map<String, String> analyses;
  final Map<String, String> training;
  final Map<String, String> importMetadata;
  final Map<String, String> settings;
}

class BackupRestoreResult {
  const BackupRestoreResult({
    required this.restoredGames,
    required this.skippedDuplicates,
    required this.restoredAccounts,
    this.restoredAnalyses = 0,
    this.restoredTrainingEntries = 0,
    this.restoredImportMetadata = 0,
    this.restoredSettings = 0,
  });

  final int restoredGames;
  final int skippedDuplicates;
  final int restoredAccounts;
  final int restoredAnalyses;
  final int restoredTrainingEntries;
  final int restoredImportMetadata;
  final int restoredSettings;
}

class BackupService {
  BackupService({required this._storage, required this._gameRepository});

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
      'analyses': Hive.isBoxOpen(AppConstants.analysisBox)
          ? _storage.analysisBox.toMap()
          : const <String, String>{},
      'training': Hive.isBoxOpen(AppConstants.trainingBox)
          ? _storage.trainingBox.toMap()
          : const <String, String>{},
      'importMetadata': Hive.isBoxOpen(AppConstants.importMetaBox)
          ? _storage.importMetaBox.toMap()
          : const <String, String>{},
      'settings': Hive.isBoxOpen(AppConstants.settingsBox)
          ? _storage.settingsBox.toMap()
          : const <String, String>{},
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  ValidatedBackup validateBackup(String rawJson) {
    if (rawJson.trim().isEmpty) {
      throw const FormatException('Backup JSON cannot be empty.');
    }
    final dynamic decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Backup root must be a JSON object.');
    }
    final version = decoded['schemaVersion'];
    if (version is! int || version < 1 || version > currentSchemaVersion) {
      throw FormatException('Unsupported backup schema version: $version');
    }

    Map<String, String> parseStringMap(String key) {
      final raw = decoded[key];
      if (raw == null) return const {};
      if (raw is! Map<String, dynamic>) {
        throw FormatException('Section "$key" must be a JSON object.');
      }
      final out = <String, String>{};
      for (final entry in raw.entries) {
        if (entry.value is! String) {
          throw FormatException(
            'Section "$key" contains non-string value for key "${entry.key}".',
          );
        }
        out[entry.key] = entry.value as String;
      }
      return out;
    }

    final rawGames = decoded['games'];
    final games = <ChessGame>[];
    if (rawGames != null) {
      if (rawGames is! List<dynamic>) {
        throw const FormatException('Section "games" must be a JSON array.');
      }
      for (var i = 0; i < rawGames.length; i++) {
        final item = rawGames[i];
        if (item is! Map<String, dynamic>) {
          throw FormatException('Section "games" item $i must be an object.');
        }
        try {
          games.add(ChessGame.fromJson(item));
        } catch (e) {
          throw FormatException('Invalid game record at index $i: $e');
        }
      }
    }

    return ValidatedBackup(
      schemaVersion: version,
      accounts: parseStringMap('accounts'),
      games: games,
      analyses: parseStringMap('analyses'),
      training: parseStringMap('training'),
      importMetadata: parseStringMap('importMetadata'),
      settings: parseStringMap('settings'),
    );
  }

  Future<BackupRestoreResult> restoreJsonBackup(
    String rawJson, {
    BackupRestoreMode mode = BackupRestoreMode.merge,
  }) async {
    final validated = validateBackup(rawJson);

    Map<dynamic, String> snapshot(Box<String> box) =>
        Map<dynamic, String>.from(box.toMap());

    Future<void> restoreSnapshot(
      Box<String> box,
      Map<dynamic, String> data,
    ) async {
      await box.clear();
      if (data.isNotEmpty) {
        await box.putAll(data);
      }
    }

    final accountsSnap = Hive.isBoxOpen(AppConstants.accountsBox)
        ? snapshot(_storage.accountsBox)
        : null;
    final gamesSnap = Hive.isBoxOpen(AppConstants.gamesBox)
        ? snapshot(_storage.gamesBox)
        : null;
    final analysisSnap = Hive.isBoxOpen(AppConstants.analysisBox)
        ? snapshot(_storage.analysisBox)
        : null;
    final trainingSnap = Hive.isBoxOpen(AppConstants.trainingBox)
        ? snapshot(_storage.trainingBox)
        : null;
    final metaSnap = Hive.isBoxOpen(AppConstants.importMetaBox)
        ? snapshot(_storage.importMetaBox)
        : null;
    final settingsSnap = Hive.isBoxOpen(AppConstants.settingsBox)
        ? snapshot(_storage.settingsBox)
        : null;

    try {
      if (mode == BackupRestoreMode.replace) {
        if (Hive.isBoxOpen(AppConstants.accountsBox)) {
          await _storage.accountsBox.clear();
        }
        if (Hive.isBoxOpen(AppConstants.gamesBox)) {
          await _storage.gamesBox.clear();
        }
        if (Hive.isBoxOpen(AppConstants.analysisBox)) {
          await _storage.analysisBox.clear();
        }
        if (Hive.isBoxOpen(AppConstants.trainingBox)) {
          await _storage.trainingBox.clear();
        }
        if (Hive.isBoxOpen(AppConstants.importMetaBox)) {
          await _storage.importMetaBox.clear();
        }
        if (Hive.isBoxOpen(AppConstants.settingsBox)) {
          await _storage.settingsBox.clear();
        }
      }

      Future<int> writeBox(
        Box<String> box,
        String boxName,
        Map<String, String> entries,
      ) async {
        if (!Hive.isBoxOpen(boxName)) return 0;
        var count = 0;
        for (final entry in entries.entries) {
          if (mode == BackupRestoreMode.replace ||
              !box.containsKey(entry.key)) {
            await box.put(entry.key, entry.value);
            count++;
          }
        }
        return count;
      }

      final restoredAccounts = await writeBox(
        _storage.accountsBox,
        AppConstants.accountsBox,
        validated.accounts,
      );
      final restoredAnalyses = await writeBox(
        _storage.analysisBox,
        AppConstants.analysisBox,
        validated.analyses,
      );
      final restoredTrainingEntries = await writeBox(
        _storage.trainingBox,
        AppConstants.trainingBox,
        validated.training,
      );
      final restoredImportMetadata = await writeBox(
        _storage.importMetaBox,
        AppConstants.importMetaBox,
        validated.importMetadata,
      );
      final restoredSettings = await writeBox(
        _storage.settingsBox,
        AppConstants.settingsBox,
        validated.settings,
      );

      final saveResult = await _gameRepository.saveGames(validated.games);
      return BackupRestoreResult(
        restoredGames: saveResult.insertedCount,
        skippedDuplicates: saveResult.skippedDuplicates,
        restoredAccounts: restoredAccounts,
        restoredAnalyses: restoredAnalyses,
        restoredTrainingEntries: restoredTrainingEntries,
        restoredImportMetadata: restoredImportMetadata,
        restoredSettings: restoredSettings,
      );
    } catch (_) {
      if (accountsSnap != null) {
        await restoreSnapshot(_storage.accountsBox, accountsSnap);
      }
      if (gamesSnap != null) {
        await restoreSnapshot(_storage.gamesBox, gamesSnap);
      }
      if (analysisSnap != null) {
        await restoreSnapshot(_storage.analysisBox, analysisSnap);
      }
      if (trainingSnap != null) {
        await restoreSnapshot(_storage.trainingBox, trainingSnap);
      }
      if (metaSnap != null) {
        await restoreSnapshot(_storage.importMetaBox, metaSnap);
      }
      if (settingsSnap != null) {
        await restoreSnapshot(_storage.settingsBox, settingsSnap);
      }
      rethrow;
    }
  }
}
