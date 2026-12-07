import 'package:go_router/go_router.dart';

import '../../core/widgets/responsive_shell.dart';
import '../../features/activity/activity_screen.dart';
import '../../features/games/games_screen.dart';
import '../../features/overview/overview_screen.dart';
import '../../features/ratings/ratings_screen.dart';
import '../../features/settings/settings_screen.dart';

abstract final class AppRoutes {
  static const String overview = '/overview';
  static const String activity = '/activity';
  static const String games = '/games';
  static const String ratings = '/ratings';
  static const String settings = '/settings';
}

final appRouter = GoRouter(
  initialLocation: AppRoutes.overview,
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
  ],
);
