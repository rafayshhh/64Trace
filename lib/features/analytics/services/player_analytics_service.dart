import 'dart:math' as math;

import '../../../data/models/chess_game.dart';
import '../../../data/models/game_result.dart';
import '../../../data/models/linked_account.dart';
import '../../analysis/models/game_analysis.dart';
import '../../analysis/models/move_classification.dart';
import '../models/analytics_filter.dart';
import '../models/analytics_report.dart';
import 'opening_normalizer.dart';
import 'rating_intelligence_service.dart';
import 'weakness_detection_service.dart';

/// Pure aggregation service turning stored [ChessGame], [LinkedAccount], and
/// [GameAnalysis] records into a [PlayerAnalyticsReport].
class PlayerAnalyticsService {
  const PlayerAnalyticsService({
    this.ratingService = const RatingIntelligenceService(),
    this.weaknessService = const WeaknessDetectionService(),
  });

  final RatingIntelligenceService ratingService;
  final WeaknessDetectionService weaknessService;

  static const int minSampleThreshold = 5;

  PlayerAnalyticsReport buildReport({
    required List<ChessGame> allGames,
    required GameAnalysis? Function(String gameId) analysisLookup,
    required LinkedAccount? chessComAccount,
    required LinkedAccount? lichessAccount,
    required AnalyticsFilter filter,
    DateTime? nowUtc,
  }) {
    final utcNow = (nowUtc ?? DateTime.now()).toUtc();
    final cutoff = filter.dateRange.cutoffUtc(utcNow);
    final openingFilter = filter.openingQuery?.trim().toLowerCase();

    final filtered = <ChessGame>[];
    for (final g in allGames) {
      final platformReq = filter.platformScope.singlePlatform;
      if (platformReq != null && g.platform != platformReq) continue;

      if (cutoff != null) {
        final ts = (g.playedAtUtc ?? g.importedAtUtc).toUtc();
        if (ts.isBefore(cutoff)) continue;
      }

      if (filter.timeControl != null &&
          g.timeControlCategory != filter.timeControl) {
        continue;
      }
      if (filter.color != null && g.playerColor != filter.color) continue;
      if (filter.ratedFilter == AnalyticsRatedFilter.ratedOnly &&
          g.rated != true) {
        continue;
      }
      if (filter.ratedFilter == AnalyticsRatedFilter.casualOnly &&
          g.rated != false) {
        continue;
      }
      if (filter.result != null && g.result != filter.result) continue;

      if (openingFilter != null && openingFilter.isNotEmpty) {
        final norm = OpeningNormalizer.normalize(
          g.opening,
          eco: g.eco,
        ).toLowerCase();
        if (!norm.contains(openingFilter) &&
            !(g.eco?.toLowerCase().contains(openingFilter) ?? false)) {
          continue;
        }
      }

      filtered.add(g);
    }

    final overall = _computeOverall(filtered, utcNow);
    final habits = _computeHabits(filtered, analysisLookup);
    final whiteStats = _computeColorStats(
      filtered,
      PlayerColor.white,
      analysisLookup,
    );
    final blackStats = _computeColorStats(
      filtered,
      PlayerColor.black,
      analysisLookup,
    );
    final timeControls = _computeTimeControlStats(filtered, analysisLookup);
    final openings = _computeOpeningStats(filtered);
    final quality = _computeGameQuality(filtered, analysisLookup);

    final chessComRating = ratingService.computeForPlatform(
      platform: ChessPlatform.chessCom,
      account: chessComAccount,
      allGames: allGames,
      dateRange: filter.dateRange,
      timeControl: filter.timeControl,
      nowUtc: utcNow,
    );
    final lichessRating = ratingService.computeForPlatform(
      platform: ChessPlatform.lichess,
      account: lichessAccount,
      allGames: allGames,
      dateRange: filter.dateRange,
      timeControl: filter.timeControl,
      nowUtc: utcNow,
    );

    final weaknesses = weaknessService.detect(
      games: filtered,
      analysisLookup: analysisLookup,
      openings: openings,
      timeControls: timeControls,
    );

    return PlayerAnalyticsReport(
      filter: filter,
      sourceLabel: filter.platformScope.displayName,
      matchingGameIds: filtered.map((g) => g.id).toList(),
      overall: overall,
      habits: habits,
      whiteStats: whiteStats,
      blackStats: blackStats,
      timeControlStats: timeControls,
      openings: openings,
      chessComRating: chessComRating,
      lichessRating: lichessRating,
      gameQuality: quality,
      weaknesses: weaknesses,
    );
  }

