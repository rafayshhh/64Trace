import '../models/move_classification.dart';
import 'evaluation_normalizer.dart';

/// Generates concise, neutral, strictly evidence-grounded move explanations.
///
/// Only states claims directly verified by engine evaluation metrics, forced-mate
/// flags, legality counts, and confirmed post-reply material changes.
abstract final class MoveExplanationService {
  static String? explain({
    required MoveClassification classification,
    required EvaluationComparisonResult comparison,
    String? bestMoveSan,
    bool isMaterialSacrifice = false,
    bool materialLostConfirmed = false,
  }) {
    if (classification == MoveClassification.unknown) {
      return null;
    }

    final cpLoss = comparison.centipawnLoss ?? 0;
    final afterScore = comparison.afterMoverScoreCp ?? 0;
    final beforeScore = comparison.beforeMoverScoreCp ?? 0;
    final bestSuffix = bestMoveSan != null
        ? ' ($bestMoveSan was preferred)'
        : '';

    return switch (classification) {
      MoveClassification.forced =>
        'Only legal move available in this position.',
      MoveClassification.brilliant =>
        isMaterialSacrifice
            ? 'A sound sacrificial continuation that sacrifices material while maintaining top engine evaluation.'
            : 'A strong, resourceful continuation in a complex position.',
      MoveClassification.great =>
        beforeScore < -100 && afterScore >= 0
            ? 'A critical defensive resource that shifts the position back to equality or better.'
            : 'The clearest top continuation separating itself from alternative candidate moves.',
      MoveClassification.best =>
        afterScore >= 250
            ? 'You maintained a winning position with the strongest available continuation.'
            : 'This was the strongest available continuation.',
      MoveClassification.excellent =>
        cpLoss == 0
            ? 'This maintained full evaluation parity with the top engine choice.'
            : 'Very strong continuation with minimal evaluation loss ($cpLoss cp).',
      MoveClassification.good =>
        'Solid practical choice keeping the evaluation within balanced bounds ($cpLoss cp loss).',
      MoveClassification.inaccuracy =>
        'A minor inaccuracy losing $cpLoss cp$bestSuffix; slightly more accurate play was available.',
      MoveClassification.missedWin =>
        comparison.forcedMateMissed
            ? 'You missed a forced checkmate sequence$bestSuffix.'
            : 'You missed an opportunity to secure a winning advantage$bestSuffix.',
      MoveClassification.mistake =>
        comparison.outcomeProspectChanged
            ? 'This move weakened your position prospects ($cpLoss cp loss)$bestSuffix.'
            : 'A clear mistake losing $cpLoss cp$bestSuffix and granting the opponent stronger counterplay.',
      MoveClassification.blunder => _explainBlunder(
        comparison: comparison,
        cpLoss: cpLoss,
        bestSuffix: bestSuffix,
        materialLostConfirmed: materialLostConfirmed,
      ),
      MoveClassification.unknown => null,
    };
  }

  static String _explainBlunder({
    required EvaluationComparisonResult comparison,
    required int cpLoss,
    required String bestSuffix,
    required bool materialLostConfirmed,
  }) {
    if (comparison.forcedMateAllowedToOpponent) {
      return 'This move allowed your opponent a forced checkmate sequence$bestSuffix.';
    }
    if (materialLostConfirmed) {
      return 'This move allowed your opponent to win material ($cpLoss cp loss)$bestSuffix.';
    }
    if (comparison.outcomeProspectChanged) {
      return 'This move gave your opponent a strong tactical opportunity ($cpLoss cp loss)$bestSuffix.';
    }
    return 'A critical error losing $cpLoss cp$bestSuffix that substantially worsened your position.';
  }
}
