import 'dart:math' as math;

import '../../../data/models/chess_game.dart';
import '../../../data/models/game_result.dart';
import '../../../data/models/linked_account.dart';
import '../../../data/services/contribution_aggregator.dart';
import '../../analysis/models/game_analysis.dart';
import '../../analysis/models/move_classification.dart';
import '../../analytics/models/analytics_filter.dart';
import '../../analytics/models/analytics_report.dart';
import '../../analytics/services/opening_normalizer.dart';
import '../../analytics/services/player_analytics_service.dart';
import '../../analytics/services/rating_intelligence_service.dart';
import '../../training/models/training_records.dart';
import '../models/yearly_recap.dart';

/// Builds [YearlyRecapReport] and [YearComparisonReport] strictly from local
/// records, reusing [ContributionAggregator], [PlayerAnalyticsService], and
/// [RatingIntelligenceService].
class YearlyRecapService {
  const YearlyRecapService({
    this.contributionAggregator = const ContributionAggregator(),
    this.analyticsService = const PlayerAnalyticsService(),
    this.ratingService = const RatingIntelligenceService(),
  });

  final ContributionAggregator contributionAggregator;
  final PlayerAnalyticsService analyticsService;
  final RatingIntelligenceService ratingService;

  static const List<String> monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  List<int> extractAvailableYears(
    List<ChessGame> allGames, {
    Duration? timezoneOffset,
    DateTime? nowUtc,
  }) {
    final currentYear = _toLocal(
      (nowUtc ?? DateTime.now()).toUtc(),
      timezoneOffset,
    ).year;
    final years = <int>{currentYear};
    for (final g in allGames) {
      final utc = g.playedAtUtc;
      if (utc == null) continue;
      years.add(_toLocal(utc, timezoneOffset).year);
    }
    final sorted = years.toList()..sort((a, b) => b.compareTo(a));
    return sorted;
  }

