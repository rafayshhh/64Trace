/// Training workflows supported by the local Review & Training Center.
enum TrainingMode {
  mistakeReview,
  missedOpportunities,
  mixedPractice,
  openingReview,
  customReview;

  String get displayName => switch (this) {
    TrainingMode.mistakeReview => 'Mistake Review',
    TrainingMode.missedOpportunities => 'Missed Opportunities',
    TrainingMode.mixedPractice => 'Mixed Practice',
    TrainingMode.openingReview => 'Opening Review',
    TrainingMode.customReview => 'Custom Review',
  };

  String get description => switch (this) {
    TrainingMode.mistakeReview =>
      'Revisit mistakes and blunders from your analyzed games.',
    TrainingMode.missedOpportunities =>
      'Find stronger tactics and missed wins your opponent allowed.',
    TrainingMode.mixedPractice =>
      'Practice a balanced mix prioritizing due and recurring positions.',
    TrainingMode.openingReview =>
      'Drill early-game inaccuracies and opening mistakes.',
    TrainingMode.customReview =>
      'Train positions filtered by opening, result, severity, or time period.',
  };
}

/// Evaluation outcome of a candidate move played in a training puzzle.
enum TrainingOutcome {
  correct,
  acceptableAlternative,
  incorrect;

  bool get isPass =>
      this == TrainingOutcome.correct ||
      this == TrainingOutcome.acceptableAlternative;

  String get displayName => switch (this) {
    TrainingOutcome.correct => 'Best Move',
    TrainingOutcome.acceptableAlternative => 'Playable Alternative',
    TrainingOutcome.incorrect => 'Try Again / Review Line',
  };
}

/// Sort orders available in [MistakeLibraryScreen].
enum MistakeSortOrder {
  dateNewest,
  dateOldest,
  severityWorst,
  gameGrouped;

  String get displayName => switch (this) {
    MistakeSortOrder.dateNewest => 'Date (Newest)',
    MistakeSortOrder.dateOldest => 'Date (Oldest)',
    MistakeSortOrder.severityWorst => 'Severity (Worst First)',
    MistakeSortOrder.gameGrouped => 'Grouped by Game',
  };
}

/// Time range presets for filtering analyzed games and mistakes.
enum TimeFilterPeriod {
  all,
  last7Days,
  last30Days,
  last90Days,
  custom;

  String get displayName => switch (this) {
    TimeFilterPeriod.all => 'All Time',
    TimeFilterPeriod.last7Days => 'Last 7 Days',
    TimeFilterPeriod.last30Days => 'Last 30 Days',
    TimeFilterPeriod.last90Days => 'Last 90 Days',
    TimeFilterPeriod.custom => 'Custom Range',
  };
}

/// Grounded improvement category derived from recurring analyzed mistakes.
enum ImprovementCategory {
  tacticalOversights,
  unconvertedWins,
  missedCheckmates,
  openingErrors,
  endgameErrors,
  repeatedEvalDrops;

  String get title => switch (this) {
    ImprovementCategory.tacticalOversights => 'Tactical Oversights & Material',
    ImprovementCategory.unconvertedWins => 'Unconverted Winning Positions',
    ImprovementCategory.missedCheckmates => 'Missed Forced Checkmates',
    ImprovementCategory.openingErrors => 'Opening Mistakes (First 10 Moves)',
    ImprovementCategory.endgameErrors => 'Endgame Precision',
    ImprovementCategory.repeatedEvalDrops => 'Repeated Large Eval Drops',
  };
}
