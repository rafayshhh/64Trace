import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/responsive_shell.dart';
import '../../data/models/chess_game.dart';
import '../../features/activity/activity_screen.dart';
import '../../features/analysis/screens/game_analyzer_screen.dart';
import '../../features/analytics/screens/player_analytics_screen.dart';
import '../../features/games/games_screen.dart';
import '../../features/imports/import_controller.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/overview/overview_screen.dart';
import '../../features/player_explorer/player_explorer_screen.dart';
import '../../features/ratings/ratings_screen.dart';
import '../../features/recap/screens/yearly_recap_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/themes/app_theme_controller.dart';
import '../../features/themes/board_theme_screen.dart';
import '../../features/training/screens/mistake_library_screen.dart';
import '../../features/training/screens/training_center_screen.dart';
import '../../features/training/screens/training_progress_screen.dart';
import '../../features/training/screens/training_session_screen.dart';

abstract final class AppRoutes {
  static const String overview = '/overview';
  static const String activity = '/activity';
  static const String games = '/games';
  static const String training = '/training';
  static const String trainingMistakes = '/training/mistakes';
  static const String trainingSession = '/training/session';
  static const String trainingProgress = '/training/progress';
  static const String ratings = '/ratings';
  static const String settings = '/settings';
  static const String analytics = '/analytics';
  static const String recap = '/recap';
  static const String explorer = '/explorer';
  static const String themes = '/themes';
  static const String onboarding = '/onboarding';
  static const String analyzer = '/analyzer/:gameId';

  static String analyzerFor(String gameId, {int? ply}) {
    final base = '/analyzer/${Uri.encodeComponent(gameId)}';
    return ply != null ? '$base?ply=$ply' : base;
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return createAppRouter(
    isOnboardingCompleted: () =>
        ref.read(appThemePreferencesProvider).onboardingCompleted,
  );
});

final appRouter = createAppRouter(isOnboardingCompleted: () => true);

GoRouter createAppRouter({required bool Function() isOnboardingCompleted}) =>
    GoRouter(
      initialLocation: AppRoutes.overview,
      redirect: (context, state) {
        final completed = isOnboardingCompleted();
        final onOnboarding = state.matchedLocation == AppRoutes.onboarding;
        final isReplay = state.uri.queryParameters['replay'] == 'true';
        if (!completed && !onOnboarding) {
          return AppRoutes.onboarding;
        }
        if (completed && onOnboarding && !isReplay) {
          return AppRoutes.overview;
        }
        return null;
      },
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) {
            return ResponsiveShell(navigationShell: navigationShell);
          },
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.overview,
                  builder: (context, state) => const OverviewScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.activity,
                  builder: (context, state) => const ActivityScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.games,
                  builder: (context, state) => const GamesScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.training,
                  builder: (context, state) => const TrainingCenterScreen(),
                  routes: [
                    GoRoute(
                      path: 'mistakes',
                      builder: (context, state) => const MistakeLibraryScreen(),
                    ),
                    GoRoute(
                      path: 'session',
                      builder: (context, state) =>
                          const TrainingSessionScreen(),
                    ),
                    GoRoute(
                      path: 'progress',
                      builder: (context, state) =>
                          const TrainingProgressScreen(),
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.ratings,
                  builder: (context, state) => const RatingsScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.settings,
                  builder: (context, state) => const SettingsScreen(),
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: AppRoutes.analytics,
          builder: (context, state) => const PlayerAnalyticsScreen(),
        ),
        GoRoute(
          path: AppRoutes.recap,
          builder: (context, state) => const YearlyRecapScreen(),
        ),
        GoRoute(
          path: AppRoutes.explorer,
          builder: (context, state) => const PlayerExplorerScreen(),
        ),
        GoRoute(
          path: AppRoutes.themes,
          builder: (context, state) => const BoardThemeScreen(),
        ),
        GoRoute(
          path: AppRoutes.analyzer,
          builder: (context, state) {
            final extraGame = state.extra is ChessGame
                ? state.extra! as ChessGame
                : null;
            final rawId = state.pathParameters['gameId'] ?? '';
            final gameId = Uri.decodeComponent(rawId);
            final initialPly =
                int.tryParse(state.uri.queryParameters['ply'] ?? '') ?? 0;

            if (extraGame != null) {
              return GameAnalyzerScreen(
                game: extraGame,
                initialPositionIndex: initialPly,
              );
            }

            return Consumer(
              builder: (context, ref, _) {
                final games = ref.watch(gamesListProvider);
                final matched = games.where((g) => g.id == gameId).firstOrNull;
                if (matched != null) {
                  return GameAnalyzerScreen(
                    game: matched,
                    initialPositionIndex: initialPly,
                  );
                }
                return Scaffold(
                  appBar: AppBar(title: const Text('Game Analyzer')),
                  body: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Game not found in local archive.'),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () => context.go(AppRoutes.games),
                          child: const Text('Back to Games'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
        GoRoute(
          path: AppRoutes.onboarding,
          builder: (context, state) => OnboardingScreen(
            isReplay: state.uri.queryParameters['replay'] == 'true',
          ),
        ),
      ],
    );
