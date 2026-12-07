import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/features/analysis/models/position_evaluation.dart';
import 'package:trace64/features/analysis/services/evaluation_normalizer.dart';

void main() {
  group('EvaluationNormalizer', () {
    test('normalizes White and Black centipawn loss accurately', () {
      const before = PositionEvaluation(whiteCp: 120);
      const afterWhiteBlunder = PositionEvaluation(whiteCp: -80);

      expect(
        EvaluationNormalizer.computeCentipawnLoss(
          evalBefore: before,
          evalAfter: afterWhiteBlunder,
          mover: PlayerColor.white,
        ),
        200,
      );

      // For Black, -80 White cp means +80 Black cp (Black improved).
      expect(
        EvaluationNormalizer.computeCentipawnLoss(
          evalBefore: before,
          evalAfter: afterWhiteBlunder,
          mover: PlayerColor.black,
        ),
        0,
      );
    });

    test(
      'orders mate scores strictly by distance and anchors terminal mate',
      () {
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
      },
    );
  });
}
