import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/features/analysis/models/move_analysis.dart';
import 'package:trace64/features/analysis/models/move_classification.dart';
import 'package:trace64/features/analysis/models/position_evaluation.dart';
import 'package:trace64/features/analysis/services/accuracy_calculator.dart';
import 'package:trace64/features/analysis/services/evaluation_normalizer.dart';
import 'package:trace64/features/analysis/services/game_insights_service.dart';
import 'package:trace64/features/analysis/services/move_explanation_service.dart';

void main() {
  MoveAnalysis makeMove({
    required int ply,
    required PlayerColor side,
    required PositionEvaluation before,
    required PositionEvaluation after,
    required MoveClassification classification,
    int? cpLoss,
    bool outcomeChanged = false,
    bool mateMissed = false,
    String? explanation,
  }) => MoveAnalysis(
    gameId: 'test:game',
    positionIndex: ply,
    ply: ply,
    moveNumber: (ply + 1) ~/ 2,
    side: side,
    fenBefore: 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
    fenAfter: 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
    playedMoveSan: 'e4',
    playedMoveUci: 'e2e4',
    evalBefore: before,
    evalAfter: after,
    centipawnLoss: cpLoss,
    classification: classification,
    outcomeProspectChanged: outcomeChanged,
    forcedMateMissed: mateMissed,
    explanation: explanation,
  );

  group('AccuracyCalculator', () {
    test('discloses proprietary methodology and handles balanced, winning, losing, and empty moves', () {
      expect(
        AccuracyCalculator.methodologyDisclaimer,
        allOf(
          contains('proprietary'),
          contains('Chess.com'),
          contains('Lichess'),
        ),
      );

      final empty = AccuracyCalculator.calculate(moves: const []);
      expect(empty.whiteAccuracy, isNull);
      expect(empty.blackAccuracy, isNull);

      final moves = [
        // White holds equality (0 cp loss -> 100%)
        makeMove(
          ply: 1,
          side: PlayerColor.white,
          before: const PositionEvaluation(whiteCp: 20),
          after: const PositionEvaluation(whiteCp: 20),
          classification: MoveClassification.best,
          cpLoss: 0,
        ),
        // Black plays in already-lost mate position (mate -3 -> -2 stays W=0.0 -> 100%)
        makeMove(
          ply: 2,
          side: PlayerColor.black,
          before: const PositionEvaluation(whiteMateIn: 3),
          after: const PositionEvaluation(whiteMateIn: 2),
          classification: MoveClassification.best,
          cpLoss: 0,
        ),
        // White plays a blunder (+200 -> -200)
        makeMove(
          ply: 3,
          side: PlayerColor.white,
          before: const PositionEvaluation(whiteCp: 200),
          after: const PositionEvaluation(whiteCp: -200),
          classification: MoveClassification.blunder,
          cpLoss: 400,
        ),
      ];

      final summary = AccuracyCalculator.calculate(moves: moves);
      expect(summary.whiteAccuracy, inInclusiveRange(50.0, 75.0));
      expect(summary.blackAccuracy, equals(100.0));
    });

    test(
      'penalizes dropping forced mates into equality heavily without overflow',
      () {
        final dropMateAccuracy = AccuracyCalculator.moveAccuracy(
          evalBefore: const PositionEvaluation(whiteMateIn: 2),
          evalAfter: const PositionEvaluation(whiteCp: 0),
          mover: PlayerColor.white,
        )!;
        expect(dropMateAccuracy, lessThan(25.0));
        expect(dropMateAccuracy, greaterThanOrEqualTo(0.0));
      },
    );
  });

  group('MoveExplanationService', () {
    test('produces evidence-backed neutral explanations and avoids unsupported claims', () {
      final mateMissedCmp = EvaluationComparisonService.compare(
        evalBefore: const PositionEvaluation(whiteMateIn: 2),
        evalAfter: const PositionEvaluation(whiteCp: 50),
        mover: PlayerColor.white,
      );
      final mateMissedText = MoveExplanationService.explain(
        classification: MoveClassification.missedWin,
        comparison: mateMissedCmp,
        bestMoveSan: 'Qh5#',
      )!;
      expect(mateMissedText, contains('forced checkmate'));
      expect(mateMissedText, isNot(contains('fork')));

      final blunderMaterialCmp = EvaluationComparisonService.compare(
        evalBefore: const PositionEvaluation(whiteCp: 0),
        evalAfter: const PositionEvaluation(whiteCp: -320),
        mover: PlayerColor.white,
      );
      final confirmedMaterialText = MoveExplanationService.explain(
        classification: MoveClassification.blunder,
        comparison: blunderMaterialCmp,
        bestMoveSan: 'Nf3',
        materialLostConfirmed: true,
      )!;
      expect(confirmedMaterialText, contains('win material'));

      final unconfirmedMaterialText = MoveExplanationService.explain(
        classification: MoveClassification.blunder,
        comparison: blunderMaterialCmp,
        bestMoveSan: 'Nf3',
        materialLostConfirmed: false,
      )!;
      expect(unconfirmedMaterialText, isNot(contains('win material')));
      expect(unconfirmedMaterialText, contains('tactical opportunity'));
    });
  });

  group('GameInsightsService', () {
    test('aggregates counts, largest swing, critical moments, and major turning points', () {
      final moves = [
        makeMove(
          ply: 1,
          side: PlayerColor.white,
          before: const PositionEvaluation(whiteCp: 20),
          after: const PositionEvaluation(whiteCp: 25),
          classification: MoveClassification.best,
          cpLoss: 0,
        ),
        makeMove(
          ply: 2,
          side: PlayerColor.black,
          before: const PositionEvaluation(whiteCp: 25),
          after: const PositionEvaluation(whiteCp: 25),
          classification: MoveClassification.forced,
          cpLoss: 0,
          explanation: 'Only legal move available in this position.',
        ),
        makeMove(
          ply: 3,
          side: PlayerColor.white,
          before: const PositionEvaluation(whiteCp: 25),
          after: const PositionEvaluation(whiteCp: -375),
          classification: MoveClassification.blunder,
          cpLoss: 400,
          outcomeChanged: true,
          explanation: 'Blunder giving opponent a decisive advantage.',
        ),
      ];

      final insights = GameInsightsService.buildInsights(moves: moves);
      expect(insights.totalMovesAnalyzed, 3);
      expect(insights.bestMoves, 1);
      expect(insights.forcedMoves, 1);
      expect(insights.blunders, 1);
      expect(insights.biggestEvaluationSwingCp, 400);
      expect(insights.biggestSwingMoveNumber, 2);
      expect(insights.biggestSwingPlayer, PlayerColor.white);
      expect(insights.criticalMoments, hasLength(1));
      expect(insights.majorTurningPoints, hasLength(1));
      expect(insights.criticalMoments.single.moveNumber, 2);
      expect(insights.criticalMoments.single.swingCp, 400);
    });
  });
}
