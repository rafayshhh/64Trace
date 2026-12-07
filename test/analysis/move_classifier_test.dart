import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/features/analysis/models/move_classification.dart';
import 'package:trace64/features/analysis/models/position_evaluation.dart';
import 'package:trace64/features/analysis/services/move_classifier.dart';

void main() {
  const classifier = MoveClassifier();

  test('classifies all centipawn-loss tiers accurately', () {
    const base = PositionEvaluation(whiteCp: 100, bestMoveUci: 'e2e4');

    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'e2e4',
        evalBefore: base,
        evalAfter: const PositionEvaluation(whiteCp: 100),
      ),
      MoveClassification.best,
    );
    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'd2d4',
        evalBefore: base,
        evalAfter: const PositionEvaluation(whiteCp: 80),
      ),
      MoveClassification.excellent,
    );
    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'c2c4',
        evalBefore: base,
        evalAfter: const PositionEvaluation(whiteCp: 50),
      ),
      MoveClassification.good,
    );
    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'a2a3',
        evalBefore: base,
        evalAfter: const PositionEvaluation(whiteCp: 0),
      ),
      MoveClassification.inaccuracy,
    );
    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'h2h3',
        evalBefore: base,
        evalAfter: const PositionEvaluation(whiteCp: -100),
      ),
      MoveClassification.mistake,
    );
    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'g2g4',
        evalBefore: base,
        evalAfter: const PositionEvaluation(whiteCp: -300),
      ),
      MoveClassification.blunder,
    );
  });

  test('classifies brilliant, great, missedWin, and mate blunders', () {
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

    expect(
      classifier.classify(
        mover: PlayerColor.white,
        playedMoveUci: 'a2a3',
        evalBefore: const PositionEvaluation(whiteCp: 400, bestMoveUci: 'd1h5'),
        evalAfter: const PositionEvaluation(whiteCp: 40),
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
}
