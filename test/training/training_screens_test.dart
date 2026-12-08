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
import 'package:trace64/features/analysis/models/move_analysis.dart';
import 'package:trace64/features/analysis/models/move_classification.dart';
import 'package:trace64/features/analysis/models/position_analysis_result.dart';
import 'package:trace64/features/analysis/models/position_evaluation.dart';
import 'package:trace64/features/analysis/repositories/analysis_repository.dart';
import 'package:trace64/features/analysis/screens/game_analyzer_screen.dart';
import 'package:trace64/features/analysis/widgets/chessboard_widget.dart';
import 'package:trace64/features/imports/import_controller.dart';
import 'package:trace64/features/training/controllers/training_controllers.dart';
import 'package:trace64/features/training/models/training_enums.dart';
import 'package:trace64/features/training/models/training_records.dart';
import 'package:trace64/features/training/repositories/training_repository.dart';
import 'package:trace64/features/training/screens/mistake_library_screen.dart';
import 'package:trace64/features/training/screens/training_center_screen.dart';
import 'package:trace64/features/training/screens/training_progress_screen.dart';
import 'package:trace64/features/training/screens/training_session_screen.dart';

const _startFen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
const _afterD4Fen =
    'rnbqkbnr/pppppppp/8/8/3P4/8/PPP1PPPP/RNBQKBNR b KQkq - 0 1';
const _afterC4Fen =
    'rnbqkbnr/pppppppp/8/8/2P5/8/PP1PPPPP/RNBQKBNR b KQkq - 0 1';
const _promoFen = 'k7/4P3/8/8/8/8/8/4K3 w - - 0 40';
const _promoAfterWrongFen = 'k7/4P3/8/8/8/8/4K3/8 b - - 1 40';

ChessGame _gameFixture({
  required String id,
  required String opening,
  required String pgn,
}) {
  return ChessGame(
    id: id,
    platform: ChessPlatform.lichess,
    white: const GamePlayer(username: 'Rafay', rating: 1650),
    black: const GamePlayer(username: 'Opponent', rating: 1640),
    result: GameResult.whiteWin,
    playerColor: PlayerColor.white,
    opening: opening,
    pgn: pgn,
    playedAtUtc: DateTime.utc(2026, 12, 6),
    importedAtUtc: DateTime.utc(2026, 12, 7),
  );
}

GameAnalysis _analysisFixture(String gameId) {
  return GameAnalysis(
    gameId: gameId,
    platform: ChessPlatform.lichess,
    analyzedAtUtc: DateTime.utc(2026, 12, 7),
    engineName: 'Stockfish 19',
    engineVersion: '19',
    configuration: const EngineConfiguration(depth: 12),
    moves: [
      MoveAnalysis(
        gameId: gameId,
        positionIndex: 1,
        ply: 1,
        moveNumber: 1,
        side: PlayerColor.white,
        fenBefore: _startFen,
        fenAfter: _afterD4Fen,
        playedMoveSan: 'd4',
        playedMoveUci: 'd2d4',
        bestMoveUci: 'e2e4',
        bestMoveSan: 'e4',
        evalBefore: const PositionEvaluation(
          whiteCp: 40,
          bestMoveUci: 'e2e4',
          depth: 12,
        ),
        evalAfter: const PositionEvaluation(whiteCp: -250, depth: 12),
        centipawnLoss: 290,
        classification: MoveClassification.blunder,
        principalVariation: const ['e2e4', 'e7e5'],
        analysisDepth: 12,
        explanation: 'Missed central initiative e4 in the opening.',
      ),
      MoveAnalysis(
        gameId: gameId,
        positionIndex: 3,
        ply: 3,
        moveNumber: 2,
        side: PlayerColor.white,
        fenBefore: _startFen,
        fenAfter: _afterC4Fen,
        playedMoveSan: 'c4',
        playedMoveUci: 'c2c4',
        bestMoveUci: 'e2e4',
        bestMoveSan: 'e4',
        evalBefore: const PositionEvaluation(
          whiteCp: 40,
          bestMoveUci: 'e2e4',
          depth: 12,
        ),
        evalAfter: const PositionEvaluation(whiteCp: -130, depth: 12),
        centipawnLoss: 170,
        classification: MoveClassification.mistake,
        principalVariation: const ['e2e4'],
        analysisDepth: 12,
        explanation: 'Second opening inaccuracy.',
      ),
    ],
    whiteAccuracy: 74.0,
    blackAccuracy: 88.0,
  );
}

