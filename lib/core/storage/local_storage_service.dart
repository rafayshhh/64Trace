import 'package:hive_ce_flutter/hive_flutter.dart';

import '../constants/app_constants.dart';

/// Manages local-first persistence using Hive CE (IndexedDB on Web, binary files on Android).
class LocalStorageService {
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    await Hive.initFlutter();
    await Hive.openBox<String>(AppConstants.accountsBox);
    await Hive.openBox<String>(AppConstants.settingsBox);
    await Hive.openBox<String>(AppConstants.gamesBox);
    await Hive.openBox<String>(AppConstants.importMetaBox);
    await Hive.openBox<String>(AppConstants.analysisBox);
    await Hive.openBox<String>(AppConstants.trainingBox);
    _initialized = true;
  }

  Box<String> get accountsBox => Hive.box<String>(AppConstants.accountsBox);
  Box<String> get settingsBox => Hive.box<String>(AppConstants.settingsBox);
  Box<String> get gamesBox => Hive.box<String>(AppConstants.gamesBox);
  Box<String> get importMetaBox => Hive.box<String>(AppConstants.importMetaBox);
  Box<String> get analysisBox => Hive.box<String>(AppConstants.analysisBox);
  Box<String> get trainingBox => Hive.box<String>(AppConstants.trainingBox);

  Future<void> clearAll() async {
    await accountsBox.clear();
    await gamesBox.clear();
    await importMetaBox.clear();
    await analysisBox.clear();
    if (Hive.isBoxOpen(AppConstants.trainingBox)) {
      await trainingBox.clear();
    }
  }
}