  YearlyRecapReport buildRecap({
    required int year,
    required List<ChessGame> allGames,
    required GameAnalysis? Function(String gameId) analysisLookup,
    required LinkedAccount? chessComAccount,
    required LinkedAccount? lichessAccount,
    required List<TrainingSessionRecord> trainingSessions,
    required List<TrainingAttempt> trainingAttempts,
    Duration? timezoneOffset,
    DateTime? nowUtc,
  }) {
    final utcNow = (nowUtc ?? DateTime.now()).toUtc();
    final localNow = _toLocal(utcNow, timezoneOffset);
    final isIncompleteYear = year >= localNow.year;
    final availableYears = extractAvailableYears(
      allGames,
      timezoneOffset: timezoneOffset,
      nowUtc: utcNow,
    );

    final contrib = contributionAggregator.aggregate(
      allGames,
      year: year,
      timezoneOffset: timezoneOffset,
    );

    final yearGames = <ChessGame>[];
    final seenIds = <String>{};
    for (final g in allGames) {
      if (!seenIds.add(g.id)) continue;
      final utc = g.playedAtUtc;
      if (utc == null) continue;
      if (_toLocal(utc, timezoneOffset).year == year) {
        yearGames.add(g);
      }
    }

    final analytics = analyticsService.buildReport(
      allGames: yearGames,
      analysisLookup: analysisLookup,
      chessComAccount: chessComAccount,
      lichessAccount: lichessAccount,
      filter: const AnalyticsFilter(),
      nowUtc: utcNow,
    );

    final chessComRating = ratingService.computeForPlatform(
      platform: ChessPlatform.chessCom,
      account: chessComAccount,
      allGames: yearGames,
      dateRange: AnalyticsDateRange.allTime,
      nowUtc: utcNow,
    );
    final lichessRating = ratingService.computeForPlatform(
      platform: ChessPlatform.lichess,
      account: lichessAccount,
      allGames: yearGames,
      dateRange: AnalyticsDateRange.allTime,
      nowUtc: utcNow,
    );

    final monthly = _computeMonthly(yearGames, timezoneOffset);
    int? mostActiveMonth;
    var mostActiveMonthGames = 0;
    for (final m in monthly) {
      if (m.games > mostActiveMonthGames) {
        mostActiveMonthGames = m.games;
        mostActiveMonth = m.month;
      }
    }

    final longestStreak = _computeLongestActiveStreak(contrib.dailyCounts);
    final bestWinStreak = _computeBestWinStreak(yearGames);

    final oppOpenings = <String, int>{};
    for (final g in yearGames) {
      if (g.playerColor == PlayerColor.black) {
        final op = OpeningNormalizer.normalize(g.opening, eco: g.eco);
        oppOpenings[op] = (oppOpenings[op] ?? 0) + 1;
      }
    }
    String? mostFreqOppOpening;
    var oppMax = 0;
    for (final e in oppOpenings.entries) {
      if (e.value > oppMax) {
        oppMax = e.value;
        mostFreqOppOpening = e.key;
      }
    }

    final bestOpening = analytics.openings
        .where((o) => !o.isLowSample)
        .fold<OpeningStats?>(
          null,
          (best, cur) =>
              best == null || cur.winRate > best.winRate ? cur : best,
        );

    final analysisStats = _computeAnalysisSummary(yearGames, analysisLookup);

    final yearSessions = trainingSessions
        .where((s) => _toLocal(s.completedAtUtc, timezoneOffset).year == year)
        .toList();
    final yearAttempts = trainingAttempts
        .where((a) => _toLocal(a.attemptedAtUtc, timezoneOffset).year == year)
        .toList();
    final solvedCount = yearAttempts.where((a) => a.outcome.isPass).length;

    final headline = _buildHeadline(
      year: year,
      totalGames: contrib.totalGames,
      mostActiveMonth: mostActiveMonth,
      mostPlayedTc: analytics.habits.mostPlayedTimeControl,
      longestStreak: longestStreak,
    );

    final highlights = _buildHighlights(
      yearGames: yearGames,
      analysisLookup: analysisLookup,
      contrib: contrib,
      monthly: monthly,
      bestWinStreak: bestWinStreak,
      mostPlayedOpening: analytics.openings.firstOrNull,
      mostPlayedTc: analytics.habits.mostPlayedTimeControl,
      chessComRating: chessComRating,
      lichessRating: lichessRating,
      whiteCount: analytics.whiteStats.totalGames,
      blackCount: analytics.blackStats.totalGames,
    );

    return YearlyRecapReport(
      year: year,
      isIncompleteYear: isIncompleteYear,
      availableYears: availableYears,
      headline: headline,
      totalGames: contrib.totalGames,
      wins: contrib.wins,
      losses: contrib.losses,
      draws: contrib.draws,
      winRate: analytics.overall.winRate,
      totalPlayingDays: contrib.activeDays,
      longestActiveStreak: longestStreak,
      bestWinStreak: bestWinStreak,
      mostActiveMonth: mostActiveMonth,
      mostActiveWeekday: analytics.habits.mostActiveWeekday,
      mostPlayedTimeControl: analytics.habits.mostPlayedTimeControl,
      chessComGames: contrib.chessComGames,
      lichessGames: contrib.lichessGames,
      monthlyActivity: monthly,
      dailyCounts: contrib.dailyCounts,
      whiteStats: analytics.whiteStats,
      blackStats: analytics.blackStats,
      chessComRating: chessComRating,
      lichessRating: lichessRating,
      mostPlayedOpening: analytics.openings.firstOrNull,
      bestOpening: bestOpening,
      mostFrequentOpponentOpening: mostFreqOppOpening,
      openings: analytics.openings,
      analyzedGamesCount: analysisStats.analyzedCount,
      bestMovesCount: analysisStats.bestMoves,
      mistakesCount: analysisStats.mistakes,
      blundersCount: analysisStats.blunders,
      missedWinsCount: analysisStats.missedWins,
      avgAccuracy: analysisStats.avgAccuracy,
      topImprovementOpportunity: analytics.weaknesses.firstOrNull?.title,
      trainingSessionsCount: yearSessions.length,
      trainingAttemptsCount: yearAttempts.length,
      trainingSolvedCount: solvedCount,
      highlights: highlights,
    );
  }

  YearComparisonReport compareYears(YearlyRecapReport a, YearlyRecapReport b) {
    return YearComparisonReport(
      yearA: a,
      yearB: b,
      gamesDelta: a.totalGames - b.totalGames,
      winRateDelta: a.winRate - b.winRate,
      playingDaysDelta: a.totalPlayingDays - b.totalPlayingDays,
      chessComRatingDeltaA: a.chessComRating.periodDelta,
      chessComRatingDeltaB: b.chessComRating.periodDelta,
      lichessRatingDeltaA: a.lichessRating.periodDelta,
      lichessRatingDeltaB: b.lichessRating.periodDelta,
      topOpeningA: a.mostPlayedOpening?.normalizedName,
      topOpeningB: b.mostPlayedOpening?.normalizedName,
      topTimeControlA: a.mostPlayedTimeControl,
      topTimeControlB: b.mostPlayedTimeControl,
      analyzedGamesDelta: a.analyzedGamesCount - b.analyzedGamesCount,
      trainingSessionsDelta: a.trainingSessionsCount - b.trainingSessionsCount,
    );
  }

