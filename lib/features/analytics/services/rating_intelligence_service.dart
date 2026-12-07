import 'dart:math' as math;

import '../../../data/models/chess_game.dart';
import '../../../data/models/game_result.dart';
import '../../../data/models/linked_account.dart';
import '../models/analytics_filter.dart';
import '../models/analytics_report.dart';

/// Computes strict platform-separated rating intelligence from imported
/// [LinkedAccount] snapshots and chronological [ChessGame] player ratings.
class RatingIntelligenceService {
  const RatingIntelligenceService();

  PlatformRatingIntelligence computeForPlatform({
    required ChessPlatform platform,
    required LinkedAccount? account,
    required List<ChessGame> allGames,
    required AnalyticsDateRange dateRange,
    TimeControlCategory? timeControl,
    DateTime? nowUtc,
  }) {
    final utcNow = (nowUtc ?? DateTime.now()).toUtc();
    final cutoff = dateRange.cutoffUtc(utcNow);

    final matching = <ChessGame>[];
    for (final g in allGames) {
      if (g.platform != platform) continue;
      if (timeControl != null && g.timeControlCategory != timeControl) continue;
      final ts = g.playedAtUtc?.toUtc();
      if (ts == null) continue;
      if (cutoff != null && ts.isBefore(cutoff)) continue;
      matching.add(g);
    }

    matching.sort((a, b) => a.playedAtUtc!.compareTo(b.playedAtUtc!));

    final points = <RatingDataPoint>[];
    for (final g in matching) {
      final rating = switch (g.playerColor) {
        PlayerColor.white => g.white.rating,
        PlayerColor.black => g.black.rating,
        null => null,
      };
      if (rating == null || rating <= 0) continue;
      points.add(
        RatingDataPoint(
          timestampUtc: g.playedAtUtc!.toUtc(),
          rating: rating,
          timeControl: g.timeControlCategory,
          gameId: g.id,
        ),
      );
    }

    int? highest;
    int? lowest;
    int? periodDelta;
    double? volatility;
    var trend = RatingTrendDirection.insufficientData;

    if (points.isNotEmpty) {
      highest = points.map((p) => p.rating).reduce(math.max);
      lowest = points.map((p) => p.rating).reduce(math.min);
    }

    if (points.length >= 2) {
      periodDelta = points.last.rating - points.first.rating;
      if (periodDelta >= 15) {
        trend = RatingTrendDirection.up;
      } else if (periodDelta <= -15) {
        trend = RatingTrendDirection.down;
      } else {
        trend = RatingTrendDirection.stable;
      }
    }

    if (points.length >= 3) {
      final deltas = <double>[];
      for (var i = 1; i < points.length; i++) {
        deltas.add((points[i].rating - points[i - 1].rating).toDouble());
      }
      final mean = deltas.reduce((a, b) => a + b) / deltas.length;
      final variance =
          deltas.map((d) => math.pow(d - mean, 2)).reduce((a, b) => a + b) /
          deltas.length;
      volatility = math.sqrt(variance);
    }

    return PlatformRatingIntelligence(
      platform: platform,
      accountUsername: account?.username,
      snapshotRatings: account?.ratings,
      points: points,
      highestRating: highest,
      lowestRating: lowest,
      periodDelta: periodDelta,
      volatilityStdDev: volatility,
      trendDirection: trend,
    );
  }
}
