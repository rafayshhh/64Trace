import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/features/analysis/models/position_evaluation.dart';
import 'package:trace64/features/analysis/services/evaluation_normalizer.dart';

void main() {
  group('EvaluationNormalizer & EvaluationComparisonService', () {
    test('calculates White move centipawn loss, improvement, and deterioration independently', () {
      const equalBefore = PositionEvaluation(whiteCp: 20);
      const equalAfter = PositionEvaluation(whiteCp: 15);
      const whiteImproved = PositionEvaluation(whiteCp: 140);
      const whiteBlundered = PositionEvaluation(whiteCp: -210);

      // Equal position slight drift -> 5 cp loss
      final eqCmp = EvaluationComparisonService.compare(
        evalBefore: equalBefore,
        evalAfter: equalAfter,
        mover: PlayerColor.white,
      );
      expect(eqCmp.centipawnLoss, 5);
      expect(eqCmp.rawDeltaMoverCp, -5);
      expect(eqCmp.outcomeProspectChanged, isFalse);

      // Improvement -> 0 cp loss, positive delta
      final impCmp = EvaluationComparisonService.compare(
        evalBefore: equalBefore,
        evalAfter: whiteImproved,
        mover: PlayerColor.white,
      );
      expect(impCmp.centipawnLoss, 0);
      expect(impCmp.rawDeltaMoverCp, 120);

      // Deterioration crossing winning/losing threshold
      final blundCmp = EvaluationComparisonService.compare(
        evalBefore: whiteImproved,
        evalAfter: whiteBlundered,
        mover: PlayerColor.white,
      );
      expect(blundCmp.centipawnLoss, 350);
      expect(blundCmp.rawDeltaMoverCp, -350);
      expect(blundCmp.whiteSwingCp, 350);
      expect(blundCmp.outcomeBefore, OutcomeProspect.equalOrBalanced);
      expect(blundCmp.outcomeAfter, OutcomeProspect.losing);
      expect(blundCmp.outcomeProspectChanged, isTrue);
    });

    test('calculates Black move centipawn loss accurately from White-positive scores', () {
      const beforeBlack = PositionEvaluation(whiteCp: -120); // +120 for Black
      const afterBlackImproved = PositionEvaluation(
        whiteCp: -240,
      ); // +240 for Black
      const afterBlackWorse = PositionEvaluation(
        whiteCp: 180,
      ); // -180 for Black

      final improved = EvaluationComparisonService.compare(
        evalBefore: beforeBlack,
        evalAfter: afterBlackImproved,
        mover: PlayerColor.black,
      );
      expect(improved.centipawnLoss, 0);
      expect(improved.rawDeltaMoverCp, 120);
      expect(improved.outcomeProspectChanged, isTrue);
      expect(improved.outcomeAfter, OutcomeProspect.winning);

      final deteriorated = EvaluationComparisonService.compare(
        evalBefore: beforeBlack,
        evalAfter: afterBlackWorse,
        mover: PlayerColor.black,
      );
      expect(deteriorated.centipawnLoss, 300);
      expect(deteriorated.rawDeltaMoverCp, -300);
      expect(deteriorated.outcomeAfter, OutcomeProspect.losing);
      expect(deteriorated.outcomeProspectChanged, isTrue);
    });

    test('orders mate scores strictly by distance and flags available vs missed forced mates', () {
      const whiteM1 = PositionEvaluation(whiteMateIn: 1);
      const whiteM5 = PositionEvaluation(whiteMateIn: 5);
      const blackM2 = PositionEvaluation(whiteMateIn: -2);
      const blackCheckmated = PositionEvaluation(
        isTerminal: true,
        matedSide: PlayerColor.black,
      );

      final sM1 = EvaluationNormalizer.toAnchoredScoreCp(
        whiteM1,
        PlayerColor.white,
      )!;
      final sM5 = EvaluationNormalizer.toAnchoredScoreCp(
        whiteM5,
        PlayerColor.white,
      )!;
      final sBlackM2 = EvaluationNormalizer.toAnchoredScoreCp(
        blackM2,
        PlayerColor.white,
      )!;
      final sTermWhite = EvaluationNormalizer.toAnchoredScoreCp(
        blackCheckmated,
        PlayerColor.white,
      )!;
      final sTermBlack = EvaluationNormalizer.toAnchoredScoreCp(
        blackCheckmated,
        PlayerColor.black,
      )!;

      expect(sTermWhite, greaterThan(sM1));
      expect(sM1, greaterThan(sM5));
      expect(sM5, greaterThan(0));
      expect(sBlackM2, lessThan(0));
      expect(sTermBlack, equals(-EvaluationNormalizer.mateAnchorCp));

      final missedMate = EvaluationComparisonService.compare(
        evalBefore: const PositionEvaluation(whiteMateIn: 3),
        evalAfter: const PositionEvaluation(whiteCp: 120),
        mover: PlayerColor.white,
      );
      expect(missedMate.forcedMateAvailable, isTrue);
      expect(missedMate.forcedMateMissed, isTrue);

      final deliveredMate = EvaluationComparisonService.compare(
        evalBefore: whiteM1,
        evalAfter: blackCheckmated,
        mover: PlayerColor.white,
      );
      expect(deliveredMate.forcedMateAvailable, isTrue);
      expect(deliveredMate.forcedMateMissed, isFalse);
      expect(deliveredMate.centipawnLoss, 0);
    });
  });
}
