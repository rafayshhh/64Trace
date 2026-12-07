import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trace64/app/routing/app_router.dart';
import 'package:trace64/app/theme/app_theme.dart';
import 'package:trace64/data/models/chess_game.dart';
import 'package:trace64/data/models/game_player.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/features/accounts/account_controller.dart';
import 'package:trace64/features/analysis/controllers/analysis_controller.dart';
import 'package:trace64/features/analysis/models/game_analysis.dart';
import 'package:trace64/features/analysis/repositories/analysis_repository.dart';
import 'package:trace64/features/analysis/models/engine_configuration.dart';
import 'package:trace64/features/analysis/models/position_analysis_result.dart';
import 'package:trace64/features/analytics/screens/player_analytics_screen.dart';
import 'package:trace64/features/imports/import_controller.dart';

class _NoOpAnalysisRepo implements AnalysisRepository {
  @override
  Future<void> clearAllAnalyses() async {}
  @override
  Future<void> deleteAnalysis(String gameId) async {}
  @override
  Future<void> deleteCheckpoint(String gameId) async {}
  @override
  List<GameAnalysis> getAnalysisVariants(String gameId) => const [];
  @override
  GameAnalysis? getAnalysis(String gameId) => null;
  @override
  GameAnalysis? getAnalysisByConfiguration({
    required String gameId,
    required String engineName,
    required String engineVersion,
    required EngineConfiguration configuration,
  }) => null;
  @override
  AnalysisCheckpoint? getCheckpoint(String gameId) => null;
  @override
  bool hasAnalysis(String gameId) => false;
  @override
  Future<void> saveAnalysis(
    GameAnalysis analysis, {
    bool keepVariants = false,
  }) async {}
  @override
  Future<void> saveCheckpoint(AnalysisCheckpoint checkpoint) async {}
}

class _NoOpAccountsController extends StateNotifier<AccountsState>
    implements AccountsController {
  _NoOpAccountsController() : super(const AccountsState());
  @override
  Future<void> clearAllLocalData() async {}
  @override
  Future<bool> connect(ChessPlatform platform, String username) async => true;
  @override
  Future<void> disconnect(ChessPlatform platform) async {}
}

class _IdleAnalysisController extends AnalysisController {
  _IdleAnalysisController(super.ref);
}

void main() {
  Future<void> pumpAnalytics(
    WidgetTester tester, {
    List<ChessGame> games = const [],
    Size viewport = const Size(1280, 800),
  }) async {
    await tester.binding.setSurfaceSize(viewport);
    addTearDown(() => tester.binding.setSurfaceSize(null));

    appRouter.go(AppRoutes.analytics);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gamesListProvider.overrideWithValue(games),
          analysisRepositoryProvider.overrideWithValue(_NoOpAnalysisRepo()),
          accountsControllerProvider.overrideWith(
            (_) => _NoOpAccountsController(),
          ),
          analysisControllerProvider.overrideWith(
            (ref) => _IdleAnalysisController(ref),
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.dark,
          routerConfig: appRouter,
        ),
      ),
    );
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 3),
    );
  }

  testWidgets('PlayerAnalyticsScreen shows empty state when no games exist', (
    tester,
  ) async {
    await pumpAnalytics(tester);
    expect(find.byType(PlayerAnalyticsScreen), findsOneWidget);
    expect(find.text('No Matching Games'), findsOneWidget);
  });

  testWidgets(
    'PlayerAnalyticsScreen renders desktop & mobile layouts and filters by platform',
    (tester) async {
      final games = [
        ChessGame(
          id: 'li_1',
          platform: ChessPlatform.lichess,
          white: const GamePlayer(username: 'Hero', rating: 1500),
          black: const GamePlayer(username: 'Opp', rating: 1490),
          result: GameResult.whiteWin,
          playerColor: PlayerColor.white,
          timeControlCategory: TimeControlCategory.blitz,
          opening: 'Italian Game',
          eco: 'C50',
          pgn: '1. e4 e5 1-0',
          playedAtUtc: DateTime.utc(2026, 12, 6),
          importedAtUtc: DateTime.utc(2026, 12, 7),
        ),
        ChessGame(
          id: 'cc_1',
          platform: ChessPlatform.chessCom,
          white: const GamePlayer(username: 'Opp2', rating: 1250),
          black: const GamePlayer(username: 'Hero', rating: 1240),
          result: GameResult.whiteWin,
          playerColor: PlayerColor.black,
          timeControlCategory: TimeControlCategory.rapid,
          opening: 'French Defense',
          eco: 'C00',
          pgn: '1. e4 e6 1-0',
          playedAtUtc: DateTime.utc(2026, 12, 5),
          importedAtUtc: DateTime.utc(2026, 12, 7),
        ),
      ];

      await pumpAnalytics(
        tester,
        games: games,
        viewport: const Size(1280, 800),
      );
      expect(find.text('Player Analytics'), findsOneWidget);
      expect(
        find.text('Rating Intelligence (Strictly Separated)'),
        findsOneWidget,
      );

      await tester.tap(find.text('Lichess Only'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Source: Lichess Only'), findsOneWidget);

      // Mobile viewport check
      await pumpAnalytics(tester, games: games, viewport: const Size(390, 844));
      expect(find.byType(PlayerAnalyticsScreen), findsOneWidget);
    },
  );
}
