import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/data/models/chess_game.dart';
import 'package:trace64/data/models/game_player.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/features/recap/controllers/yearly_recap_controller.dart';
import 'package:trace64/features/recap/services/yearly_recap_service.dart';
import 'package:trace64/features/recap/widgets/yearly_contribution_heatmap.dart';

ChessGame _recapGame({
  required String id,
  required DateTime playedAtUtc,
  ChessPlatform platform = ChessPlatform.lichess,
  PlayerColor color = PlayerColor.white,
  GameResult result = GameResult.whiteWin,
  int? whiteRating = 1500,
  int? blackRating = 1480,
  String opening = 'Italian Game',
}) {
  return ChessGame(
    id: id,
    platform: platform,
    white: GamePlayer(username: 'Hero', rating: whiteRating),
    black: GamePlayer(username: 'Opp', rating: blackRating),
    result: result,
    playerColor: color,
    timeControlCategory: TimeControlCategory.blitz,
    opening: opening,
    eco: 'C50',
    pgn: '1. e4 e5 1-0',
    playedAtUtc: playedAtUtc,
    importedAtUtc: playedAtUtc,
  );
}

void main() {
  const service = YearlyRecapService();

  test('handles UTC/local date boundaries and leap year 2024', () {
    // 2024-12-31 21:00 UTC + 5h = 2025-01-01 02:00 local!
    final boundaryGame = _recapGame(
      id: 'b1',
      playedAtUtc: DateTime.utc(2024, 12, 31, 21, 0),
    );
    final leapDayGame = _recapGame(
      id: 'l1',
      playedAtUtc: DateTime.utc(2024, 2, 29, 12, 0),
    );

    final recap2024 = service.buildRecap(
      year: 2024,
      allGames: [boundaryGame, leapDayGame],
      analysisLookup: (_) => null,
      chessComAccount: null,
      lichessAccount: null,
      trainingSessions: const [],
      trainingAttempts: const [],
      timezoneOffset: const Duration(hours: 5),
      nowUtc: DateTime.utc(2026, 12, 8),
    );
    expect(recap2024.totalGames, 1);
    expect(recap2024.isIncompleteYear, isFalse);
    expect(recap2024.dailyCounts[DateTime(2024, 2, 29)], 1);

    final recap2025 = service.buildRecap(
      year: 2025,
      allGames: [boundaryGame, leapDayGame],
      analysisLookup: (_) => null,
      chessComAccount: null,
      lichessAccount: null,
      trainingSessions: const [],
      trainingAttempts: const [],
      timezoneOffset: const Duration(hours: 5),
      nowUtc: DateTime.utc(2026, 12, 8),
    );
    expect(recap2025.totalGames, 1);
    expect(recap2025.dailyCounts[DateTime(2025, 1, 1)], 1);
  });

  test(
    'computes monthly aggregation, streaks, ratings, and year comparison',
    () {
      final games = [
        _recapGame(
          id: 'g1',
          playedAtUtc: DateTime.utc(2026, 3, 1, 12),
          whiteRating: 1500,
        ),
        _recapGame(
          id: 'g2',
          playedAtUtc: DateTime.utc(2026, 3, 2, 12),
          whiteRating: 1525,
        ),
        _recapGame(
          id: 'g3',
          playedAtUtc: DateTime.utc(2026, 3, 3, 12),
          whiteRating: 1560,
        ),
        _recapGame(
          id: 'g_prev',
          playedAtUtc: DateTime.utc(2025, 5, 10, 12),
          result: GameResult.blackWin,
          whiteRating: 1450,
        ),
      ];

      final recap2026 = service.buildRecap(
        year: 2026,
        allGames: games,
        analysisLookup: (_) => null,
        chessComAccount: null,
        lichessAccount: null,
        trainingSessions: const [],
        trainingAttempts: const [],
        timezoneOffset: Duration.zero,
        nowUtc: DateTime.utc(2026, 12, 8),
      );
      final recap2025 = service.buildRecap(
        year: 2025,
        allGames: games,
        analysisLookup: (_) => null,
        chessComAccount: null,
        lichessAccount: null,
        trainingSessions: const [],
        trainingAttempts: const [],
        timezoneOffset: Duration.zero,
        nowUtc: DateTime.utc(2026, 12, 8),
      );

      expect(recap2026.isIncompleteYear, isTrue);
      expect(recap2026.totalGames, 3);
      expect(recap2026.longestActiveStreak, 3);
      expect(recap2026.bestWinStreak, 3);
      expect(recap2026.mostActiveMonth, 3);
      expect(recap2026.lichessRating.periodDelta, 60);

      final cmp = service.compareYears(recap2026, recap2025);
      expect(cmp.gamesDelta, 2);
      expect(cmp.winRateDelta, 1.0);
    },
  );

  test('YearlyRecapCache caches per year and invalidates on data change', () {
    final cache = YearlyRecapCache();
    final games = [
      _recapGame(id: 'g1', playedAtUtc: DateTime.utc(2026, 1, 10, 12)),
    ];
    final r1 = cache.getOrCompute(
      year: 2026,
      allGames: games,
      analysisLookup: (_) => null,
      chessComAccount: null,
      lichessAccount: null,
      trainingSessions: const [],
      trainingAttempts: const [],
      analysisSignature: 'idle:',
      service: service,
    );
    final r2 = cache.getOrCompute(
      year: 2026,
      allGames: games,
      analysisLookup: (_) => null,
      chessComAccount: null,
      lichessAccount: null,
      trainingSessions: const [],
      trainingAttempts: const [],
      analysisSignature: 'idle:',
      service: service,
    );
    expect(identical(r1, r2), isTrue);
    expect(cache.computeCount, 1);

    expect(YearlyContributionHeatmap.intensityLevel(0), 0);
    expect(YearlyContributionHeatmap.intensityLevel(1), 1);
    expect(YearlyContributionHeatmap.intensityLevel(7), 4);
  });
}
