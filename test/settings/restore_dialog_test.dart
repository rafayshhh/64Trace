import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trace64/core/storage/local_storage_service.dart';
import 'package:trace64/data/repositories/game_repository.dart';
import 'package:trace64/data/services/backup_service.dart';
import 'package:trace64/features/accounts/account_controller.dart';
import 'package:trace64/features/settings/settings_screen.dart';
import 'package:trace64/features/imports/import_games_sheet.dart';

import '../import_controller_test.dart' show Accounts;

class DelayedBackup extends BackupService {
  DelayedBackup()
    : super(
        storage: LocalStorageService(),
        gameRepository: GameRepository(storage: LocalStorageService()),
      );
  final result = Completer<BackupRestoreResult>();
  int calls = 0;
  @override
  Future<BackupRestoreResult> restoreJsonBackup(
    String rawJson, {
    BackupRestoreMode mode = BackupRestoreMode.merge,
  }) {
    calls++;
    return result.future;
  }
}

void main() {
  testWidgets('import sheet fits a small phone with larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountsControllerProvider.overrideWith((ref) => Accounts()),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showImportGamesSheet(context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Full Archive'));
    await tester.pumpAndSettle();
    expect(find.textContaining('complete public history'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'restore disables duplicate submissions and dismissal until complete',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final service = DelayedBackup();
      final container = ProviderContainer(
        overrides: [
          accountsControllerProvider.overrideWith((ref) => Accounts()),
          backupServiceProvider.overrideWithValue(service),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.tap(find.text('Import Local Backup'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '{"schemaVersion":1}');
      await tester.tap(find.text('Merge & Restore'));
      await tester.pump();
      expect(find.text('Restoring…'), findsOneWidget);
      await tester.tap(find.text('Restoring…'));
      await tester.tap(find.text('Cancel'));
      await tester.tapAt(const Offset(5, 5));
      await tester.pump();
      expect(service.calls, 1);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(container.read(localDataMutationProvider), isTrue);
      service.result.complete(
        const BackupRestoreResult(
          restoredGames: 0,
          skippedDuplicates: 0,
          restoredAccounts: 0,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(container.read(localDataMutationProvider), isFalse);
      expect(container.read(localDataRevisionProvider), 1);
    },
  );
}
