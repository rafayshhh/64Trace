import 'dart:convert';

import 'package:hive_ce_flutter/hive_flutter.dart';

import '../../core/constants/app_constants.dart';
import '../../core/storage/local_storage_service.dart';
import '../models/chess_game.dart';
import '../repositories/game_repository.dart';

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

    var restoredAnalyses = 0;
    final rawAnalyses = decoded['analyses'];
    if (rawAnalyses is Map<String, dynamic> &&
        Hive.isBoxOpen(AppConstants.analysisBox)) {
      for (final entry in rawAnalyses.entries) {
        if (entry.value is String &&
            !_storage.analysisBox.containsKey(entry.key)) {
          await _storage.analysisBox.put(entry.key, entry.value as String);
          restoredAnalyses++;
        }
      }
    }

    var restoredTrainingEntries = 0;
    final rawTraining = decoded['training'];
    if (rawTraining is Map<String, dynamic> &&
        Hive.isBoxOpen(AppConstants.trainingBox)) {
      for (final entry in rawTraining.entries) {
        if (entry.value is String &&
            !_storage.trainingBox.containsKey(entry.key)) {
          await _storage.trainingBox.put(entry.key, entry.value as String);
          restoredTrainingEntries++;
        }
      }
    }

    var restoredImportMetadata = 0;
    final rawMeta = decoded['importMetadata'];
    if (rawMeta is Map<String, dynamic> &&
        Hive.isBoxOpen(AppConstants.importMetaBox)) {
      for (final entry in rawMeta.entries) {
        if (entry.value is String &&
            !_storage.importMetaBox.containsKey(entry.key)) {
          await _storage.importMetaBox.put(entry.key, entry.value as String);
          restoredImportMetadata++;
        }
      }
    }

    var restoredSettings = 0;
    final rawSettings = decoded['settings'];
    if (rawSettings is Map<String, dynamic> &&
        Hive.isBoxOpen(AppConstants.settingsBox)) {
      for (final entry in rawSettings.entries) {
        if (entry.value is String &&
            !_storage.settingsBox.containsKey(entry.key)) {
          await _storage.settingsBox.put(entry.key, entry.value as String);
          restoredSettings++;
        }
      }
    }

    final saveResult = await _gameRepository.saveGames(incomingGames);
    return BackupRestoreResult(
      restoredGames: saveResult.insertedCount,
      skippedDuplicates: saveResult.skippedDuplicates,
      restoredAccounts: restoredAccounts,
      restoredAnalyses: restoredAnalyses,
      restoredTrainingEntries: restoredTrainingEntries,
      restoredImportMetadata: restoredImportMetadata,
      restoredSettings: restoredSettings,
    );
  }
}
