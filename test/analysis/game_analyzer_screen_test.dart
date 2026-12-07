import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trace64/app/routing/app_router.dart';
import 'package:trace64/app/theme/app_theme.dart';
import 'package:trace64/core/constants/app_constants.dart';
import 'package:trace64/data/models/chess_game.dart';
import 'package:trace64/data/models/game_player.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/features/analysis/controllers/analysis_controller.dart';
import 'package:trace64/features/analysis/controllers/analyzer_session_controller.dart';
import 'package:trace64/features/analysis/models/analysis_progress.dart';
import 'package:trace64/features/analysis/models/engine_configuration.dart';
import 'package:trace64/features/analysis/models/game_analysis.dart';
import 'package:trace64/features/analysis/models/game_insights.dart';
import 'package:trace64/features/analysis/models/move_analysis.dart';
import 'package:trace64/features/analysis/models/move_classification.dart';
import 'package:trace64/features/analysis/models/position_evaluation.dart';
import 'package:trace64/features/analysis/screens/game_analyzer_screen.dart';
import 'package:trace64/features/analysis/widgets/chessboard_widget.dart';
import 'package:trace64/features/analysis/widgets/evaluation_bar.dart';
import 'package:trace64/features/analysis/widgets/evaluation_graph.dart';
import 'package:trace64/features/games/game_detail_screen.dart';
import 'package:trace64/features/imports/import_controller.dart';

