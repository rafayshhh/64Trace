import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:trace64/core/constants/app_constants.dart';
import 'package:trace64/core/storage/local_storage_service.dart';
import 'package:trace64/data/models/chess_game.dart';
import 'package:trace64/data/models/game_player.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/data/repositories/game_repository.dart';
import 'package:trace64/data/services/backup_service.dart';
import 'package:trace64/features/analysis/models/engine_configuration.dart';
import 'package:trace64/features/analysis/models/game_analysis.dart';
import 'package:trace64/features/analysis/repositories/analysis_repository.dart';
import 'package:trace64/features/training/models/training_enums.dart';
import 'package:trace64/features/training/models/training_records.dart';
import 'package:trace64/features/training/repositories/training_repository.dart';

void main() {
  test('BackupService defines schema version 1', () {
    expect(BackupService.currentSchemaVersion, 1);
  });

  test(
    'BackupService preserves analyses and never mutates original imported PGNs',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('trace64_backup_');
      try {
        Hive.init(tempDir.path);
        await Hive.openBox<String>(AppConstants.accountsBox);
        await Hive.openBox<String>(AppConstants.settingsBox);
        await Hive.openBox<String>(AppConstants.gamesBox);
        await Hive.openBox<String>(AppConstants.importMetaBox);
        await Hive.openBox<String>(AppConstants.analysisBox);
        await Hive.openBox<String>(AppConstants.trainingBox);

        final storage = LocalStorageService();
        final gameRepo = GameRepository(storage: storage);
        final analysisRepo = AnalysisRepository(storage: storage);
        final trainingRepo = TrainingRepository(storage: storage);
        final backupService = BackupService(
          storage: storage,
          gameRepository: gameRepo,
        );

        const originalPgn = '1. e4 e5 2. Nf3 Nc6 1-0';
        await gameRepo.saveGames([
          ChessGame(
            id: 'lichess:g1',
            platform: ChessPlatform.lichess,
            white: const GamePlayer(username: 'White'),
            black: const GamePlayer(username: 'Black'),
            result: GameResult.whiteWin,
            pgn: originalPgn,
            importedAtUtc: DateTime.utc(2026, 12, 7),
          ),
        ]);
        await analysisRepo.saveAnalysis(
          GameAnalysis(
            gameId: 'lichess:g1',
            platform: ChessPlatform.lichess,
            analyzedAtUtc: DateTime.utc(2026, 12, 7),
            engineName: 'Stockfish 19',
            engineVersion: '19',
            configuration: const EngineConfiguration(depth: 12),
            moves: const [],
            whiteAccuracy: 94.5,
            blackAccuracy: 88.2,
          ),
          keepVariants: true,
        );
        await trainingRepo.saveSession(
          TrainingSessionRecord(
            mode: TrainingMode.mistakeReview,
            positionIds: const ['lichess:g1:p2'],
            positionsAttempted: 1,
            correctAttempts: 1,
            alternativeAttempts: 0,
            incorrectAttempts: 0,
            totalTimeSpentMs: 4200,
            completedAtUtc: DateTime.utc(2026, 12, 7, 12),
          ),
        );
        await trainingRepo.saveReviewRecord(
          PositionReviewRecord(
            positionId: 'lichess:g1:p2',
            gameId: 'lichess:g1',
            consecutiveCorrect: 1,
            totalAttempts: 1,
            totalIncorrect: 0,
            intervalDays: 1,
            easeFactor: 2.1,
            nextReviewAtUtc: DateTime.utc(2026, 12, 8, 12),
            lastReviewedAtUtc: DateTime.utc(2026, 12, 7, 12),
            lastOutcome: TrainingOutcome.correct,
          ),
        );

        final exportedJson = backupService.exportJsonBackup();
        expect(exportedJson, contains('94.5'));
        expect(exportedJson, contains('lichess:g1:p2'));
        expect(gameRepo.getAllGames().first.pgn, originalPgn);

        await storage.clearAll();
        final restored = await backupService.restoreJsonBackup(exportedJson);
        expect(restored.restoredGames, 1);
        expect(restored.restoredAnalyses, 2); // primary + variant key
        expect(restored.restoredTrainingEntries, 2); // session + review key
        expect(gameRepo.getAllGames().first.pgn, originalPgn);
        expect(analysisRepo.getAnalysis('lichess:g1')!.whiteAccuracy, 94.5);
        expect(trainingRepo.getAllSessions(), hasLength(1));
        expect(trainingRepo.getReview('lichess:g1:p2')?.consecutiveCorrect, 1);
      } finally {
        await Hive.close();
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      }
    },
  );

  test(
    'validateBackup rejects invalid JSON, bad schema, and wrong section types',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('trace64_bkp_val_');
      Hive.init(tempDir.path);
      try {
        await Hive.openBox<String>(AppConstants.accountsBox);
        await Hive.openBox<String>(AppConstants.gamesBox);
        await Hive.openBox<String>(AppConstants.analysisBox);
        await Hive.openBox<String>(AppConstants.trainingBox);
        await Hive.openBox<String>(AppConstants.importMetaBox);
        await Hive.openBox<String>(AppConstants.settingsBox);
        final storage = LocalStorageService();
        final gameRepo = GameRepository(storage: storage);
        final backupService = BackupService(
          storage: storage,
          gameRepository: gameRepo,
        );

        expect(() => backupService.validateBackup(''), throwsFormatException);
        expect(
          () => backupService.validateBackup('{bad'),
          throwsFormatException,
        );
        expect(() => backupService.validateBackup('[]'), throwsFormatException);
        expect(
          () => backupService.validateBackup('{"schemaVersion": 0}'),
          throwsFormatException,
        );
        expect(
          () => backupService.validateBackup('{"schemaVersion": 999}'),
          throwsFormatException,
        );
        expect(
          () => backupService.validateBackup(
            '{"schemaVersion": 1, "games": "not-a-list"}',
          ),
          throwsFormatException,
        );

        // Existing data is preserved on invalid Replace restore
        await storage.accountsBox.put('chessCom', '{"username":"hikaru"}');
        await expectLater(
          () => backupService.restoreJsonBackup(
            '{"schemaVersion": 999}',
            mode: BackupRestoreMode.replace,
          ),
          throwsFormatException,
        );
        expect(storage.accountsBox.containsKey('chessCom'), isTrue);
      } finally {
        await Hive.close();
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      }
    },
  );

  test('replace restores settings exactly, removing old keys', () async {
    final tempDir = await Directory.systemTemp.createTemp(
      'trace64_bkp_replace_',
    );
    Hive.init(tempDir.path);
    try {
      await _openBackupBoxes();
      final storage = LocalStorageService();
      final service = BackupService(
        storage: storage,
        gameRepository: GameRepository(storage: storage),
      );
      await storage.settingsBox.put('old', 'stale');

      final result = await service.restoreJsonBackup(
        jsonEncode({
          'schemaVersion': 1,
          'settings': {'new': 'restored'},
        }),
        mode: BackupRestoreMode.replace,
      );

      expect(result.restoredSettings, 1);
      expect(storage.settingsBox.toMap(), {'new': 'restored'});
    } finally {
      await Hive.close();
      await tempDir.delete(recursive: true);
    }
  });

  for (final mode in BackupRestoreMode.values) {
    test('$mode rolls back every box when saving games fails', () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'trace64_bkp_rollback_',
      );
      Hive.init(tempDir.path);
      try {
        await _openBackupBoxes();
        final storage = LocalStorageService();
        await storage.accountsBox.put('old', 'account');
        await storage.gamesBox.put('old', 'game');
        await storage.analysisBox.put('old', 'analysis');
        await storage.trainingBox.put('old', 'training');
        await storage.importMetaBox.put('old', 'metadata');
        await storage.settingsBox.put('old', 'setting');
        final before = [
          storage.accountsBox.toMap(),
          storage.gamesBox.toMap(),
          storage.analysisBox.toMap(),
          storage.trainingBox.toMap(),
          storage.importMetaBox.toMap(),
          storage.settingsBox.toMap(),
        ];
        final service = BackupService(
          storage: storage,
          gameRepository: _FailingGameRepository(storage: storage),
        );
        final backup = jsonEncode({
          'schemaVersion': 1,
          'accounts': {'new': 'account'},
          'analyses': {'new': 'analysis'},
          'training': {'new': 'training'},
          'importMetadata': {'new': 'metadata'},
          'settings': {'new': 'setting'},
        });

        await expectLater(
          service.restoreJsonBackup(backup, mode: mode),
          throwsStateError,
        );
        expect(storage.accountsBox.toMap(), before[0]);
        expect(storage.gamesBox.toMap(), before[1]);
        expect(storage.analysisBox.toMap(), before[2]);
        expect(storage.trainingBox.toMap(), before[3]);
        expect(storage.importMetaBox.toMap(), before[4]);
        expect(storage.settingsBox.toMap(), before[5]);
      } finally {
        await Hive.close();
        await tempDir.delete(recursive: true);
      }
    });
  }

  test('merge keeps existing values and adds missing entries', () async {
    final tempDir = await Directory.systemTemp.createTemp('trace64_bkp_merge_');
    Hive.init(tempDir.path);
    try {
      await _openBackupBoxes();
      final storage = LocalStorageService();
      await storage.settingsBox.put('shared', 'original');
      final service = BackupService(
        storage: storage,
        gameRepository: GameRepository(storage: storage),
      );

      final result = await service.restoreJsonBackup(
        jsonEncode({
          'schemaVersion': 1,
          'settings': {'shared': 'backup', 'new': 'restored'},
        }),
      );

      expect(result.restoredSettings, 1);
      expect(storage.settingsBox.toMap(), {
        'shared': 'original',
        'new': 'restored',
      });
    } finally {
      await Hive.close();
      await tempDir.delete(recursive: true);
    }
  });
}

Future<void> _openBackupBoxes() async {
  await Hive.openBox<String>(AppConstants.accountsBox);
  await Hive.openBox<String>(AppConstants.settingsBox);
  await Hive.openBox<String>(AppConstants.gamesBox);
  await Hive.openBox<String>(AppConstants.importMetaBox);
  await Hive.openBox<String>(AppConstants.analysisBox);
  await Hive.openBox<String>(AppConstants.trainingBox);
}

class _FailingGameRepository extends GameRepository {
  _FailingGameRepository({required super.storage});

  @override
  Future<SaveGamesResult> saveGames(List<ChessGame> incoming) async {
    throw StateError('Simulated game write failure');
  }
}