  static DateTime _toLocal(DateTime utc, Duration? timezoneOffset) =>
      timezoneOffset != null ? utc.toUtc().add(timezoneOffset) : utc.toLocal();

  static List<MonthlyActivityPoint> _computeMonthly(
    List<ChessGame> games,
    Duration? timezoneOffset,
  ) {
    final buckets = List.generate(12, (_) => <ChessGame>[]);
    for (final g in games) {
      final local = _toLocal(g.playedAtUtc!, timezoneOffset);
      buckets[local.month - 1].add(g);
    }
    return [for (var m = 1; m <= 12; m++) _summarizeMonth(m, buckets[m - 1])];
  }

  static MonthlyActivityPoint _summarizeMonth(
    int month,
    List<ChessGame> games,
  ) {
    var wins = 0;
    var losses = 0;
    var draws = 0;
    for (final g in games) {
      if (g.result == GameResult.draw) {
        draws++;
      } else if (g.playerColor != null && g.result != GameResult.unknown) {
        final won =
            (g.playerColor == PlayerColor.white &&
                g.result == GameResult.whiteWin) ||
            (g.playerColor == PlayerColor.black &&
                g.result == GameResult.blackWin);
        if (won) {
          wins++;
        } else {
          losses++;
        }
      }
    }
    final decided = wins + losses + draws;
    return MonthlyActivityPoint(
      month: month,
      games: games.length,
      wins: wins,
      losses: losses,
      draws: draws,
      winRate: decided == 0 ? 0.0 : wins / decided,
    );
  }

  static int _computeLongestActiveStreak(Map<DateTime, int> dailyCounts) {
    if (dailyCounts.isEmpty) return 0;
    final days = dailyCounts.keys.toList()..sort();
    var best = 1;
    var current = 1;
    for (var i = 1; i < days.length; i++) {
      final diff = days[i].difference(days[i - 1]).inDays;
      if (diff == 1) {
        current++;
        best = math.max(best, current);
      } else if (diff > 1) {
        current = 1;
      }
    }
    return best;
  }

  static int _computeBestWinStreak(List<ChessGame> games) {
    final sorted = List<ChessGame>.of(games)
      ..sort((a, b) => a.playedAtUtc!.compareTo(b.playedAtUtc!));
    var best = 0;
    var current = 0;
    for (final g in sorted) {
      if (g.playerColor == null || g.result == GameResult.unknown) {
        current = 0;
        continue;
      }
      final won =
          (g.playerColor == PlayerColor.white &&
              g.result == GameResult.whiteWin) ||
          (g.playerColor == PlayerColor.black &&
              g.result == GameResult.blackWin);
      if (won) {
        current++;
        best = math.max(best, current);
      } else {
        current = 0;
      }
    }
    return best;
  }