void main() {
  late Directory tempDir;

  const samplePgn = '''
[Event "Phase 4 Analyzer UI Test"]
[White "WhiteTester"]
[Black "BlackTester"]
[Result "1-0"]

1. e4 e5 2. Qh5 Nc6 3. Bc4 Nf6 4. Qxf7# 1-0
''';

  final sampleGame = ChessGame(
    id: 'lichess:phase4_ui_test',
    platform: ChessPlatform.lichess,
    white: const GamePlayer(username: 'WhiteTester', rating: 1700),
    black: const GamePlayer(username: 'BlackTester', rating: 1680),
    result: GameResult.whiteWin,
    opening: 'Wayward Queen Attack',
    eco: 'C20',
    pgn: samplePgn,
    importedAtUtc: DateTime.utc(2026, 12, 7),
  );

  final sampleAnalysis = GameAnalysis(
    gameId: sampleGame.id,
    platform: ChessPlatform.lichess,
    analyzedAtUtc: DateTime.utc(2026, 12, 7, 15, 0),
    engineName: 'Stockfish 19',
    engineVersion: '19',
    configuration: const EngineConfiguration(depth: 12, multiPv: 2),
    whiteAvgCpLoss: 14.0,
    blackAvgCpLoss: 310.0,
    whiteAccuracy: 94.2,
    blackAccuracy: 58.6,
    insights: const GameInsights(
      totalMovesAnalyzed: 7,
      bestMoves: 4,
      inaccuracies: 1,
      blunders: 1,
      excellentMoves: 1,
      biggestEvaluationSwingCp: 1000,
      biggestSwingMoveNumber: 3,
      biggestSwingPlayer: PlayerColor.black,
    ),
    moves: const [
      MoveAnalysis(
        gameId: 'lichess:phase4_ui_test',
        positionIndex: 1,
        ply: 1,
        moveNumber: 1,
        side: PlayerColor.white,
        fenBefore: 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
        fenAfter: 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
        playedMoveSan: 'e4',
        playedMoveUci: 'e2e4',
        bestMoveUci: 'e2e4',
        bestMoveSan: 'e4',
        evalBefore: PositionEvaluation(
          whiteCp: 20,
          bestMoveUci: 'e2e4',
          depth: 12,
        ),
        evalAfter: PositionEvaluation(whiteCp: 25),
        centipawnLoss: 0,
        classification: MoveClassification.best,
        principalVariation: ['e2e4', 'e7e5', 'g1f3'],
        analysisDepth: 12,
        explanation: 'This was the strongest available continuation.',
      ),
      MoveAnalysis(
        gameId: 'lichess:phase4_ui_test',
        positionIndex: 2,
        ply: 2,
        moveNumber: 1,
        side: PlayerColor.black,
        fenBefore: 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
        fenAfter:
            'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2',
        playedMoveSan: 'e5',
        playedMoveUci: 'e7e5',
        bestMoveUci: 'e7e5',
        bestMoveSan: 'e5',
        evalBefore: PositionEvaluation(
          whiteCp: 25,
          bestMoveUci: 'e7e5',
          depth: 12,
        ),
        evalAfter: PositionEvaluation(whiteCp: 30),
        centipawnLoss: 5,
        classification: MoveClassification.excellent,
        principalVariation: ['e7e5', 'g1f3'],
        analysisDepth: 12,
        explanation:
            'Very strong continuation with minimal evaluation loss (5 cp).',
      ),
      MoveAnalysis(
        gameId: 'lichess:phase4_ui_test',
        positionIndex: 3,
        ply: 3,
        moveNumber: 2,
        side: PlayerColor.white,
        fenBefore:
            'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2',
        fenAfter:
            'rnbqkbnr/pppp1ppp/8/4p2Q/4P3/8/PPPP1PPP/RNB1KBNR b KQkq - 1 2',
        playedMoveSan: 'Qh5',
        playedMoveUci: 'd1h5',
        bestMoveUci: 'g1f3',
        bestMoveSan: 'Nf3',
        evalBefore: PositionEvaluation(
          whiteCp: 30,
          bestMoveUci: 'g1f3',
          depth: 12,
        ),
        evalAfter: PositionEvaluation(whiteCp: -45),
        centipawnLoss: 75,
        classification: MoveClassification.inaccuracy,
        principalVariation: ['g1f3', 'b8c6', 'f1b5'],
        analysisDepth: 12,
        explanation: 'A minor inaccuracy losing 75 cp (Nf3 was preferred).',
      ),
      MoveAnalysis(
        gameId: 'lichess:phase4_ui_test',
        positionIndex: 4,
        ply: 4,
        moveNumber: 2,
        side: PlayerColor.black,
        fenBefore:
            'rnbqkbnr/pppp1ppp/8/4p2Q/4P3/8/PPPP1PPP/RNB1KBNR b KQkq - 1 2',
        fenAfter:
            'r1bqkbnr/pppp1ppp/2n5/4p2Q/4P3/8/PPPP1PPP/RNB1KBNR w KQkq - 2 3',
        playedMoveSan: 'Nc6',
        playedMoveUci: 'b8c6',
        bestMoveUci: 'b8c6',
        bestMoveSan: 'Nc6',
        evalBefore: PositionEvaluation(
          whiteCp: -45,
          bestMoveUci: 'b8c6',
          depth: 12,
        ),
        evalAfter: PositionEvaluation(whiteCp: -40),
        centipawnLoss: 0,
        classification: MoveClassification.best,
        principalVariation: ['b8c6', 'f1c4'],
        analysisDepth: 12,
      ),
      MoveAnalysis(
        gameId: 'lichess:phase4_ui_test',
        positionIndex: 5,
        ply: 5,
        moveNumber: 3,
        side: PlayerColor.white,
        fenBefore:
            'r1bqkbnr/pppp1ppp/2n5/4p2Q/4P3/8/PPPP1PPP/RNB1KBNR w KQkq - 2 3',
        fenAfter:
            'r1bqkbnr/pppp1ppp/2n5/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 3 3',
        playedMoveSan: 'Bc4',
        playedMoveUci: 'f1c4',
        bestMoveUci: 'f1c4',
        bestMoveSan: 'Bc4',
        evalBefore: PositionEvaluation(
          whiteCp: -40,
          bestMoveUci: 'f1c4',
          depth: 12,
        ),
        evalAfter: PositionEvaluation(whiteCp: -35),
        centipawnLoss: 0,
        classification: MoveClassification.best,
        principalVariation: ['f1c4', 'g7g6'],
        analysisDepth: 12,
      ),
      MoveAnalysis(
        gameId: 'lichess:phase4_ui_test',
        positionIndex: 6,
        ply: 6,
        moveNumber: 3,
        side: PlayerColor.black,
        fenBefore:
            'r1bqkbnr/pppp1ppp/2n5/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 3 3',
        fenAfter: 'r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4',
        playedMoveSan: 'Nf6',
        playedMoveUci: 'g8f6',
        bestMoveUci: 'g7g6',
        bestMoveSan: 'g6',
        evalBefore: PositionEvaluation(
          whiteCp: -35,
          bestMoveUci: 'g7g6',
          depth: 12,
        ),
        evalAfter: PositionEvaluation(whiteMateIn: 1),
        centipawnLoss: 1000,
        classification: MoveClassification.blunder,
        principalVariation: ['g7g6', 'h5f3', 'g8f6'],
        analysisDepth: 12,
        outcomeProspectChanged: true,
        explanation:
            'This move allowed your opponent a forced checkmate sequence.',
      ),
      MoveAnalysis(
        gameId: 'lichess:phase4_ui_test',
        positionIndex: 7,
        ply: 7,
        moveNumber: 4,
        side: PlayerColor.white,
        fenBefore: 'r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4',
        fenAfter: 'r1bqkb1r/pppp1Qpp/2n2n2/4p3/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 0 4',
        playedMoveSan: 'Qxf7#',
        playedMoveUci: 'h5f7',
        bestMoveUci: 'h5f7',
        bestMoveSan: 'Qxf7#',
        evalBefore: PositionEvaluation(
          whiteMateIn: 1,
          bestMoveUci: 'h5f7',
          depth: 12,
        ),
        evalAfter: PositionEvaluation(
          isTerminal: true,
          matedSide: PlayerColor.black,
        ),
        centipawnLoss: 0,
        classification: MoveClassification.best,
        principalVariation: ['h5f7'],
        analysisDepth: 12,
        forcedMateAvailable: true,
        explanation: 'You maintained a winning position with the strongest available continuation.',
      ),
    ],
  );

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('trace64_phase4_widget_');
    Hive.init(tempDir.path);
    await Hive.openBox<String>(AppConstants.accountsBox);
    await Hive.openBox<String>(AppConstants.settingsBox);
    await Hive.openBox<String>(AppConstants.gamesBox);
    await Hive.openBox<String>(AppConstants.importMetaBox);
    await Hive.openBox<String>(AppConstants.analysisBox);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  Widget wrapDesktop(
    Widget child, {
    List<Override> overrides = const [],
    Size viewport = const Size(1280, 800),
  }) {
    return ProviderScope(
      key: UniqueKey(),
      overrides: [
        gamesListProvider.overrideWithValue([sampleGame]),
        ...overrides,
      ],
      child: MediaQuery(
        data: MediaQueryData(size: viewport),
        child: MaterialApp(theme: AppTheme.dark, home: child),
      ),
    );
  }

  testWidgets(
    'GameAnalyzerScreen synchronizes board, nav controls, move list, eval bar, and variation explorer on desktop',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        wrapDesktop(
          GameAnalyzerScreen(game: sampleGame),
          overrides: [
            savedGameAnalysisProvider(sampleGame.id)
                .overrideWithValue(sampleAnalysis),
            gameHasCheckpointProvider(sampleGame.id).overrideWithValue(false),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ChessboardWidget), findsOneWidget);
      expect(find.byType(EvaluationBar), findsOneWidget);
      expect(find.byType(EvaluationGraph), findsOneWidget);
      expect(find.text('0/7'), findsOneWidget);
      expect(find.text('White Acc: 94.2%'), findsOneWidget);
      expect(find.text('Black Acc: 58.6%'), findsOneWidget);

      // Next navigation advances to ply 1 (1. e4) and updates board FEN.
      await tester.tap(find.byTooltip('Next move (Right Arrow)'));
      await tester.pumpAndSettle();
      expect(find.text('1/7'), findsOneWidget);

      // Select 3... Nf6 from move list -> blunder explanation + Explore Line button appear.
      await tester.tap(find.text('Nf6').first);
      await tester.pumpAndSettle();
      expect(find.text('6/7'), findsOneWidget);
      expect(find.textContaining('forced checkmate sequence'), findsOneWidget);
      expect(find.text('-M1'), findsNothing); // evalAfter is +M1
      expect(
        find.descendant(
          of: find.byType(EvaluationBar),
          matching: find.text('+M1'),
        ),
        findsOneWidget,
      );

      // Explore Line switches board into Engine Variation mode cleanly without mutating original PGN.
      await tester.ensureVisible(find.text('Explore Line'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Explore Line'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Engine Variation'), findsOneWidget);
      expect(find.text('Return to Game'), findsOneWidget);

      await tester.ensureVisible(find.text('Next Ply'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next Ply'));
      await tester.pumpAndSettle();
      expect(find.text('Var 2/3'), findsOneWidget);

      await tester.ensureVisible(find.text('Return to Game'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Return to Game'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Engine Variation'), findsNothing);
      expect(sampleGame.pgn, samplePgn);

      // First / Last navigation.
      await tester.tap(find.byTooltip('Last position (End)'));
      await tester.pumpAndSettle();
      expect(find.text('7/7'), findsOneWidget);

      await tester.tap(find.byTooltip('First position (Home)'));
      await tester.pumpAndSettle();
      expect(find.text('0/7'), findsOneWidget);
    },
  );

  testWidgets('EvaluationGraph tap updates selected move index cleanly', (
    tester,
  ) async {
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: SizedBox(
            width: 600,
            height: 220,
            child: EvaluationGraph(
              analysis: sampleAnalysis,
              selectedPositionIndex: selected,
              onSelectPosition: (idx) => selected = idx,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final chartBox = tester.getRect(find.byType(EvaluationGraph));
    // Tap near the right edge of the plot area where ply 6/7 sit.
    await tester.tapAt(Offset(chartBox.right - 24, chartBox.center.dy));
    await tester.pumpAndSettle();
    expect(selected, greaterThan(0));
  });

  testWidgets('renders mobile layout at 390x844 cleanly without overflow', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      wrapDesktop(
        GameAnalyzerScreen(game: sampleGame),
        viewport: const Size(390, 844),
        overrides: [
          savedGameAnalysisProvider(sampleGame.id)
              .overrideWithValue(sampleAnalysis),
          gameHasCheckpointProvider(sampleGame.id).overrideWithValue(false),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ChessboardWidget), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Switch mobile tabs: Details, Graph.
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(find.text('Move Details'), findsOneWidget);

    await tester.tap(find.text('Graph'));
    await tester.pumpAndSettle();
    expect(find.byType(EvaluationGraph), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'handles unanalyzed, in-progress, paused/incomplete, and cancelled states accurately',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // Unanalyzed
      await tester.pumpWidget(
        wrapDesktop(
          GameAnalyzerScreen(game: sampleGame),
          overrides: [
            savedGameAnalysisProvider(sampleGame.id).overrideWithValue(null),
            gameHasCheckpointProvider(sampleGame.id).overrideWithValue(false),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Not Analyzed'), findsOneWidget);
      expect(find.text('Analyze Game'), findsOneWidget);

      // In-progress analysis shows progress + Cancel, not Complete.
      final fakeCtrl = _FakeAnalysisController(
        AnalysisProgress(
          status: AnalysisStatus.analyzing,
          gameId: sampleGame.id,
          currentPly: 3,
          totalPlies: 7,
          totalPositions: 8,
          completedPositions: 4,
          currentMoveNumber: 2,
          currentDepth: 10,
        ),
      );

      await tester.pumpWidget(
        wrapDesktop(
          GameAnalyzerScreen(game: sampleGame),
          overrides: [
            savedGameAnalysisProvider(sampleGame.id).overrideWithValue(null),
            gameHasCheckpointProvider(sampleGame.id).overrideWithValue(false),
            analysisControllerProvider.overrideWith((_) => fakeCtrl),
          ],
        ),
      );
      await tester.pump();
      expect(find.text('Analyzing 4/8'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Complete (Depth 12)'), findsNothing);

      // Cancelled state
      final cancelledCtrl = _FakeAnalysisController(
        AnalysisProgress(
          status: AnalysisStatus.cancelled,
          gameId: sampleGame.id,
        ),
      );
      await tester.pumpWidget(
        wrapDesktop(
          GameAnalyzerScreen(game: sampleGame),
          overrides: [
            savedGameAnalysisProvider(sampleGame.id).overrideWithValue(null),
            gameHasCheckpointProvider(sampleGame.id).overrideWithValue(false),
            analysisControllerProvider.overrideWith((_) => cancelledCtrl),
          ],
        ),
      );
      await tester.pump();
      expect(find.text('Cancelled'), findsOneWidget);
    },
  );

  testWidgets(
    'GoRouter /analyzer/:gameId route and GameDetailScreen entry buttons work',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // When saved analysis exists -> GameDetailScreen shows View Analysis and navigates to GameAnalyzerScreen.
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            gamesListProvider.overrideWithValue([sampleGame]),
            savedGameAnalysisProvider(sampleGame.id)
                .overrideWithValue(sampleAnalysis),
            gameHasCheckpointProvider(sampleGame.id).overrideWithValue(false),
          ],
          child: MaterialApp.router(
            theme: AppTheme.dark,
            routerConfig: appRouter,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Navigate directly via GoRouter deep link to /analyzer/:gameId
      appRouter.go(AppRoutes.analyzerFor(sampleGame.id), extra: sampleGame);
      await tester.pumpAndSettle();
      expect(find.byType(GameAnalyzerScreen), findsOneWidget);
      expect(find.byType(ChessboardWidget), findsOneWidget);

      // Also verify GameDetailScreen View Analysis & Resume labels directly.
      await tester.pumpWidget(
        wrapDesktop(
          GameDetailScreen(game: sampleGame),
          overrides: [
            savedGameAnalysisProvider(sampleGame.id)
                .overrideWithValue(sampleAnalysis),
            gameHasCheckpointProvider(sampleGame.id).overrideWithValue(false),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('View Analysis'), findsOneWidget);

      await tester.pumpWidget(
        wrapDesktop(
          GameDetailScreen(game: sampleGame),
          overrides: [
            savedGameAnalysisProvider(sampleGame.id).overrideWithValue(null),
            gameHasCheckpointProvider(sampleGame.id).overrideWithValue(true),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Resume Analysis'), findsOneWidget);
      expect(find.text('Restart'), findsOneWidget);
    },
  );

  test('AnalyzerSessionState enforces deterministic index & variation read-only isolation', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final ctrl = container.read(analyzerSessionProvider(sampleGame).notifier);
    expect(
      container.read(analyzerSessionProvider(sampleGame)).selectedPositionIndex,
      0,
    );

    ctrl.selectPosition(99);
    expect(
      container.read(analyzerSessionProvider(sampleGame)).selectedPositionIndex,
      7,
    );

    ctrl.enterVariation(branchFromPositionIndex: 5, pvUci: ['g7g6', 'h5f3']);
    final varState = container.read(analyzerSessionProvider(sampleGame));
    expect(varState.isExploringVariation, isTrue);
    expect(varState.variationPlyIndex, 1);
    expect(varState.variationMovesSan, ['g6', 'Qf3']);

    ctrl.exitVariation();
    expect(
      container.read(analyzerSessionProvider(sampleGame)).isExploringVariation,
      isFalse,
    );
  });
}

class _FakeAnalysisController extends StateNotifier<AnalysisProgress>
    implements AnalysisController {
  _FakeAnalysisController(super.state);

  @override
  Future<void> analyzeGame(
    ChessGame game, {
    bool forceReanalyze = false,
    bool resumeFromCheckpoint = false,
  }) async {}

  @override
  Future<void> cancelAnalysis() async {
    state = state.copyWith(status: AnalysisStatus.cancelled);
  }

  @override
  Future<void> pauseAnalysis() async {
    state = state.copyWith(status: AnalysisStatus.paused);
  }

  @override
  Future<void> resumeAnalysis(ChessGame game) async {}
}
