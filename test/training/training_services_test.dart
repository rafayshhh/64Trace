import 'dart:async';
import 'dart:io';

import 'package:dartchess_webok/dartchess_webok.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:trace64/core/constants/app_constants.dart';
import 'package:trace64/core/storage/local_storage_service.dart';
import 'package:trace64/data/models/chess_game.dart';
import 'package:trace64/data/models/game_player.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/features/analysis/models/engine_analysis_progress.dart';
import 'package:trace64/features/analysis/models/engine_configuration.dart';
import 'package:trace64/features/analysis/models/engine_evaluation.dart';
import 'package:trace64/features/analysis/models/game_analysis.dart';
import 'package:trace64/features/analysis/models/move_analysis.dart';
import 'package:trace64/features/analysis/models/move_classification.dart';
import 'package:trace64/features/analysis/models/position_evaluation.dart';
import 'package:trace64/features/analysis/services/chess_engine.dart';
import 'package:trace64/features/training/models/training_enums.dart';
import 'package:trace64/features/training/models/training_records.dart';
import 'package:trace64/features/training/repositories/training_repository.dart';
import 'package:trace64/features/training/services/mistake_library_service.dart';
import 'package:trace64/features/training/services/review_scheduler.dart';
import 'package:trace64/features/training/services/training_answer_evaluator.dart';
import 'package:trace64/features/training/services/training_position_extractor.dart';

const _startFen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
const _afterE4Fen =
    'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1';
const _afterD4Fen =
    'rnbqkbnr/pppppppp/8/8/3P4/8/PPP1PPPP/RNBQKBNR b KQkq - 0 1';
const _endgameWhiteTurnFen = '8/8/4k3/8/8/4P3/4K3/8 w - - 0 40';
const _endgameAfterKe3Fen = '8/8/4k3/8/8/4K3/8/8 b - - 1 40';

ChessGame _sampleGame({
  String id = 'lichess:g1',
  String white = 'Rafay',
  String black = 'Opponent',
  GameResult result = GameResult.whiteWin,
  PlayerColor? playerColor = PlayerColor.white,
  String? opening = 'King Pawn Game',
  DateTime? playedAtUtc,
}) {
  return ChessGame(
    id: id,
    platform: ChessPlatform.lichess,
    white: GamePlayer(username: white),
    black: GamePlayer(username: black),
    result: result,
    playerColor: playerColor,
    opening: opening,
    pgn: '1. e4 e5 1-0',
    playedAtUtc: playedAtUtc ?? DateTime.utc(2026, 12, 5),
    importedAtUtc: DateTime.utc(2026, 12, 6),
  );
}

MoveAnalysis _sampleMove({
  String gameId = 'lichess:g1',
  int ply = 1,
  int moveNumber = 1,
  PlayerColor side = PlayerColor.white,
  String fenBefore = _startFen,
  String fenAfter = _afterD4Fen,
  String playedMoveSan = 'd4',
  String playedMoveUci = 'd2d4',
  String bestMoveUci = 'e2e4',
  String bestMoveSan = 'e4',
  int whiteCpBefore = 30,
  int whiteCpAfter = -250,
  int? centipawnLoss = 280,
  MoveClassification classification = MoveClassification.blunder,
  bool forcedMateAvailable = false,
  bool forcedMateMissed = false,
  bool outcomeProspectChanged = false,
  List<PvLine> multiPvLines = const [],
}) {
  return MoveAnalysis(
    gameId: gameId,
    positionIndex: ply,
    ply: ply,
    moveNumber: moveNumber,
    side: side,
    fenBefore: fenBefore,
    fenAfter: fenAfter,
    playedMoveSan: playedMoveSan,
    playedMoveUci: playedMoveUci,
    bestMoveUci: bestMoveUci,
    bestMoveSan: bestMoveSan,
    evalBefore: PositionEvaluation(
      whiteCp: whiteCpBefore,
      bestMoveUci: bestMoveUci,
      depth: 12,
      multiPvLines: multiPvLines,
    ),
    evalAfter: PositionEvaluation(whiteCp: whiteCpAfter, depth: 12),
    centipawnLoss: centipawnLoss,
    classification: classification,
    principalVariation: [bestMoveUci],
    analysisDepth: 12,
    forcedMateAvailable: forcedMateAvailable,
    forcedMateMissed: forcedMateMissed,
    outcomeProspectChanged: outcomeProspectChanged,
    explanation:
        'Dropped advantage with $playedMoveSan instead of $bestMoveSan.',
  );
}

