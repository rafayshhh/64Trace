import 'package:flutter/foundation.dart';

import '../../../data/models/game_result.dart';
import '../../analytics/models/analytics_report.dart';

@immutable
class MonthlyActivityPoint {
  const MonthlyActivityPoint({
    required this.month,
    required this.games,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.winRate,
  });

  final int month; // 1..12
  final int games;
  final int wins;
  final int losses;
  final int draws;
  final double winRate;
}

@immutable
class RecapHighlight {
  const RecapHighlight({
    required this.id,
    required this.title,
    required this.value,
    required this.subtitle,
    this.supportingGameId,
  });

  final String id;
  final String title;
  final String value;
  final String subtitle;
  final String? supportingGameId;
}

@immutable
class YearlyRecapReport {
  const YearlyRecapReport({
    required this.year,
    required this.isIncompleteYear,
    required this.availableYears,
    required this.headline,
    required this.totalGames,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.winRate,
    required this.totalPlayingDays,
    required this.longestActiveStreak,
    required this.bestWinStreak,
    required this.mostActiveMonth,
    required this.mostActiveWeekday,
    required this.mostPlayedTimeControl,
    required this.chessComGames,
    required this.lichessGames,
    required this.monthlyActivity,
    required this.dailyCounts,
    required this.whiteStats,
    required this.blackStats,
    required this.chessComRating,
    required this.lichessRating,
    required this.mostPlayedOpening,
    required this.bestOpening,
    required this.mostFrequentOpponentOpening,
    required this.openings,
    required this.analyzedGamesCount,
    required this.bestMovesCount,
    required this.mistakesCount,
    required this.blundersCount,
    required this.missedWinsCount,
    required this.avgAccuracy,
    required this.topImprovementOpportunity,
    required this.trainingSessionsCount,
    required this.trainingAttemptsCount,
    required this.trainingSolvedCount,
    required this.highlights,
  });

  final int year;
  final bool isIncompleteYear;
  final List<int> availableYears;
  final String headline;

  final int totalGames;
  final int wins;
  final int losses;
  final int draws;
  final double winRate;
  final int totalPlayingDays;
  final int longestActiveStreak;
  final int bestWinStreak;
  final int? mostActiveMonth; // 1..12
  final int? mostActiveWeekday; // 1..7
  final TimeControlCategory? mostPlayedTimeControl;
  final int chessComGames;
  final int lichessGames;
  final List<MonthlyActivityPoint> monthlyActivity;
  final Map<DateTime, int> dailyCounts;

  final ColorPerformanceStats whiteStats;
  final ColorPerformanceStats blackStats;
  final PlatformRatingIntelligence chessComRating;
  final PlatformRatingIntelligence lichessRating;

  final OpeningStats? mostPlayedOpening;
  final OpeningStats? bestOpening;
  final String? mostFrequentOpponentOpening;
  final List<OpeningStats> openings;

  final int analyzedGamesCount;
  final int bestMovesCount;
  final int mistakesCount;
  final int blundersCount;
  final int missedWinsCount;
  final double? avgAccuracy;
  final String? topImprovementOpportunity;

  final int trainingSessionsCount;
  final int trainingAttemptsCount;
  final int trainingSolvedCount;

  final List<RecapHighlight> highlights;

  bool get isEmpty => totalGames == 0;
}

@immutable
class YearComparisonReport {
  const YearComparisonReport({
    required this.yearA,
    required this.yearB,
    required this.gamesDelta,
    required this.winRateDelta,
    required this.playingDaysDelta,
    required this.chessComRatingDeltaA,
    required this.chessComRatingDeltaB,
    required this.lichessRatingDeltaA,
    required this.lichessRatingDeltaB,
    required this.topOpeningA,
    required this.topOpeningB,
    required this.topTimeControlA,
    required this.topTimeControlB,
    required this.analyzedGamesDelta,
    required this.trainingSessionsDelta,
  });

  final YearlyRecapReport yearA;
  final YearlyRecapReport yearB;
  final int gamesDelta;
  final double winRateDelta;
  final int playingDaysDelta;
  final int? chessComRatingDeltaA;
  final int? chessComRatingDeltaB;
  final int? lichessRatingDeltaA;
  final int? lichessRatingDeltaB;
  final String? topOpeningA;
  final String? topOpeningB;
  final TimeControlCategory? topTimeControlA;
  final TimeControlCategory? topTimeControlB;
  final int analyzedGamesDelta;
  final int trainingSessionsDelta;
}