  static ({int wins, int losses, int draws, int unknown}) _tallyOutcomes(
    List<ChessGame> games,
  ) {
    var wins = 0;
    var losses = 0;
    var draws = 0;
    var unknown = 0;
    for (final g in games) {
      if (g.result == GameResult.draw) {
        draws++;
      } else if (g.playerColor == null || g.result == GameResult.unknown) {
        unknown++;
      } else if ((g.playerColor == PlayerColor.white &&
              g.result == GameResult.whiteWin) ||
          (g.playerColor == PlayerColor.black &&
              g.result == GameResult.blackWin)) {
        wins++;
      } else {
        losses++;
      }
    }
    return (wins: wins, losses: losses, draws: draws, unknown: unknown);
  }

  static OverallPerformanceStats _computeOverall(
    List<ChessGame> games,
    DateTime utcNow,
  ) {
    final t = _tallyOutcomes(games);
    final decided = t.wins + t.losses + t.draws;
    final winRate = decided == 0 ? 0.0 : t.wins / decided;
    final lossRate = decided == 0 ? 0.0 : t.losses / decided;
    final drawRate = decided == 0 ? 0.0 : t.draws / decided;

    final dated = games
        .map((g) => g.playedAtUtc?.toLocal())
        .whereType<DateTime>()
        .toList();

    var avgPerWeek = 0.0;
    var streak = 0;
    if (dated.isNotEmpty) {
      dated.sort();
      final spanDays = math.max(
        1,
        dated.last.difference(dated.first).inDays + 1,
      );
      avgPerWeek = dated.length / (spanDays / 7.0);

      final activeDays = dated
          .map((d) => DateTime(d.year, d.month, d.day))
          .toSet();
      final localNow = utcNow.toLocal();
      var cursor = DateTime(localNow.year, localNow.month, localNow.day);
      if (!activeDays.contains(cursor)) {
        cursor = cursor.subtract(const Duration(days: 1));
      }
      while (activeDays.contains(cursor)) {
        streak++;
        cursor = cursor.subtract(const Duration(days: 1));
      }
    }

    return OverallPerformanceStats(
      totalGames: games.length,
      wins: t.wins,
      losses: t.losses,
      draws: t.draws,
      unknownResults: t.unknown,
      winRate: winRate,
      lossRate: lossRate,
      drawRate: drawRate,
      avgGamesPerWeek: avgPerWeek,
      currentStreakDays: streak,
    );
  }

