import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:trace64/core/constants/app_constants.dart';
import 'package:trace64/core/storage/local_storage_service.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/features/analysis/models/engine_configuration.dart';
import 'package:trace64/features/analysis/models/game_analysis.dart';
import 'package:trace64/features/analysis/models/game_insights.dart';
import 'package:trace64/features/analysis/models/move_analysis.dart';
import 'package:trace64/features/analysis/models/move_classification.dart';
import 'package:trace64/features/analysis/models/position_evaluation.dart';
import 'package:trace64/features/analysis/repositories/analysis_repository.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('trace64_analysis_test_');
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

  GameAnalysis sampleAnalysis({
    required int depth,
    String engineVersion = '19',
    double acpl = 12.5,
    DateTime? analyzedAtUtc,
  }) => GameAnalysis(
    gameId: 'lichess:abc123',
    platform: ChessPlatform.lichess,
    analyzedAtUtc: analyzedAtUtc ?? DateTime.utc(2026, 12, 7, 12, depth),
    engineName: 'Stockfish 19',
    engineVersion: engineVersion,
    configuration: EngineConfiguration(depth: depth, multiPv: 2),
    whiteAvgCpLoss: acpl,
    blackAvgCpLoss: 18.0,
    whiteAccuracy: 92.4,
    blackAccuracy: 87.1,
    insights: const GameInsights(
      totalMovesAnalyzed: 1,
      bestMoves: 1,
      biggestEvaluationSwingCp: 10,
      biggestSwingMoveNumber: 1,
      biggestSwingPlayer: PlayerColor.white,
      criticalMoments: [
        CriticalMoment(
          ply: 1,
          moveNumber: 1,
          playerColor: PlayerColor.white,
          movePlayed: 'e4',
          evalBefore: PositionEvaluation(whiteCp: 20),
          evalAfter: PositionEvaluation(whiteCp: 30),
          classification: MoveClassification.best,
          swingCp: 10,
          shortExplanation: 'This was the strongest available continuation.',
          positionFen:
              'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
          fenAfter:
              'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
        ),
      ],
    ),
    moves: const [
      MoveAnalysis(
        gameId: 'lichess:abc123',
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
        evalAfter: PositionEvaluation(whiteCp: 30),
        centipawnLoss: 0,
        classification: MoveClassification.best,
        principalVariation: ['e2e4', 'e7e5'],
        analysisDepth: 12,
        explanation: 'This was the strongest available continuation.',
      ),
    ],
  );

  test('GameAnalysis JSON round-trips with insights, accuracy, and deterministic analysisId', () {
    final a1 = sampleAnalysis(depth: 12);
    final a2 = sampleAnalysis(depth: 12);
    final aDiff = sampleAnalysis(depth: 15);
    expect(a1.analysisId, equals(a2.analysisId));
    expect(a1.analysisId, isNot(equals(aDiff.analysisId)));

    final decoded = GameAnalysis.fromJsonString(a1.toJsonString());
    expect(decoded.gameId, 'lichess:abc123');
    expect(decoded.analysisId, a1.analysisId);
    expect(decoded.schemaVersion, GameAnalysis.currentSchemaVersion);
    expect(decoded.configuration.depth, 12);
    expect(decoded.whiteAccuracy, 92.4);
    expect(decoded.blackAccuracy, 87.1);
    expect(decoded.insights?.bestMoves, 1);
    expect(decoded.criticalMoments, hasLength(1));
    expect(decoded.moves.single.principalVariation, ['e2e4', 'e7e5']);
    expect(decoded.moves.single.explanation, contains('strongest'));
  });

  test('AnalysisRepository persists, supports multi-config variants without duplicates, and recovers corrupt entries', () async {
    final storage = LocalStorageService();
    final repo = AnalysisRepository(storage: storage);

    await repo.saveAnalysis(sampleAnalysis(depth: 10, acpl: 25.0));
    expect(repo.hasAnalysis('lichess:abc123'), isTrue);
    expect(repo.getAnalysis('lichess:abc123')!.configuration.depth, 10);

    // Default saveAnalysis overwrites without duplicating keys.
    await repo.saveAnalysis(sampleAnalysis(depth: 15, acpl: 8.0));
    expect(storage.analysisBox.length, 1);
    expect(repo.getAnalysis('lichess:abc123')!.configuration.depth, 15);

    // Saving with keepVariants: true preserves distinct configurations and deduplicates identical runs.
    await repo.saveAnalysis(
      sampleAnalysis(depth: 10, acpl: 24.0),
      keepVariants: true,
    );
    await repo.saveAnalysis(
      sampleAnalysis(depth: 15, acpl: 8.0),
      keepVariants: true,
    );
    await repo.saveAnalysis(
      sampleAnalysis(depth: 15, acpl: 7.5),
      keepVariants: true,
    );

    final variants = repo.getAnalysisVariants('lichess:abc123');
    expect(variants, hasLength(2));
    expect(
      repo
          .getAnalysisByConfiguration(
            gameId: 'lichess:abc123',
            engineName: 'Stockfish 19',
            engineVersion: '19',
            configuration: const EngineConfiguration(depth: 10, multiPv: 2),
          )
          ?.configuration
          .depth,
      10,
    );

    // Corrupt record is handled safely.
    await storage.analysisBox.put('corrupt:1', '{not-valid-json');
    expect(repo.getAnalysis('corrupt:1'), isNull);

    // Clear all removes analysis without touching settings.
    await storage.settingsBox.put(AppConstants.themeModeKey, 'dark');
    await storage.clearAll();
    expect(repo.hasAnalysis('lichess:abc123'), isFalse);
    expect(storage.settingsBox.get(AppConstants.themeModeKey), 'dark');
  });
}
