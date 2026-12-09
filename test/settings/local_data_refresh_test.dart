import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trace64/core/constants/app_constants.dart';
import 'package:trace64/core/storage/local_storage_service.dart';
import 'package:trace64/data/models/chess_game.dart';
import 'package:trace64/data/models/game_player.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/features/accounts/account_controller.dart';
import 'package:trace64/features/analysis/controllers/analysis_controller.dart';
import 'package:trace64/features/analysis/models/engine_configuration.dart';
import 'package:trace64/features/analysis/models/game_analysis.dart';
import 'package:trace64/features/analysis/repositories/analysis_repository.dart';
import 'package:trace64/features/analytics/controllers/player_analytics_controller.dart';
import 'package:trace64/features/imports/import_controller.dart';
import 'package:trace64/features/recap/controllers/yearly_recap_controller.dart';
import 'package:trace64/features/themes/app_theme_controller.dart';
import 'package:trace64/features/themes/theme_preferences_controller.dart';
import 'package:trace64/features/training/controllers/training_controllers.dart';
import 'package:trace64/features/training/models/training_enums.dart';
import 'package:trace64/features/training/models/training_records.dart';
import 'package:trace64/features/training/repositories/training_repository.dart';

void main() {
  test(
    'external storage revision reloads preferences and cached reports',
    () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'trace64_refresh_test_',
      );
      Hive.init(tempDir.path);
      try {
        for (final name in [
          AppConstants.accountsBox,
          AppConstants.settingsBox,
          AppConstants.gamesBox,
          AppConstants.importMetaBox,
          AppConstants.analysisBox,
          AppConstants.trainingBox,
        ]) {
          await Hive.openBox<String>(name);
        }
        final storage = LocalStorageService();
        final container = ProviderContainer(
          overrides: [localStorageProvider.overrideWithValue(storage)],
        );
        try {
          final originalAnalyticsCache = container.read(
            playerAnalyticsCacheProvider,
          );
          final originalRecapCache = container.read(yearlyRecapCacheProvider);
          final originalAccounts = container.read(
            accountsControllerProvider.notifier,
          );
          final originalBoard = container.read(
            boardCustomizationProvider.notifier,
          );
          expect(
            container.read(appThemePreferencesProvider).themeMode,
            ThemeMode.dark,
          );
          expect(container.read(trainingSessionsProvider), isEmpty);
          expect(container.read(gamesListProvider), isEmpty);
          expect(
            container.read(savedGameAnalysisProvider('lichess:g1')),
            isNull,
          );

          final date = DateTime.utc(2026, 12, 9);
          final game = ChessGame(
            id: 'lichess:g1',
            platform: ChessPlatform.lichess,
            white: const GamePlayer(username: 'White'),
            black: const GamePlayer(username: 'Black'),
            result: GameResult.whiteWin,
            pgn: '1. e4 e5 1-0',
            importedAtUtc: date,
          );
          await storage.gamesBox.put(game.id, game.toJsonString());
          await AnalysisRepository(storage: storage).saveAnalysis(
            GameAnalysis(
              gameId: game.id,
              platform: ChessPlatform.lichess,
              analyzedAtUtc: date,
              engineName: 'Stockfish',
              engineVersion: '19',
              configuration: const EngineConfiguration(depth: 12),
              moves: const [],
            ),
          );
          await TrainingRepository(storage: storage).saveSession(
            TrainingSessionRecord(
              mode: TrainingMode.mistakeReview,
              positionIds: const [],
              positionsAttempted: 0,
              correctAttempts: 0,
              alternativeAttempts: 0,
              incorrectAttempts: 0,
              totalTimeSpentMs: 0,
              completedAtUtc: date,
            ),
          );

          await storage.settingsBox.put(
            'app_theme_preferences',
            const AppThemePreferences(themeMode: ThemeMode.light)
                .toJsonString(),
          );
          container.read(localDataRevisionProvider.notifier).state++;

          expect(
            container.read(appThemePreferencesProvider).themeMode,
            ThemeMode.light,
          );
          expect(container.read(gamesListProvider), hasLength(1));
          expect(container.read(savedGameAnalysisProvider(game.id)), isNotNull);
          expect(container.read(trainingSessionsProvider), hasLength(1));
          expect(
            identical(
              container.read(playerAnalyticsCacheProvider),
              originalAnalyticsCache,
            ),
            isFalse,
          );
          expect(
            identical(
              container.read(yearlyRecapCacheProvider),
              originalRecapCache,
            ),
            isFalse,
          );
          expect(
            identical(
              container.read(accountsControllerProvider.notifier),
              originalAccounts,
            ),
            isFalse,
          );
          expect(
            identical(
              container.read(boardCustomizationProvider.notifier),
              originalBoard,
            ),
            isFalse,
          );
        } finally {
          container.dispose();
        }
      } finally {
        await Hive.close();
        await tempDir.delete(recursive: true);
      }
    },
  );
}