  static PlayingHabitsStats _computeHabits(
    List<ChessGame> games,
    GameAnalysis? Function(String gameId) analysisLookup,
  ) {
    final tcCounts = <TimeControlCategory, int>{};
    final weekdayCounts = <int, int>{};
    final hourCounts = <int, int>{};
    var ratedCount = 0;
    var casualCount = 0;
    var totalMoves = 0;
    var moveCountSamples = 0;

    for (final g in games) {
      tcCounts[g.timeControlCategory] =
          (tcCounts[g.timeControlCategory] ?? 0) + 1;
      if (g.rated == true) ratedCount++;
      if (g.rated == false) casualCount++;

      final ts = g.playedAtUtc?.toLocal();
      if (ts != null) {
        weekdayCounts[ts.weekday] = (weekdayCounts[ts.weekday] ?? 0) + 1;
        hourCounts[ts.hour] = (hourCounts[ts.hour] ?? 0) + 1;
      }

      final analysis = analysisLookup(g.id);
      if (analysis != null && analysis.moves.isNotEmpty) {
        totalMoves += (analysis.moves.length / 2).ceil();
        moveCountSamples++;
      }
    }

    TimeControlCategory? topTc;
    var topTcCount = 0;
    for (final entry in tcCounts.entries) {
      if (entry.value > topTcCount) {
        topTcCount = entry.value;
        topTc = entry.key;
      }
    }

    int? topWeekday;
    var topWeekdayCount = 0;
    for (final entry in weekdayCounts.entries) {
      if (entry.value > topWeekdayCount) {
        topWeekdayCount = entry.value;
        topWeekday = entry.key;
      }
    }

    int? topHour;
    if (hourCounts.isNotEmpty && games.length >= 3) {
      var topHourCount = 0;
      for (final entry in hourCounts.entries) {
        if (entry.value > topHourCount) {
          topHourCount = entry.value;
          topHour = entry.key;
        }
      }
    }

    return PlayingHabitsStats(
      mostPlayedTimeControl: topTc,
      mostActiveWeekday: topWeekday,
      mostActiveHourLocal: topHour,
      avgMoveCount: moveCountSamples == 0
          ? null
          : totalMoves / moveCountSamples,
      ratedCount: ratedCount,
      casualCount: casualCount,
      weekdayCounts: weekdayCounts,
    );
  }

  static ColorPerformanceStats _computeColorStats(
    List<ChessGame> games,
    PlayerColor color,
    GameAnalysis? Function(String gameId) analysisLookup,
  ) {
    final matching = games.where((g) => g.playerColor == color).toList();
    final t = _tallyOutcomes(matching);
    final decided = t.wins + t.losses + t.draws;

    var oppRatingSum = 0;
    var oppRatingCount = 0;
    final openingCounts = <String, int>{};
    var accSum = 0.0;
    var accCount = 0;

    for (final g in matching) {
      final oppRating = color == PlayerColor.white
          ? g.black.rating
          : g.white.rating;
      if (oppRating != null && oppRating > 0) {
        oppRatingSum += oppRating;
        oppRatingCount++;
      }

      final op = OpeningNormalizer.normalize(g.opening, eco: g.eco);
      openingCounts[op] = (openingCounts[op] ?? 0) + 1;

      final analysis = analysisLookup(g.id);
      final acc = color == PlayerColor.white
          ? analysis?.whiteAccuracy
          : analysis?.blackAccuracy;
      if (acc != null) {
        accSum += acc;
        accCount++;
      }
    }

    final topOpenings = openingCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return ColorPerformanceStats(
      color: color,
      totalGames: matching.length,
      wins: t.wins,
      losses: t.losses,
      draws: t.draws,
      winRate: decided == 0 ? 0.0 : t.wins / decided,
      lossRate: decided == 0 ? 0.0 : t.losses / decided,
      drawRate: decided == 0 ? 0.0 : t.draws / decided,
      avgOpponentRating: oppRatingCount == 0
          ? null
          : oppRatingSum / oppRatingCount,
      topOpenings: topOpenings.take(3).map((e) => e.key).toList(),
      analyzedGamesCount: accCount,
      avgAccuracy: accCount == 0 ? null : accSum / accCount,
    );
  }