  static ({
    int analyzedCount,
    int bestMoves,
    int mistakes,
    int blunders,
    int missedWins,
    double? avgAccuracy,
  })
  _computeAnalysisSummary(
    List<ChessGame> games,
    GameAnalysis? Function(String gameId) analysisLookup,
  ) {
    var analyzed = 0;
    var best = 0;
    var mistakes = 0;
    var blunders = 0;
    var missedWins = 0;
    var accSum = 0.0;
    var accCount = 0;

    for (final g in games) {
      final a = analysisLookup(g.id);
      if (a == null || a.moves.isEmpty) continue;
      analyzed++;
      final acc = g.playerColor == PlayerColor.black
          ? a.blackAccuracy
          : a.whiteAccuracy;
      if (acc != null) {
        accSum += acc;
        accCount++;
      }
      for (final m in a.moves) {
        if (g.playerColor != null && m.side != g.playerColor) continue;
        switch (m.classification) {
          case MoveClassification.best:
            best++;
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

    return (
      analyzedCount: analyzed,
      bestMoves: best,
      mistakes: mistakes,
      blunders: blunders,
      missedWins: missedWins,
      avgAccuracy: accCount == 0 ? null : accSum / accCount,
    );
  }

  static String _buildHeadline({
    required int year,
    required int totalGames,
    required int? mostActiveMonth,
    required TimeControlCategory? mostPlayedTc,
    required int longestStreak,
  }) {
    if (totalGames == 0) return 'No games recorded for $year yet.';
    if (mostActiveMonth != null && totalGames >= 10) {
      return 'You played more games in ${monthNames[mostActiveMonth - 1]} than any other month.';
    }
    if (longestStreak >= 5) {
      return 'A $longestStreak-day chess streak highlighted your $year.';
    }
    if (mostPlayedTc != null && mostPlayedTc != TimeControlCategory.unknown) {
      return 'A year of ${mostPlayedTc.displayName.toLowerCase()} battles.';
    }
    return '$totalGames games recorded in $year.';
  }

  static List<RecapHighlight> _buildHighlights({
    required List<ChessGame> yearGames,
    required GameAnalysis? Function(String gameId) analysisLookup,
    required ContributionSummary contrib,
    required List<MonthlyActivityPoint> monthly,
    required int bestWinStreak,
    required OpeningStats? mostPlayedOpening,
    required TimeControlCategory? mostPlayedTc,
    required PlatformRatingIntelligence chessComRating,
    required PlatformRatingIntelligence lichessRating,
    required int whiteCount,
    required int blackCount,
  }) {
    if (yearGames.isEmpty) return const [];
    final list = <RecapHighlight>[];

    // Longest analyzed game
    ChessGame? longestGame;
    var longestMoves = 0;
    for (final g in yearGames) {
      final a = analysisLookup(g.id);
      if (a != null && a.moves.length > longestMoves) {
        longestMoves = a.moves.length;
        longestGame = g;
      }
    }
    if (longestGame != null && longestMoves >= 20) {
      list.add(
        RecapHighlight(
          id: 'hl_longest_game',
          title: 'Longest Analyzed Game',
          value: '${(longestMoves / 2).ceil()} moves',
          subtitle:
              '${longestGame.white.username} vs ${longestGame.black.username}',
          supportingGameId: longestGame.id,
        ),
      );
    }

    if (bestWinStreak >= 2) {
      list.add(
        RecapHighlight(
          id: 'hl_win_streak',
          title: 'Best Winning Streak',
          value: '$bestWinStreak wins',
          subtitle: 'Consecutive victories in this calendar year',
        ),
      );
    }

    if (contrib.mostActiveDay != null && contrib.mostActiveDayCount >= 2) {
      final d = contrib.mostActiveDay!;
      list.add(
        RecapHighlight(
          id: 'hl_active_day',
          title: 'Most Active Day',
          value: '${contrib.mostActiveDayCount} games',
          subtitle:
              '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
        ),
      );
    }

    if (mostPlayedOpening != null) {
      list.add(
        RecapHighlight(
          id: 'hl_opening',
          title: 'Most Played Opening',
          value: mostPlayedOpening.normalizedName,
          subtitle: '${mostPlayedOpening.gamesCount} games',
        ),
      );
    }

    if (mostPlayedTc != null && mostPlayedTc != TimeControlCategory.unknown) {
      list.add(
        RecapHighlight(
          id: 'hl_tc',
          title: 'Favorite Time Control',
          value: mostPlayedTc.displayName,
          subtitle: 'Most frequently played format',
        ),
      );
    }

    if (whiteCount != blackCount && (whiteCount + blackCount) >= 3) {
      final fav = whiteCount > blackCount ? 'White' : 'Black';
      final count = math.max(whiteCount, blackCount);
      list.add(
        RecapHighlight(
          id: 'hl_color',
          title: 'Most Played Color',
          value: fav,
          subtitle: '$count games',
        ),
      );
    }

    final ccDelta = chessComRating.periodDelta;
    final liDelta = lichessRating.periodDelta;
    if (ccDelta != null && ccDelta > 0) {
      list.add(
        RecapHighlight(
          id: 'hl_cc_rating',
          title: 'Chess.com Rating Gain',
          value: '+$ccDelta',
          subtitle:
              '${chessComRating.lowestRating} -> ${chessComRating.highestRating} peak',
        ),
      );
    }
    if (liDelta != null && liDelta > 0) {
      list.add(
        RecapHighlight(
          id: 'hl_li_rating',
          title: 'Lichess Rating Gain',
          value: '+$liDelta',
          subtitle:
              '${lichessRating.lowestRating} -> ${lichessRating.highestRating} peak',
        ),
      );
    }

    return list;
  }
}
