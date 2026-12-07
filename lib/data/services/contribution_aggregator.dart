import '../models/chess_game.dart';
import '../models/game_result.dart';
import '../models/linked_account.dart';

class ContributionSummary {
  const ContributionSummary({
    required this.year,
    required this.dailyCounts,
    required this.totalGames,
    required this.activeDays,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.chessComGames,
    required this.lichessGames,
    this.mostActiveDay,
    this.mostActiveDayCount = 0,
  });

  final int year;
  final Map<DateTime, int> dailyCounts;
  final int totalGames;
  final int activeDays;
  final int wins;
  final int losses;
  final int draws;
  final int chessComGames;
  final int lichessGames;
  final DateTime? mostActiveDay;
  final int mostActiveDayCount;
}

class ContributionAggregator {
  const ContributionAggregator();

  /// Aggregates [games] for [year] using local calendar dates.
  /// Games with missing timestamps are excluded; duplicate IDs are ignored.
  ContributionSummary aggregate(
    List<ChessGame> games, {
    required int year,
    Duration? timezoneOffset,
  }) {
    final seenIds = <String>{};
    final dailyCounts = <DateTime, int>{};
    var total = 0;
    var wins = 0;
    var losses = 0;
    var draws = 0;
    var chessCom = 0;
    var lichess = 0;

    for (final game in games) {
      if (!seenIds.add(game.id)) continue;
      final utc = game.playedAtUtc;
      if (utc == null) continue;

      final local = timezoneOffset != null
          ? utc.add(timezoneOffset)
          : utc.toLocal();
      if (local.year != year) continue;

      final dayKey = DateTime(local.year, local.month, local.day);
      dailyCounts[dayKey] = (dailyCounts[dayKey] ?? 0) + 1;
      total++;

      if (game.platform == ChessPlatform.chessCom) {
        chessCom++;
      } else {
        lichess++;
      }

      if (game.playerColor != null) {
        if (game.result == GameResult.draw) {
          draws++;
        } else if ((game.playerColor == PlayerColor.white &&
                game.result == GameResult.whiteWin) ||
            (game.playerColor == PlayerColor.black &&
                game.result == GameResult.blackWin)) {
          wins++;
        } else if (game.result != GameResult.unknown) {
          losses++;
        }
      }
    }

    DateTime? mostActiveDay;
    var maxCount = 0;
    for (final entry in dailyCounts.entries) {
      if (entry.value > maxCount) {
        maxCount = entry.value;
        mostActiveDay = entry.key;
      }
    }

    return ContributionSummary(
      year: year,
      dailyCounts: dailyCounts,
      totalGames: total,
      activeDays: dailyCounts.length,
      wins: wins,
      losses: losses,
      draws: draws,
      chessComGames: chessCom,
      lichessGames: lichess,
      mostActiveDay: mostActiveDay,
      mostActiveDayCount: maxCount,
    );
  }
}
