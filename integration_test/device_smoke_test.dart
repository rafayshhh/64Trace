import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trace64/app/routing/app_router.dart';
import 'package:trace64/core/constants/app_constants.dart';
import 'package:trace64/core/storage/local_storage_service.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/data/services/lichess_api_service.dart';
import 'package:trace64/data/services/pgn_parser_service.dart';
import 'package:trace64/data/services/backup_service.dart';
import 'package:trace64/features/accounts/account_controller.dart';
import 'package:trace64/features/imports/import_controller.dart';
import 'package:trace64/features/analysis/controllers/analysis_controller.dart';
import 'package:trace64/features/analysis/models/engine_configuration.dart';
import 'package:trace64/features/analysis/models/analysis_progress.dart';
import 'package:trace64/features/themes/app_theme_controller.dart';
import 'package:trace64/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Pixel 8 real engine, public import, navigation and isolated restore',
    (tester) async {
      final directory = await Directory.systemTemp.createTemp(
        'trace64_device_test_',
      );
      Hive.init(directory.path);
      final names = [
        AppConstants.accountsBox,
        AppConstants.settingsBox,
        AppConstants.gamesBox,
        AppConstants.importMetaBox,
        AppConstants.analysisBox,
        AppConstants.trainingBox,
      ];
      for (final name in names) {
        await Hive.openBox<String>(name);
      }
      final storage = LocalStorageService();
      final container = ProviderContainer(
        overrides: [localStorageProvider.overrideWithValue(storage)],
      );
      try {
        await container
            .read(appThemePreferencesProvider.notifier)
            .setOnboardingCompleted(true);
        final pg = const PgnParserService()
            .parseMultiGamePgn(
              rawPgn: '[Site "https://lichess.org/devicefixture"]\n[White "hero"]\n[Black "opponent"]\n[UTCDate "2026.12.09"]\n[Result "0-1"]\n\n1. f3 e5 2. g4 Qh4# 0-1',
              platform: ChessPlatform.lichess,
              linkedUsername: 'hero',
            )
            .games
            .single;
        final repo = container.read(gameRepositoryProvider);
        await repo.saveGames([pg]);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const Trace64App(),
          ),
        );
        await tester.pumpAndSettle();
        final router = container.read(appRouterProvider);
        for (final route in [
          AppRoutes.games,
          AppRoutes.activity,
          AppRoutes.training,
          AppRoutes.ratings,
          AppRoutes.analytics,
          AppRoutes.recap,
          AppRoutes.settings,
          AppRoutes.themes,
        ]) {
          router.go(route);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        await container
            .read(appThemePreferencesProvider.notifier)
            .setThemeMode(ThemeMode.light);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await container
            .read(appThemePreferencesProvider.notifier)
            .setThemeMode(ThemeMode.dark);
        container.read(analysisConfigProvider.notifier).state =
            const EngineConfiguration(depth: 8, movetimeMs: 250);
        await container
            .read(analysisControllerProvider.notifier)
            .analyzeGame(pg);
        expect(
          container.read(analysisControllerProvider).status,
          AnalysisStatus.completed,
        );
        router.go(AppRoutes.analyzerFor(pg.id));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (final route in [
          AppRoutes.training,
          AppRoutes.trainingMistakes,
          AppRoutes.trainingProgress,
          AppRoutes.analytics,
          AppRoutes.recap,
        ]) {
          router.go(route);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        final liveGames = await LichessApiService()
            .streamPublicGames('DrNykterstein', max: 2)
            .toList();
        expect(liveGames.length, 2);
        final backup = BackupService(storage: storage, gameRepository: repo);
        final exported = backup.exportJsonBackup();
        await storage.clearAll();
        await backup.restoreJsonBackup(
          exported,
          mode: BackupRestoreMode.replace,
        );
        container.read(localDataRevisionProvider.notifier).state++;
        expect(container.read(gamesListProvider).length, 1);
        expect(container.read(savedGameAnalysisProvider(pg.id)), isNotNull);
        router.go(AppRoutes.settings);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      } finally {
        container.dispose();
        await Hive.close();
        await directory.delete(recursive: true);
      }
    },
  );
}
