import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trace64/core/constants/app_constants.dart';
import 'package:trace64/core/storage/local_storage_service.dart';
import 'package:trace64/features/accounts/account_controller.dart';
import 'package:trace64/features/onboarding/onboarding_screen.dart';

void main() {
  late Directory tempDir;
  late LocalStorageService storage;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('trace64_onboarding_test_');
    Hive.init(tempDir.path);
    await Hive.openBox<String>(AppConstants.settingsBox);
    storage = LocalStorageService();
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets('OnboardingScreen renders welcome and advances through pages', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [localStorageProvider.overrideWithValue(storage)],
        child: const MaterialApp(home: OnboardingScreen(isReplay: true)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('64Trace'), findsOneWidget);
    expect(find.text('Every game leaves a trace.'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);

    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(find.text('Your Chess Journey'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);
  });
}