  static List<TimeControlStats> _computeTimeControlStats(
    List<ChessGame> games,
    GameAnalysis? Function(String gameId) analysisLookup,
  ) {
    final byTc = <TimeControlCategory, List<ChessGame>>{};
    for (final g in games) {
      byTc.putIfAbsent(g.timeControlCategory, () => []).add(g);
    }

    final list = <TimeControlStats>[];
    for (final entry in byTc.entries) {
      final group = entry.value;
      final t = _tallyOutcomes(group);
      final decided = t.wins + t.losses + t.draws;

      var oppSum = 0;
      var oppCount = 0;
      var moveSum = 0;
      var moveCount = 0;
      var accSum = 0.0;
      var accCount = 0;
      var mistakes = 0;
      var blunders = 0;

      for (final g in group) {
        final opp = g.playerColor == PlayerColor.white
            ? g.black.rating
            : (g.playerColor == PlayerColor.black ? g.white.rating : null);
        if (opp != null && opp > 0) {
          oppSum += opp;
          oppCount++;
        }

        final a = analysisLookup(g.id);
        if (a != null && a.moves.isNotEmpty) {
          moveSum += (a.moves.length / 2).ceil();
          moveCount++;
          final acc = g.playerColor == PlayerColor.white
              ? a.whiteAccuracy
              : (g.playerColor == PlayerColor.black
                    ? a.blackAccuracy
                    : a.whiteAccuracy);
          if (acc != null) {
            accSum += acc;
            accCount++;
          }
          for (final m in a.moves) {
            if (g.playerColor != null && m.side != g.playerColor) continue;
            if (m.classification == MoveClassification.mistake) mistakes++;
            if (m.classification == MoveClassification.blunder) blunders++;
          }
        }
      }

      list.add(
        TimeControlStats(
          category: entry.key,
          gamesCount: group.length,
          wins: t.wins,
          losses: t.losses,
          draws: t.draws,
          winRate: decided == 0 ? 0.0 : t.wins / decided,
          avgOpponentRating: oppCount == 0 ? null : oppSum / oppCount,
          avgMoveCount: moveCount == 0 ? null : moveSum / moveCount,
          analyzedCount: moveCount,
          avgAccuracy: accCount == 0 ? null : accSum / accCount,
          mistakesPerGame: moveCount == 0 ? null : mistakes / moveCount,
          blundersPerGame: moveCount == 0 ? null : blunders / moveCount,
          isLowSample: group.length < minSampleThreshold,
        ),
      );
    }

    list.sort((a, b) => b.gamesCount.compareTo(a.gamesCount));
    return list;
  }

  static List<OpeningStats> _computeOpeningStats(List<ChessGame> games) {
    final grouped = <String, List<ChessGame>>{};
    final displayNames = <String, String>{};
    final ecos = <String, String?>{};

    for (final g in games) {
      final norm = OpeningNormalizer.normalize(g.opening, eco: g.eco);
      final key = norm.toLowerCase();
      grouped.putIfAbsent(key, () => []).add(g);
      displayNames[key] ??= norm;
      ecos[key] ??= g.eco;
    }

    final list = <OpeningStats>[];
    for (final entry in grouped.entries) {
      final group = entry.value;
      final t = _tallyOutcomes(group);
      final decided = t.wins + t.losses + t.draws;

      final whiteGames = group
          .where((g) => g.playerColor == PlayerColor.white)
          .toList();
      final blackGames = group
          .where((g) => g.playerColor == PlayerColor.black)
          .toList();
      final wTally = _tallyOutcomes(whiteGames);
      final bTally = _tallyOutcomes(blackGames);
      final wDecided = wTally.wins + wTally.losses + wTally.draws;
      final bDecided = bTally.wins + bTally.losses + bTally.draws;

      var oppSum = 0;
      var oppCount = 0;
      for (final g in group) {
        final opp = g.playerColor == PlayerColor.white
            ? g.black.rating
            : (g.playerColor == PlayerColor.black ? g.white.rating : null);
        if (opp != null && opp > 0) {
          oppSum += opp;
          oppCount++;
        }
      }

      var mostCommon = GameResult.unknown;
      if (t.wins >= t.losses && t.wins >= t.draws && t.wins > 0) {
        mostCommon = GameResult.whiteWin; // represents player win contextually
      } else if (t.losses >= t.wins && t.losses >= t.draws && t.losses > 0) {
        mostCommon = GameResult.blackWin;
      } else if (t.draws > 0) {
        mostCommon = GameResult.draw;
      }

      list.add(
        OpeningStats(
          normalizedName: displayNames[entry.key]!,
          eco: ecos[entry.key],
          gamesCount: group.length,
          wins: t.wins,
          losses: t.losses,
          draws: t.draws,
          winRate: decided == 0 ? 0.0 : t.wins / decided,
          avgOpponentRating: oppCount == 0 ? null : oppSum / oppCount,
          whiteWinRate: wDecided == 0 ? null : wTally.wins / wDecided,
          blackWinRate: bDecided == 0 ? null : bTally.wins / bDecided,
          mostCommonResult: mostCommon,
          gameIds: group.map((g) => g.id).toList(),
          isLowSample: group.length < minSampleThreshold,
        ),
      );
    }

    list.sort((a, b) => b.gamesCount.compareTo(a.gamesCount));
    return list;
  }