class _InMemoryAnalysisRepository implements AnalysisRepository {
  _InMemoryAnalysisRepository([Map<String, GameAnalysis>? seed])
    : _analyses = Map<String, GameAnalysis>.from(seed ?? const {});

  final Map<String, GameAnalysis> _analyses;

  @override
  GameAnalysis? getAnalysis(String gameId) => _analyses[gameId];

  @override
  bool hasAnalysis(String gameId) => _analyses.containsKey(gameId);

  @override
  List<GameAnalysis> getAnalysisVariants(String gameId) =>
      _analyses[gameId] != null ? [_analyses[gameId]!] : const [];

  @override
  GameAnalysis? getAnalysisByConfiguration({
    required String gameId,
    required String engineName,
    required String engineVersion,
    required EngineConfiguration configuration,
  }) => _analyses[gameId];

  @override
  AnalysisCheckpoint? getCheckpoint(String gameId) => null;

  @override
  Future<void> saveAnalysis(
    GameAnalysis analysis, {
    bool keepVariants = true,
  }) async {
    _analyses[analysis.gameId] = analysis;
  }

  @override
  Future<void> saveCheckpoint(AnalysisCheckpoint checkpoint) async {}

  @override
  Future<void> deleteCheckpoint(String gameId) async {}

  @override
  Future<void> deleteAnalysis(String gameId) async {
    _analyses.remove(gameId);
  }

  @override
  Future<void> clearAllAnalyses() async {
    _analyses.clear();
  }
}

class _InMemoryTrainingRepository implements TrainingRepository {
  final Map<String, TrainingSessionRecord> _sessions = {};
  final Map<String, TrainingAttempt> _attempts = {};
  final Map<String, PositionReviewRecord> _reviews = {};
  TrainingPreferences _prefs = const TrainingPreferences();

  @override
  List<TrainingSessionRecord> getAllSessions() =>
      _sessions.values.toList()
        ..sort((a, b) => b.completedAtUtc.compareTo(a.completedAtUtc));

  @override
  Future<bool> saveSession(TrainingSessionRecord record) async {
    if (_sessions.containsKey(record.sessionId)) return false;
    _sessions[record.sessionId] = record;
    return true;
  }

  @override
  List<TrainingAttempt> getAllAttempts() =>
      _attempts.values.toList()
        ..sort((a, b) => b.attemptedAtUtc.compareTo(a.attemptedAtUtc));

  @override
  Future<bool> saveAttempt(TrainingAttempt attempt) async {
    if (_attempts.containsKey(attempt.attemptId)) return false;
    _attempts[attempt.attemptId] = attempt;
    return true;
  }

  @override
  Map<String, PositionReviewRecord> getReviewMap() =>
      Map<String, PositionReviewRecord>.unmodifiable(_reviews);

  @override
  PositionReviewRecord? getReview(String positionId) => _reviews[positionId];

  @override
  Future<void> saveReviewRecord(PositionReviewRecord record) async {
    _reviews[record.positionId] = record;
  }

  @override
  TrainingPreferences getPreferences() => _prefs;

