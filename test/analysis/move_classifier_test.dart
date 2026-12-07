import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/features/analysis/models/move_classification.dart';
import 'package:trace64/features/analysis/models/position_evaluation.dart';
import 'package:trace64/features/analysis/services/move_classifier.dart';

void main() {
  const classifier = MoveClassifier();

  test('classifies exact boundary thresholds for cp loss tiers', () {
    const base = PositionEvaluation(whiteCp: 100, bestMoveUci: 'e2e4');

    // 0 loss -> best
    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'e2e4',
        evalBefore: base,
        evalAfter: const PositionEvaluation(whiteCp: 100),
      ),
      MoveClassification.best,
    );
    // 25 cp -> upper boundary of excellent
    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'd2d4',
        evalBefore: base,
        evalAfter: const PositionEvaluation(whiteCp: 75),
      ),
      MoveClassification.excellent,
    );
    // 26..60 cp -> good
    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'c2c4',
        evalBefore: base,
        evalAfter: const PositionEvaluation(whiteCp: 40),
      ),
      MoveClassification.good,
    );
    // 61..120 cp -> inaccuracy
    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'a2a3',
        evalBefore: base,
        evalAfter: const PositionEvaluation(whiteCp: -20),
      ),
      MoveClassification.inaccuracy,
    );
    // 121..250 cp -> mistake
    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'h2h3',
        evalBefore: base,
        evalAfter: const PositionEvaluation(whiteCp: -150),
      ),
      MoveClassification.mistake,
    );
    // >250 cp -> blunder
    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'g2g4',
        evalBefore: base,
        evalAfter: const PositionEvaluation(whiteCp: -151),
      ),
      MoveClassification.blunder,
    );
  });

  test('classifies brilliant, great, missedWin, and mate blunders without swing abuse', () {
    const multiPvBefore = PositionEvaluation(
      whiteCp: 80,
      bestMoveUci: 'c4f7',
      multiPvLines: [
        PvLine(multiPvIndex: 1, depth: 12, whiteCp: 80, movesUci: ['c4f7']),
        PvLine(multiPvIndex: 2, depth: 12, whiteCp: -40, movesUci: ['d2d3']),
      ],
    );

    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'c4f7',
        evalBefore: multiPvBefore,
        evalAfter: const PositionEvaluation(whiteCp: 85),
        isMaterialSacrifice: true,
      ),
      MoveClassification.brilliant,
    );

    // Large positive evaluation swing without a sacrifice cannot be labeled brilliant.
    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'd2d4',
        evalBefore: const PositionEvaluation(whiteCp: -50, bestMoveUci: 'd2d4'),
        evalAfter: const PositionEvaluation(whiteCp: 350),
        isMaterialSacrifice: false,
      ),
      isNot(MoveClassification.brilliant),
    );

    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'c4f7',
        evalBefore: multiPvBefore,
        evalAfter: const PositionEvaluation(whiteCp: 80),
        isMaterialSacrifice: false,
      ),
      MoveClassification.great,
    );

    // Winning advantage lost into drawish territory -> missedWin (not ordinary mistake)
    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'a2a3',
        evalBefore: const PositionEvaluation(whiteCp: 400, bestMoveUci: 'd1h5'),
        evalAfter: const PositionEvaluation(whiteCp: 40),
      ),
      MoveClassification.missedWin,
    );

    // Missed forced mate into near-equal -> missedWin
    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'a2a3',
        evalBefore: const PositionEvaluation(
          whiteMateIn: 2,
          bestMoveUci: 'd1h5',
        ),
        evalAfter: const PositionEvaluation(whiteCp: 90),
      ),
      MoveClassification.missedWin,
    );

    expect(
      classifier.classify(
        mover: PlayerColor.black,
        playedMoveUci: 'g7g5',
        evalBefore: const PositionEvaluation(whiteCp: 0, bestMoveUci: 'e7e5'),
        evalAfter: const PositionEvaluation(whiteMateIn: 2),
      ),
      MoveClassification.blunder,
    );
  });

  test('classifies forced moves strictly as forced and returns unknown when evidence is missing', () {
    // Only 1 legal move: never brilliant or blunder even with sacrifice/mate flags.
    expect(
      classifier.classify(
        mover: PlayerColor.black,
        playedMoveUci: 'g8h8',
        evalBefore: const PositionEvaluation(
          whiteCp: -50,
          bestMoveUci: 'g8h8',
          multiPvLines: [
            PvLine(
              multiPvIndex: 1,
              depth: 12,
              whiteCp: -50,
              movesUci: ['g8h8'],
            ),
            PvLine(
              multiPvIndex: 2,
              depth: 12,
              whiteCp: 500,
              movesUci: ['g8f8'],
            ),
          ],
        ),
        evalAfter: const PositionEvaluation(whiteMateIn: 1),
        isMaterialSacrifice: true,
        isForcedMove: true,
      ),
      MoveClassification.forced,
    );

    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'e2e4',
        evalBefore: const PositionEvaluation(),
        evalAfter: const PositionEvaluation(whiteCp: 20),
      ),
      MoveClassification.unknown,
    );
  });
}
