import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/routing/app_router.dart';
import 'app/theme/app_theme.dart';
import 'core/constants/app_constants.dart';
import 'core/storage/local_storage_service.dart';
import 'features/accounts/account_controller.dart';
import 'features/themes/app_theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storage = LocalStorageService();
  await storage.init();

  runApp(
    ProviderScope(
      overrides: [localStorageProvider.overrideWithValue(storage)],
      child: const Trace64App(),
    ),
  );
}

class Trace64App extends ConsumerWidget {
  const Trace64App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themePrefs = ref.watch(appThemePreferencesProvider);
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(
        themePrefs.themePreset,
        Brightness.light,
        density: themePrefs.density,
        reducedMotion: themePrefs.reducedMotion,
      ),
      darkTheme: AppTheme.buildTheme(
        themePrefs.themePreset,
        Brightness.dark,
        density: themePrefs.density,
        reducedMotion: themePrefs.reducedMotion,
      ),
      themeMode: themePrefs.themeMode,
      routerConfig: router,
    );
  }
}
