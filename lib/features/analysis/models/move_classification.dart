/// Move quality classification derived from engine evaluations and tactical context.
enum MoveClassification {
  brilliant,
  great,
  best,
  excellent,
  good,
  inaccuracy,
  mistake,
  blunder,
  missedWin,
  unknown;

  String get displayName => switch (this) {
    MoveClassification.brilliant => 'Brilliant',
    MoveClassification.great => 'Great',
    MoveClassification.best => 'Best',
    MoveClassification.excellent => 'Excellent',
    MoveClassification.good => 'Good',
    MoveClassification.inaccuracy => 'Inaccuracy',
    MoveClassification.mistake => 'Mistake',
    MoveClassification.blunder => 'Blunder',
    MoveClassification.missedWin => 'Missed Win',
    MoveClassification.unknown => 'Unknown',
  };
}

/// Configurable thresholds (in centipawns) for move quality classification.
class ClassificationThresholds {
  const ClassificationThresholds({
    this.brilliantMaxCpLoss = 15,
    this.brilliantMaxAlreadyWinningCp = 300,
    this.greatMaxCpLoss = 15,
    this.greatMinGapToSecondCp = 100,
    this.brilliantMinGapToSecondCp = 80,
    this.excellentMaxCpLoss = 25,
    this.goodMaxCpLoss = 60,
    this.inaccuracyMaxCpLoss = 120,
    this.mistakeMaxCpLoss = 250,
    this.missedWinMinAdvantageCp = 250,
    this.missedWinMinLossCp = 300,
  });

  final int brilliantMaxCpLoss;
  final int brilliantMaxAlreadyWinningCp;
  final int greatMaxCpLoss;
  final int greatMinGapToSecondCp;
  final int brilliantMinGapToSecondCp;
  final int excellentMaxCpLoss;
  final int goodMaxCpLoss;
  final int inaccuracyMaxCpLoss;
  final int mistakeMaxCpLoss;
  final int missedWinMinAdvantageCp;
  final int missedWinMinLossCp;
}