class _FakeLiveEngine extends ChessEngineService {
  _FakeLiveEngine({required this.resultEval});

  final EngineEvaluation resultEval;
  EngineStatus _status = EngineStatus.uninitialized;

  @override
  String get engineName => 'FakeStockfish';

  @override
  String get engineVersion => '19';

  @override
  EngineStatus get status => _status;

  @override
  Stream<EngineStatus> get statusStream => const Stream.empty();

  @override
  Stream<EngineAnalysisProgress> get progressStream => const Stream.empty();

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<void> initialize() async {
    _status = EngineStatus.ready;
  }

  @override
  Future<EngineEvaluation> evaluatePosition(
    String fen,
    EngineConfiguration config,
  ) async {
    return resultEval;
  }

  @override
  Future<PositionEvaluation> analyzePosition(
    String fen,
    EngineConfiguration config,
  ) async {
    return resultEval.toPositionEvaluation();
  }

  @override
  Future<void> newGame() async {}

  @override
  Future<void> sendCommand(String command) async {}

  @override
  Future<void> setPosition(String fen) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {
    _status = EngineStatus.disposed;
  }
}

void main() {
  group('TrainingPositionExtractor', () {
    const extractor = TrainingPositionExtractor();

    test('skips unanalyzed games and corrupt/illegal FEN positions', () {
      final analyzedGame = _sampleGame(id: 'g1');
      final unanalyzedGame = _sampleGame(id: 'g2');

      final analysis = GameAnalysis(
        gameId: 'g1',
        platform: ChessPlatform.lichess,
        analyzedAtUtc: DateTime.utc(2026, 12, 6),
        engineName: 'Stockfish 19',
        engineVersion: '19',
        configuration: const EngineConfiguration(depth: 12),
        moves: [
          _sampleMove(gameId: 'g1', ply: 1),
          // Illegal FEN should be skipped cleanly without crashing.
          _sampleMove(
            gameId: 'g1',
            ply: 3,
            fenBefore: 'not_a_fen',
            classification: MoveClassification.mistake,
          ),
          // Forced move should not enter puzzle extraction.
          _sampleMove(
            gameId: 'g1',
            ply: 5,
            classification: MoveClassification.forced,
          ),
          // Opponent's blunder when playerColor == white should be skipped.
          _sampleMove(
            gameId: 'g1',
            ply: 2,
            side: PlayerColor.black,
            fenBefore: _afterE4Fen,
            playedMoveSan: 'a6',
            playedMoveUci: 'a7a6',
            bestMoveUci: 'e7e5',
            bestMoveSan: 'e5',
          ),
        ],
      );

      final extracted = extractor.extractPositions(
        games: [analyzedGame, unanalyzedGame],
        analysisLookup: (id) => id == 'g1' ? analysis : null,
      );

      expect(extracted, hasLength(1));
      expect(extracted.first.positionId, 'g1:p0');
      expect(extracted.first.bestMoveUci, 'e2e4');
      expect(extracted.first.isOpeningPhase, isTrue);
    });

    test(
      'identifies endgame phase and requires >= 2 items for opportunities',
      () {
        final game1 = _sampleGame(
          id: 'g1',
          playedAtUtc: DateTime.utc(2026, 12, 4),
        );
        final game2 = _sampleGame(
          id: 'g2',
          playedAtUtc: DateTime.utc(2026, 12, 5),
        );

        final endgameMove1 = _sampleMove(
          gameId: 'g1',
          ply: 79,
          moveNumber: 40,
          fenBefore: _endgameWhiteTurnFen,
          fenAfter: _endgameAfterKe3Fen,
          playedMoveSan: 'Kf1',
          playedMoveUci: 'e2f1',
          bestMoveUci: 'e2d3',
          bestMoveSan: 'Kd3',
          centipawnLoss: 220,
          classification: MoveClassification.mistake,
        );
        final endgameMove2 = _sampleMove(
          gameId: 'g2',
          ply: 81,
          moveNumber: 41,
          fenBefore: _endgameWhiteTurnFen,
          fenAfter: _endgameAfterKe3Fen,
          playedMoveSan: 'Kf1',
          playedMoveUci: 'e2f1',
          bestMoveUci: 'e2d3',
          bestMoveSan: 'Kd3',
          centipawnLoss: 300,
          classification: MoveClassification.blunder,
        );

        final a1 = GameAnalysis(
          gameId: 'g1',
          platform: ChessPlatform.lichess,
          analyzedAtUtc: DateTime.utc(2026, 12, 6),
          engineName: 'Stockfish 19',
          engineVersion: '19',
          configuration: const EngineConfiguration(),
          moves: [endgameMove1],
        );
        final a2 = GameAnalysis(
          gameId: 'g2',
          platform: ChessPlatform.lichess,
          analyzedAtUtc: DateTime.utc(2026, 12, 6),
          engineName: 'Stockfish 19',
          engineVersion: '19',
          configuration: const EngineConfiguration(),
          moves: [endgameMove2],
        );

        final singleExtracted = extractor.extractPositions(
          games: [game1],
          analysisLookup: (_) => a1,
        );
        final singleMetrics = extractor.computeMetrics(
          games: [game1],
          analysisLookup: (_) => a1,
          positions: singleExtracted,
          sessions: const [],
          attempts: const [],
          reviewByPositionId: const {},
        );
        expect(singleMetrics.opportunities, isEmpty);

        final multiExtracted = extractor.extractPositions(
          games: [game1, game2],
          analysisLookup: (id) => id == 'g1' ? a1 : a2,
        );
        expect(multiExtracted.every((p) => p.isEndgamePhase), isTrue);

        final multiMetrics = extractor.computeMetrics(
          games: [game1, game2],
          analysisLookup: (id) => id == 'g1' ? a1 : a2,
          positions: multiExtracted,
          sessions: const [],
          attempts: const [],
          reviewByPositionId: const {},
        );
        expect(
          multiMetrics.opportunities.any(
            (o) => o.category == ImprovementCategory.endgameErrors,
          ),
          isTrue,
        );
      },
    );
  });

  group('MistakeLibraryService', () {
    const extractor = TrainingPositionExtractor();
    const library = MistakeLibraryService();

    test(
      'filters by classification, result, opening, period, query and sorts',
      () {
        final now = DateTime.utc(2026, 12, 8);
        final gRecent = _sampleGame(
          id: 'g_recent',
          result: GameResult.whiteWin,
          opening: 'Sicilian Defense',
          playedAtUtc: DateTime.utc(2026, 12, 6),
        );
        final gOld = _sampleGame(
          id: 'g_old',
          result: GameResult.blackWin,
          opening: 'French Defense',
          playedAtUtc: DateTime.utc(2026, 9, 1),
        );

        final analyses = {
          'g_recent': GameAnalysis(
            gameId: 'g_recent',
            platform: ChessPlatform.lichess,
            analyzedAtUtc: now,
            engineName: 'Stockfish 19',
            engineVersion: '19',
            configuration: const EngineConfiguration(),
            moves: [
              _sampleMove(
                gameId: 'g_recent',
                ply: 1,
                classification: MoveClassification.inaccuracy,
                centipawnLoss: 80,
              ),
              _sampleMove(
                gameId: 'g_recent',
                ply: 3,
                classification: MoveClassification.blunder,
                centipawnLoss: 450,
              ),
            ],
          ),
          'g_old': GameAnalysis(
            gameId: 'g_old',
            platform: ChessPlatform.lichess,
            analyzedAtUtc: now,
            engineName: 'Stockfish 19',
            engineVersion: '19',
            configuration: const EngineConfiguration(),
            moves: [
              _sampleMove(
                gameId: 'g_old',
                ply: 1,
                classification: MoveClassification.missedWin,
                centipawnLoss: 350,
                forcedMateMissed: true,
              ),
            ],
          ),
        };

        final all = extractor.extractPositions(
          games: [gRecent, gOld],
          analysisLookup: (id) => analyses[id],
        );
        expect(all, hasLength(3));

        final blundersOnly = library.filterAndSort(
          all,
          const MistakeFilterCriteria(
            classifications: {MoveClassification.blunder},
          ),
          nowUtc: now,
        );
        expect(blundersOnly, hasLength(1));
        expect(blundersOnly.first.gameId, 'g_recent');

        final recent7d = library.filterAndSort(
          all,
          const MistakeFilterCriteria(
            timePeriod: TimeFilterPeriod.last7Days,
            sortOrder: MistakeSortOrder.severityWorst,
          ),
          nowUtc: now,
        );
        expect(recent7d, hasLength(2));
        expect(recent7d.first.classification, MoveClassification.blunder);

        final queryFrench = library.filterAndSort(
          all,
          const MistakeFilterCriteria(searchQuery: 'French'),
          nowUtc: now,
        );
        expect(queryFrench, hasLength(1));
        expect(queryFrench.first.gameId, 'g_old');
      },
    );
  });

  group('TrainingAnswerEvaluator', () {
    const extractor = TrainingPositionExtractor();
    const evaluator = TrainingAnswerEvaluator();

    test('accepts best move and MultiPV alternative cleanly, supports live engine fallback', () async {
      final game = _sampleGame(id: 'eval_g1');
      final analysis = GameAnalysis(
        gameId: 'eval_g1',
        platform: ChessPlatform.lichess,
        analyzedAtUtc: DateTime.utc(2026, 12, 7),
        engineName: 'Stockfish 19',
        engineVersion: '19',
        configuration: const EngineConfiguration(),
        moves: [
          _sampleMove(
            gameId: 'eval_g1',
            ply: 1,
            playedMoveSan: 'h3',
            playedMoveUci: 'h2h3',
            bestMoveUci: 'e2e4',
            bestMoveSan: 'e4',
            whiteCpBefore: 35,
            whiteCpAfter: -80,
            centipawnLoss: 115,
            classification: MoveClassification.mistake,
            multiPvLines: const [
              PvLine(
                multiPvIndex: 1,
                depth: 12,
                whiteCp: 35,
                movesUci: ['e2e4'],
              ),
              PvLine(
                multiPvIndex: 2,
                depth: 12,
                whiteCp: 10,
                movesUci: ['d2d4'],
              ),
              PvLine(
                multiPvIndex: 3,
                depth: 12,
                whiteCp: -60,
                movesUci: ['c2c3'],
              ),
            ],
          ),
        ],
      );

      final pos = extractor
          .extractPositions(games: [game], analysisLookup: (_) => analysis)
          .single;

      // Exact best move -> correct.
      final bestRes = await evaluator.evaluateCandidateMove(
        position: pos,
        candidateMove: Move.fromUci('e2e4')! as NormalMove,
      );
      expect(bestRes.outcome, TrainingOutcome.correct);
      expect(bestRes.deltaCp, 0);

      // MultiPV line 2 losing 25 cp (<= 35 cp tolerance) -> acceptableAlternative.
      final altRes = await evaluator.evaluateCandidateMove(
        position: pos,
        candidateMove: Move.fromUci('d2d4')! as NormalMove,
      );
      expect(altRes.outcome, TrainingOutcome.acceptableAlternative);
      expect(altRes.deltaCp, 25);

      // MultiPV line 3 losing 95 cp (> 35 cp tolerance) -> incorrect.
      final badPvRes = await evaluator.evaluateCandidateMove(
        position: pos,
        candidateMove: Move.fromUci('c2c3')! as NormalMove,
      );
      expect(badPvRes.outcome, TrainingOutcome.incorrect);

      // Uncached strong move checked via mocked live ChessEngineService -> accepted without false rejection.
      final fakeEngine = _FakeLiveEngine(
        resultEval: EngineEvaluation(
          fen: _afterE4Fen,
          sideToMove: PlayerColor.black,
          depth: 10,
          centipawnScore: 28,
          analyzedAtUtc: DateTime.utc(2026, 12, 7),
        ),
      );
      final liveRes = await evaluator.evaluateCandidateMove(
        position: pos,
        candidateMove: Move.fromUci('g1f3')! as NormalMove,
        liveEngine: fakeEngine,
      );
      expect(liveRes.outcome, TrainingOutcome.correct);
      expect(liveRes.evaluatedByLiveEngine, isTrue);

      // Illegal candidate move throws ArgumentError.
      await expectLater(
        () => evaluator.evaluateCandidateMove(
          position: pos,
          candidateMove: const NormalMove(from: 12, to: 60),
        ),
        throwsArgumentError,
      );
    });
  });

  group('ReviewScheduler & TrainingRepository', () {
    const extractor = TrainingPositionExtractor();
    const scheduler = ReviewScheduler();

    test('schedules incorrect moves quickly and lengthens intervals on correct solves', () {
      final game = _sampleGame(id: 'sched_g1');
      final analysis = GameAnalysis(
        gameId: 'sched_g1',
        platform: ChessPlatform.lichess,
        analyzedAtUtc: DateTime.utc(2026, 12, 7),
        engineName: 'Stockfish 19',
        engineVersion: '19',
        configuration: const EngineConfiguration(),
        moves: [
          _sampleMove(gameId: 'sched_g1', ply: 1),
          _sampleMove(
            gameId: 'sched_g1',
            ply: 3,
            fenBefore: _startFen,
            playedMoveSan: 'g4',
            playedMoveUci: 'g2g4',
            classification: MoveClassification.mistake,
            centipawnLoss: 200,
          ),
        ],
      );

      final positions = extractor.extractPositions(
        games: [game],
        analysisLookup: (_) => analysis,
      );
      final t0 = DateTime.utc(2026, 12, 7, 10);

      final r1 = scheduler.updateReviewRecord(
        position: positions[0],
        outcome: TrainingOutcome.correct,
        attemptedAtUtc: t0,
      );
      expect(r1.consecutiveCorrect, 1);
      expect(r1.intervalDays, 1);

      final r2 = scheduler.updateReviewRecord(
        previous: r1,
        position: positions[0],
        outcome: TrainingOutcome.correct,
        attemptedAtUtc: t0.add(const Duration(days: 1)),
      );
      expect(r2.consecutiveCorrect, 2);
      expect(r2.intervalDays, 3);

      final rFail = scheduler.updateReviewRecord(
        previous: r2,
        position: positions[0],
        outcome: TrainingOutcome.incorrect,
        attemptedAtUtc: t0.add(const Duration(days: 4)),
      );
      expect(rFail.consecutiveCorrect, 0);
      expect(rFail.intervalDays, 0);
      expect(rFail.nextReviewAtUtc, t0.add(const Duration(days: 4, hours: 4)));

      // At t0 + 4d + 5h: position 0 is due (failed) while position 1 is unseen -> failed due position comes first.
      final queue = scheduler.selectPositions(
        allPositions: positions,
        mode: TrainingMode.mixedPractice,
        reviewByPositionId: {positions[0].positionId: rFail},
        nowUtc: t0.add(const Duration(days: 4, hours: 5)),
      );
      expect(queue.first.positionId, positions[0].positionId);

      // When r2 is scheduled in future (+3 days), ignoreSchedule: false skips it, ignoreSchedule: true allows Practice Now.
      final strictQueue = scheduler.selectPositions(
        allPositions: [positions[0]],
        mode: TrainingMode.mixedPractice,
        reviewByPositionId: {positions[0].positionId: r2},
        ignoreSchedule: false,
        nowUtc: t0.add(const Duration(days: 1, hours: 1)),
      );
      expect(strictQueue, isEmpty);

      final practiceNowQueue = scheduler.selectPositions(
        allPositions: [positions[0]],
        mode: TrainingMode.mixedPractice,
        reviewByPositionId: {positions[0].positionId: r2},
        ignoreSchedule: true,
        nowUtc: t0.add(const Duration(days: 1, hours: 1)),
      );
      expect(practiceNowQueue, hasLength(1));
    });

    test('persists sessions, attempts, reviews, preferences cleanly without duplicates', () async {
      final tempDir = await Directory.systemTemp.createTemp('trace64_train_');
      try {
        Hive.init(tempDir.path);
        await Hive.openBox<String>(AppConstants.trainingBox);
        final storage = LocalStorageService();
        final repo = TrainingRepository(storage: storage);

        final session = TrainingSessionRecord(
          mode: TrainingMode.mistakeReview,
          positionIds: const ['g1:p0'],
          positionsAttempted: 1,
          correctAttempts: 1,
          alternativeAttempts: 0,
          incorrectAttempts: 0,
          totalTimeSpentMs: 3200,
          completedAtUtc: DateTime.utc(2026, 12, 7, 15),
        );
        expect(await repo.saveSession(session), isTrue);
        expect(await repo.saveSession(session), isFalse); // Deduplicated

        await storage.trainingBox.put('session:corrupt', '{bad json');
        final sessions = repo.getAllSessions();
        expect(sessions, hasLength(1));
        expect(sessions.single.sessionId, session.sessionId);

        const prefs = TrainingPreferences(
          preferredMode: TrainingMode.openingReview,
          sessionLength: 15,
          acceptableCpTolerance: 30,
          ignoreScheduleForPractice: true,
        );
        await repo.savePreferences(prefs);
        expect(repo.getPreferences().sessionLength, 15);
        expect(repo.getPreferences().ignoreScheduleForPractice, isTrue);
      } finally {
        await Hive.close();
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      }
    });
  });
}
