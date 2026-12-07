import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/data/models/chess_game.dart';
import 'package:trace64/data/models/game_player.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/data/services/contribution_aggregator.dart';

void main() {
  const aggregator = ContributionAggregator();

  ChessGame makeGame(String id, DateTime? utc) => ChessGame(
    id: id,
    platform: ChessPlatform.lichess,
    white: const GamePlayer(username: 'me'),
    black: const GamePlayer(username: 'opp'),
    result: GameResult.whiteWin,
    playerColor: PlayerColor.white,
    playedAtUtc: utc,
    pgn: '1. e4 e5 1-0',
    importedAtUtc: DateTime.utc(2026, 1, 1),
  );

  test('handles UTC to local year-boundary conversion and leap day', () {
    final games = [
      // 2025-12-31 22:00 UTC -> 2026-01-01 03:00 in UTC+5
      makeGame('g1', DateTime.utc(2025, 12, 31, 22, 0)),
      // Leap day 2024-02-29
      makeGame('g2', DateTime.utc(2024, 2, 29, 12, 0)),
      // Duplicate ID should not double-count
      makeGame('g1', DateTime.utc(2025, 12, 31, 22, 0)),
      // Missing timestamp should be ignored
      makeGame('g3', null),
    ];

    final summary2026 = aggregator.aggregate(
      games,
      year: 2026,
      timezoneOffset: const Duration(hours: 5),
    );
    expect(summary2026.totalGames, 1);
    expect(summary2026.activeDays, 1);
    expect(summary2026.wins, 1);

    final summary2024 = aggregator.aggregate(
      games,
      year: 2024,
      timezoneOffset: Duration.zero,
    );
    expect(summary2024.totalGames, 1);
    expect(summary2024.dailyCounts[DateTime(2024, 2, 29)], 1);
  });
}
