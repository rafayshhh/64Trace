import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:trace64/core/constants/app_constants.dart';
import 'package:trace64/core/storage/local_storage_service.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/features/analysis/models/engine_configuration.dart';
import 'package:trace64/features/analysis/models/game_analysis.dart';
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
    double acpl = 12.5,
  }) => GameAnalysis(
    gameId: 'lichess:abc123',
    platform: ChessPlatform.lichess,
    analyzedAtUtc: DateTime.utc(2026, 12, 7, 12, 0),
    engineName: 'Stockfish 19',
    engineVersion: '19',
    configuration: EngineConfiguration(depth: depth, multiPv: 2),
    whiteAvgCpLoss: acpl,
    blackAvgCpLoss: 18.0,
    moves: const [
      MoveAnalysis(
        ply: 1,
        moveNumber: 1,
        side: PlayerColor.white,
        fenBefore: 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
        fenAfter: 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
        playedMoveSan: 'e4',
        playedMoveUci: 'e2e4',
        bestMoveUci: 'e2e4',
        bestMoveSan: 'e4',
        evalBefore: PositionEvaluation(whiteCp: 20, bestMoveUci: 'e2e4'),
        evalAfter: PositionEvaluation(whiteCp: 20),
        centipawnLoss: 0,
        classification: MoveClassification.best,
      ),
    ],
  );

  test('GameAnalysis JSON round-trips cleanly with schema version', () {
    final analysis = sampleAnalysis(depth: 12);
    final decoded = GameAnalysis.fromJsonString(analysis.toJsonString());
    expect(decoded.gameId, 'lichess:abc123');
    expect(decoded.schemaVersion, GameAnalysis.currentSchemaVersion);
    expect(decoded.configuration.depth, 12);
    expect(decoded.moves.single.playedMoveSan, 'e4');
    expect(decoded.whiteAvgCpLoss, 12.5);
  });

  test('AnalysisRepository persists, overwrites on re-analysis, and recovers corrupt entries', () async {
    final storage = LocalStorageService();
    final repo = AnalysisRepository(storage: storage);

    await repo.saveAnalysis(sampleAnalysis(depth: 10, acpl: 25.0));
    expect(repo.hasAnalysis('lichess:abc123'), isTrue);
    expect(repo.getAnalysis('lichess:abc123')!.configuration.depth, 10);

    // Re-analysis overwrites without duplicating keys.
    await repo.saveAnalysis(sampleAnalysis(depth: 15, acpl: 8.0));
    expect(storage.analysisBox.length, 1);
    expect(repo.getAnalysis('lichess:abc123')!.configuration.depth, 15);
    expect(repo.getAnalysis('lichess:abc123')!.whiteAvgCpLoss, 8.0);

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
