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
import 'package:trace64/features/analysis/models/engine_configuration.dart';
import 'package:trace64/features/analysis/models/game_analysis.dart';
import 'package:trace64/features/analysis/models/position_analysis_result.dart';
import 'package:trace64/features/analysis/repositories/analysis_repository.dart';
import 'package:trace64/features/imports/import_controller.dart';
import 'package:trace64/features/recap/screens/yearly_recap_screen.dart';
import 'package:trace64/features/recap/widgets/yearly_contribution_heatmap.dart';
import 'package:trace64/features/training/controllers/training_controllers.dart';
import 'package:trace64/features/training/models/training_records.dart';
import 'package:trace64/features/training/repositories/training_repository.dart';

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

class _NoOpTrainingRepo implements TrainingRepository {
  @override
  List<TrainingAttempt> getAllAttempts() => const [];
  @override
  List<TrainingSessionRecord> getAllSessions() => const [];
  @override
  TrainingPreferences getPreferences() => const TrainingPreferences();
  @override
  PositionReviewRecord? getReview(String positionId) => null;
  @override
  Map<String, PositionReviewRecord> getReviewMap() => const {};
  @override
  Future<bool> saveAttempt(TrainingAttempt attempt) async => true;
  @override
  Future<void> savePreferences(TrainingPreferences prefs) async {}
  @override
  Future<void> saveReviewRecord(PositionReviewRecord record) async {}
  @override
  Future<bool> saveSession(TrainingSessionRecord record) async => true;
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
  Future<void> pumpRecap(
    WidgetTester tester, {
    List<ChessGame> games = const [],
    Size viewport = const Size(1280, 800),
  }) async {
    await tester.binding.setSurfaceSize(viewport);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(() => appRouter.go(AppRoutes.overview));

    appRouter.go(AppRoutes.recap);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gamesListProvider.overrideWithValue(games),
          analysisRepositoryProvider.overrideWithValue(_NoOpAnalysisRepo()),
          trainingRepositoryProvider.overrideWithValue(_NoOpTrainingRepo()),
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

  testWidgets('YearlyRecapScreen shows empty state when no games exist', (
    tester,
  ) async {
    await pumpRecap(tester);
    expect(find.byType(YearlyRecapScreen), findsOneWidget);
    expect(find.textContaining('No Games in'), findsOneWidget);
  });

  testWidgets(
    'YearlyRecapScreen renders heatmap, story mode, and share card preview cleanly',
    (tester) async {
      final nowYear = DateTime.now().year;
      final games = [
        ChessGame(
          id: 'r1',
          platform: ChessPlatform.lichess,
          white: const GamePlayer(username: 'Hero', rating: 1500),
          black: const GamePlayer(username: 'Opp', rating: 1490),
          result: GameResult.whiteWin,
          playerColor: PlayerColor.white,
          timeControlCategory: TimeControlCategory.blitz,
          opening: 'Italian Game',
          eco: 'C50',
          pgn: '1. e4 e5 1-0',
          playedAtUtc: DateTime.utc(nowYear, 6, 15, 12),
          importedAtUtc: DateTime.utc(nowYear, 6, 15, 12),
        ),
      ];

      await pumpRecap(tester, games: games, viewport: const Size(1280, 800));
      expect(find.byType(YearlyContributionHeatmap), findsOneWidget);
      expect(find.text('Story Mode'), findsOneWidget);

      await tester.tap(find.text('Story Mode'));
      await tester.pumpAndSettle();
      expect(find.text('Your $nowYear in Chess'), findsOneWidget);
      await tester.tap(find.text('Exit Story'));
      await tester.pumpAndSettle();

      // Open Shareable Card preview and confirm privacy-safe rendering
      final cardBtn = find.text('Overall Yearly Stats');
      await tester.scrollUntilVisible(
        cardBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(cardBtn);
      await tester.pumpAndSettle();
      expect(find.text('Export PNG'), findsOneWidget);
      expect(find.text('Generated locally by 64Trace'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      // Mobile viewport check
      await pumpRecap(tester, games: games, viewport: const Size(390, 844));
      expect(find.byType(YearlyRecapScreen), findsOneWidget);
    },
  );
}