  @override
  Future<void> savePreferences(TrainingPreferences prefs) async {
    _prefs = prefs;
  }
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

void main() {
  Future<void> settle(WidgetTester tester) => tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 3),
  );

  Future<void> pumpAppAt(
    WidgetTester tester,
    String initialRoute, {
    List<ChessGame> games = const [],
    _InMemoryAnalysisRepository? analysisRepo,
    _InMemoryTrainingRepository? trainingRepo,
    Size viewport = const Size(1280, 800),
  }) async {
    await tester.binding.setSurfaceSize(viewport);
    addTearDown(() => tester.binding.setSurfaceSize(null));

    appRouter.go(initialRoute);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gamesListProvider.overrideWithValue(games),
          analysisRepositoryProvider.overrideWithValue(
            analysisRepo ?? _InMemoryAnalysisRepository(),
          ),
          trainingRepositoryProvider.overrideWithValue(
            trainingRepo ?? _InMemoryTrainingRepository(),
          ),
          accountsControllerProvider.overrideWith(
            (_) => _NoOpAccountsController(),
          ),
          analysisControllerProvider.overrideWith(
            (ref) => _IdleAnalysisController(ref),
          ),
          trainingLiveEngineProvider.overrideWithValue(null),
        ],
        child: MaterialApp.router(
          theme: AppTheme.dark,
          routerConfig: appRouter,
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets(
    'TrainingCenterScreen shows empty state when no analyzed games exist',
    (tester) async {
      await pumpAppAt(tester, AppRoutes.training);

      expect(find.text('Review & Training Center'), findsOneWidget);
      expect(find.text('No Games Imported Yet'), findsOneWidget);
      expect(find.text('Go to Games'), findsOneWidget);
    },
  );

  testWidgets(
    'TrainingCenterScreen displays grounded metrics & MistakeLibraryScreen jumps to Analyzer at exact ply',
    (tester) async {
      final game = _gameFixture(
        id: 'train_g1',
        opening: 'Italian Game',
        pgn: '1. d4 d5 2. c4 e6 1-0',
      );
      final analysisRepo = _InMemoryAnalysisRepository({
        game.id: _analysisFixture(game.id),
      });

      await pumpAppAt(
        tester,
        AppRoutes.training,
        games: [game],
        analysisRepo: analysisRepo,
      );

      expect(find.text('Analyzed Games'), findsOneWidget);
      expect(find.text('Mistake Library (2)'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Opening Mistakes (First 10 Moves)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.textContaining('Opening Mistakes (First 10 Moves)'),
        findsOneWidget,
      );

      final libraryBtn = find.text('Mistake Library (2)');
      await tester.scrollUntilVisible(
        libraryBtn,
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(libraryBtn);
      await settle(tester);

      expect(find.byType(MistakeLibraryScreen), findsOneWidget);
      expect(find.text('1. d4'), findsOneWidget);
      expect(find.text('2. c4'), findsOneWidget);

      await tester.tap(find.text('Open in Analyzer').first);
      await settle(tester);

      expect(find.byType(GameAnalyzerScreen), findsOneWidget);
      expect(find.text('1/2'), findsNothing);
    },
  );

  testWidgets(
    'TrainingSessionScreen hides answer prior to attempt, accepts legal move, completes summary, and populates Progress',
    (tester) async {
      final game = _gameFixture(
        id: 'train_g2',
        opening: 'King Pawn Opening',
        pgn: '1. d4 d5 2. c4 e6 1-0',
      );
      final analysisRepo = _InMemoryAnalysisRepository({
        game.id: _analysisFixture(game.id),
      });
      final trainingRepo = _InMemoryTrainingRepository();

      await pumpAppAt(
        tester,
        AppRoutes.training,
        games: [game],
        analysisRepo: analysisRepo,
        trainingRepo: trainingRepo,
      );

      final trainButtons = find.widgetWithText(FilledButton, 'Train');
      await tester.tap(trainButtons.first);
      await settle(tester);

      expect(find.byType(TrainingSessionScreen), findsOneWidget);
      expect(find.text('Find a stronger move for White'), findsOneWidget);

      // Answer & engine best line must NOT be revealed prior to attempting.
      expect(find.textContaining('Engine Best:'), findsNothing);
      expect(find.textContaining('Recommended Line:'), findsNothing);

      // Tap e2 (rank 1 * 8 + file 4 = 12), then e4 (rank 3 * 8 + file 4 = 28).
      await tester.tap(find.byKey(const ValueKey('square_12')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('square_28')));
      await settle(tester);

      expect(find.textContaining('Best Move · e4'), findsOneWidget);
      expect(find.textContaining('Engine Best: e4'), findsOneWidget);

      // Advance to position 2 and finish via Reveal -> Complete Session.
      await tester.tap(find.text('Next Position'));
      await settle(tester);
      await tester.tap(find.text('Reveal Answer'));
      await settle(tester);
      await tester.tap(find.text('Complete Session'));
      await settle(tester);

      expect(find.text('Session Summary'), findsOneWidget);
      expect(
        find.textContaining('Positions attempted: 2 of 2 · Time: '),
        findsOneWidget,
      );
      expect(trainingRepo.getAllSessions(), hasLength(1));
      expect(trainingRepo.getAllAttempts(), hasLength(2));

      await tester.tap(find.text('View Progress'));
      await settle(tester);

      expect(find.byType(TrainingProgressScreen), findsOneWidget);
      expect(find.text('Completed Sessions'), findsOneWidget);
      expect(find.text('Recent Training Activity'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Session History'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Session History'), findsOneWidget);
    },
  );

  testWidgets(
    'TrainingSessionScreen handles pawn promotion cleanly on mobile viewport',
    (tester) async {
      final promoGame = _gameFixture(
        id: 'promo_g1',
        opening: 'Endgame Study',
        pgn: '[SetUp "1"]\n[FEN "$_promoFen"]\n\n40. Ke2 1-0',
      );
      final promoAnalysis = GameAnalysis(
        gameId: promoGame.id,
        platform: ChessPlatform.lichess,
        analyzedAtUtc: DateTime.utc(2026, 12, 7),
        engineName: 'Stockfish 19',
        engineVersion: '19',
        configuration: const EngineConfiguration(depth: 12),
        moves: [
          MoveAnalysis(
            gameId: promoGame.id,
            positionIndex: 1,
            ply: 1,
            moveNumber: 40,
            side: PlayerColor.white,
            fenBefore: _promoFen,
            fenAfter: _promoAfterWrongFen,
            playedMoveSan: 'Ke2',
            playedMoveUci: 'e1e2',
            bestMoveUci: 'e7e8q',
            bestMoveSan: 'e8=Q+',
            evalBefore: const PositionEvaluation(
              whiteMateIn: 2,
              bestMoveUci: 'e7e8q',
              depth: 12,
            ),
            evalAfter: const PositionEvaluation(whiteCp: 40, depth: 12),
            centipawnLoss: 900,
            classification: MoveClassification.missedWin,
            forcedMateAvailable: true,
            forcedMateMissed: true,
            principalVariation: const ['e7e8q'],
            analysisDepth: 12,
          ),
        ],
      );

      await pumpAppAt(
        tester,
        AppRoutes.training,
        games: [promoGame],
        analysisRepo: _InMemoryAnalysisRepository({
          promoGame.id: promoAnalysis,
        }),
        viewport: const Size(390, 844),
      );

      final controller = ProviderScope.containerOf(
        tester.element(find.byType(TrainingCenterScreen)),
      ).read(trainingSessionControllerProvider.notifier);
      controller.startSession(mode: TrainingMode.missedOpportunities);
      expect(
        ProviderScope.containerOf(
          tester.element(find.byType(TrainingCenterScreen)),
        ).read(trainingSessionControllerProvider).queue,
        hasLength(1),
      );
      appRouter.go(AppRoutes.trainingSession);
      await settle(tester);
      expect(find.byType(TrainingSessionScreen), findsOneWidget);
      expect(find.byType(ChessboardWidget), findsOneWidget);

      // Select e7 (rank 6 * 8 + 4 = 52) and tap e8 (rank 7 * 8 + 4 = 60).
      await tester.tap(find.byKey(const ValueKey('square_52')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('square_60')));
      await settle(tester);

      expect(find.text('Choose Promotion Piece'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('promote_queen')));
      await settle(tester);

      expect(find.textContaining('Best Move · e8=Q+'), findsOneWidget);
    },
  );
}

class _IdleAnalysisController extends AnalysisController {
  _IdleAnalysisController(super.ref);
}
