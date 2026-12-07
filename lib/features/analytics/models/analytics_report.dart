import 'package:flutter/foundation.dart';

import '../../../data/models/game_result.dart';
import '../../../data/models/linked_account.dart';
import 'analytics_filter.dart';

@immutable
class OverallPerformanceStats {
  const OverallPerformanceStats({
    required this.totalGames,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.unknownResults,
    required this.winRate,
    required this.lossRate,
    required this.drawRate,
    required this.avgGamesPerWeek,
    required this.currentStreakDays,
  });

  final int totalGames;
  final int wins;
  final int losses;
  final int draws;
  final int unknownResults;
  final double winRate;
  final double lossRate;
  final double drawRate;
  final double avgGamesPerWeek;
  final int currentStreakDays;
}

@immutable
class PlayingHabitsStats {
  const PlayingHabitsStats({
    required this.mostPlayedTimeControl,
    required this.mostActiveWeekday,
    required this.mostActiveHourLocal,
    required this.avgMoveCount,
    required this.ratedCount,
    required this.casualCount,
    required this.weekdayCounts,
  });

  final TimeControlCategory? mostPlayedTimeControl;
  final int? mostActiveWeekday; // 1=Mon .. 7=Sun
  final int? mostActiveHourLocal; // 0..23
  final double? avgMoveCount;
  final int ratedCount;
  final int casualCount;
  final Map<int, int> weekdayCounts;
}

@immutable
class ColorPerformanceStats {
  const ColorPerformanceStats({
    required this.color,
    required this.totalGames,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.winRate,
    required this.lossRate,
    required this.drawRate,
    required this.avgOpponentRating,
    required this.topOpenings,
    required this.analyzedGamesCount,
    required this.avgAccuracy,
  });

  final PlayerColor color;
  final int totalGames;
  final int wins;
  final int losses;
  final int draws;
  final double winRate;
  final double lossRate;
  final double drawRate;
  final double? avgOpponentRating;
  final List<String> topOpenings;
  final int analyzedGamesCount;
  final double? avgAccuracy;
}

@immutable
class TimeControlStats {
  const TimeControlStats({
    required this.category,
    required this.gamesCount,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.winRate,
    required this.avgOpponentRating,
    required this.avgMoveCount,
    required this.analyzedCount,
    required this.avgAccuracy,
    required this.mistakesPerGame,
    required this.blundersPerGame,
    required this.isLowSample,
  });

  final TimeControlCategory category;
  final int gamesCount;
  final int wins;
  final int losses;
  final int draws;
  final double winRate;
  final double? avgOpponentRating;
  final double? avgMoveCount;
  final int analyzedCount;
  final double? avgAccuracy;
  final double? mistakesPerGame;
  final double? blundersPerGame;
  final bool isLowSample;
}

@immutable
class OpeningStats {
  const OpeningStats({
    required this.normalizedName,
    required this.eco,
    required this.gamesCount,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.winRate,
    required this.avgOpponentRating,
    required this.whiteWinRate,
    required this.blackWinRate,
    required this.mostCommonResult,
    required this.gameIds,
    required this.isLowSample,
  });

  final String normalizedName;
  final String? eco;
  final int gamesCount;
  final int wins;
  final int losses;
  final int draws;
  final double winRate;
  final double? avgOpponentRating;
  final double? whiteWinRate;
  final double? blackWinRate;
  final GameResult mostCommonResult;
  final List<String> gameIds;
  final bool isLowSample;
}

@immutable
class RatingDataPoint {
  const RatingDataPoint({
    required this.timestampUtc,
    required this.rating,
    required this.timeControl,
    required this.gameId,
  });

  final DateTime timestampUtc;
  final int rating;
  final TimeControlCategory timeControl;
  final String gameId;
}

enum RatingTrendDirection { up, down, stable, insufficientData }

@immutable
class PlatformRatingIntelligence {
  const PlatformRatingIntelligence({
    required this.platform,
    required this.accountUsername,
    required this.snapshotRatings,
    required this.points,
    required this.highestRating,
    required this.lowestRating,
    required this.periodDelta,
    required this.volatilityStdDev,
    required this.trendDirection,
  });

  final ChessPlatform platform;
  final String? accountUsername;
  final PlatformRatings? snapshotRatings;
  final List<RatingDataPoint> points;
  final int? highestRating;
  final int? lowestRating;
  final int? periodDelta;
  final double? volatilityStdDev;
  final RatingTrendDirection trendDirection;

  bool get hasGameHistory => points.isNotEmpty;
  bool get hasSnapshotOnly =>
      points.isEmpty && (snapshotRatings?.hasAny ?? false);
}

@immutable
class GameQualityStats {
  const GameQualityStats({
    required this.analyzedGamesCount,
    required this.avgWhiteAccuracy,
    required this.avgBlackAccuracy,
    required this.avgCpLoss,
    required this.inaccuracyPerGame,
    required this.mistakePerGame,
    required this.blunderPerGame,
    required this.missedWinPerGame,
    required this.accuracyPoints,
  });

  final int analyzedGamesCount;
  final double? avgWhiteAccuracy;
  final double? avgBlackAccuracy;
  final double? avgCpLoss;
  final double? inaccuracyPerGame;
  final double? mistakePerGame;
  final double? blunderPerGame;
  final double? missedWinPerGame;
  final List<({DateTime timestampUtc, double accuracy})> accuracyPoints;
}

@immutable
class WeaknessInsight {
  const WeaknessInsight({
    required this.id,
    required this.title,
    required this.summary,
    required this.supportingStats,
    required this.analyzedGamesCount,
    required this.confidenceLabel,
    required this.supportingGameIds,
    required this.suggestedPracticeArea,
  });

  final String id;
  final String title;
  final String summary;
  final String supportingStats;
  final int analyzedGamesCount;
  final String confidenceLabel; // Low, Moderate, Strong
  final List<String> supportingGameIds;
  final String suggestedPracticeArea;
}

@immutable
class PlayerAnalyticsReport {
  const PlayerAnalyticsReport({
    required this.filter,
    required this.sourceLabel,
    required this.matchingGameIds,
    required this.overall,
    required this.habits,
    required this.whiteStats,
    required this.blackStats,
    required this.timeControlStats,
    required this.openings,
    required this.chessComRating,
    required this.lichessRating,
    required this.gameQuality,
    required this.weaknesses,
  });

  final AnalyticsFilter filter;
  final String sourceLabel;
  final List<String> matchingGameIds;
  final OverallPerformanceStats overall;
  final PlayingHabitsStats habits;
  final ColorPerformanceStats whiteStats;
  final ColorPerformanceStats blackStats;
  final List<TimeControlStats> timeControlStats;
  final List<OpeningStats> openings;
  final PlatformRatingIntelligence chessComRating;
  final PlatformRatingIntelligence lichessRating;
  final GameQualityStats gameQuality;
  final List<WeaknessInsight> weaknesses;

  bool get isEmpty => overall.totalGames == 0;
}