  static GameQualityStats _computeGameQuality(
    List<ChessGame> games,
    GameAnalysis? Function(String gameId) analysisLookup,
  ) {
    var analyzedCount = 0;
    var wAccSum = 0.0;
    var wAccCount = 0;
    var bAccSum = 0.0;
    var bAccCount = 0;
    var cpLossSum = 0.0;
    var cpLossCount = 0;
    var inaccuracies = 0;
    var mistakes = 0;
    var blunders = 0;
    var missedWins = 0;
    final accuracyPoints = <({DateTime timestampUtc, double accuracy})>[];

    final chronological = List<ChessGame>.of(games)
      ..sort(
        (a, b) => (a.playedAtUtc ?? a.importedAtUtc).compareTo(
          b.playedAtUtc ?? b.importedAtUtc,
        ),
      );

    for (final g in chronological) {
      final a = analysisLookup(g.id);
      if (a == null || a.moves.isEmpty) continue;
      analyzedCount++;

      if (a.whiteAccuracy != null) {
        wAccSum += a.whiteAccuracy!;
        wAccCount++;
      }
      if (a.blackAccuracy != null) {
        bAccSum += a.blackAccuracy!;
        bAccCount++;
      }

      final playerAcc = g.playerColor == PlayerColor.black
          ? a.blackAccuracy
          : a.whiteAccuracy;
      if (playerAcc != null) {
        accuracyPoints.add((
          timestampUtc: (g.playedAtUtc ?? g.importedAtUtc).toUtc(),
          accuracy: playerAcc,
        ));
      }

      final playerCp = g.playerColor == PlayerColor.black
          ? a.blackAvgCpLoss
          : a.whiteAvgCpLoss;
      if (playerCp != null) {
        cpLossSum += playerCp;
        cpLossCount++;
      }

      for (final m in a.moves) {
        if (g.playerColor != null && m.side != g.playerColor) continue;
        switch (m.classification) {
          case MoveClassification.inaccuracy:
            inaccuracies++;
          case MoveClassification.mistake:
            mistakes++;
          case MoveClassification.blunder:
            blunders++;
          case MoveClassification.missedWin:
            missedWins++;
          default:
            break;
        }
      }
    }

    return GameQualityStats(
      analyzedGamesCount: analyzedCount,
      avgWhiteAccuracy: wAccCount == 0 ? null : wAccSum / wAccCount,
      avgBlackAccuracy: bAccCount == 0 ? null : bAccSum / bAccCount,
      avgCpLoss: cpLossCount == 0 ? null : cpLossSum / cpLossCount,
      inaccuracyPerGame: analyzedCount == 0
          ? null
          : inaccuracies / analyzedCount,
      mistakePerGame: analyzedCount == 0 ? null : mistakes / analyzedCount,
      blunderPerGame: analyzedCount == 0 ? null : blunders / analyzedCount,
      missedWinPerGame: analyzedCount == 0 ? null : missedWins / analyzedCount,
      accuracyPoints: accuracyPoints,
    );
  }
}
