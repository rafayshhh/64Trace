import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/data/models/chess_game.dart';
import 'package:trace64/data/models/game_player.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/features/analysis/models/engine_configuration.dart';
import 'package:trace64/features/analysis/models/game_analysis.dart';
import 'package:trace64/features/analysis/models/move_analysis.dart';
import 'package:trace64/features/analysis/models/move_classification.dart';
import 'package:trace64/features/analysis/models/position_evaluation.dart';
import 'package:trace64/features/analytics/controllers/player_analytics_controller.dart';
import 'package:trace64/features/analytics/models/analytics_filter.dart';
import 'package:trace64/features/analytics/models/analytics_report.dart';
import 'package:trace64/features/analytics/services/opening_normalizer.dart';
import 'package:trace64/features/analytics/services/player_analytics_service.dart';

const _endgameFen = 'k7/8/8/8/8/8/4P3/4K3 w - - 0 40';

ChessGame _game({
  required String id,
  ChessPlatform platform = ChessPlatform.lichess,
  PlayerColor playerColor = PlayerColor.white,
  GameResult result = GameResult.whiteWin,
  TimeControlCategory tc = TimeControlCategory.blitz,
  String? opening = 'Sicilian Defense',
  String? eco = 'B20',
  int? whiteRating = 1500,
  int? blackRating = 1490,
  bool? rated = true,
  DateTime? playedAtUtc,
}) {
  return ChessGame(
    id: id,
    platform: platform,
    white: GamePlayer(username: 'Hero', rating: whiteRating),
    black: GamePlayer(username: 'Villain', rating: blackRating),
    result: result,
    playerColor: playerColor,
    timeControlCategory: tc,
    opening: opening,
    eco: eco,
    rated: rated,
    pgn: '1. e4 c5 1-0',
    playedAtUtc: playedAtUtc ?? DateTime.utc(2026, 12, 5, 14),
    importedAtUtc: DateTime.utc(2026, 12, 6),
  );
}

GameAnalysis _analysis(
  String gameId, {
  double whiteAcc = 85.0,
  double blackAcc = 78.0,
  int blunders = 0,
  int missedWins = 0,
  bool endgameBlunder = false,
}) {
  final moves = <MoveAnalysis>[];
  for (var i = 0; i < blunders; i++) {
    moves.add(
      MoveAnalysis(
        gameId: gameId,
        positionIndex: i + 1,
        ply: i + 1,
        moveNumber: i + 1,
        side: PlayerColor.white,
        fenBefore: endgameBlunder
            ? _endgameFen
            : 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
        fenAfter: _endgameFen,
        playedMoveSan: 'Ke2',
        playedMoveUci: 'e1e2',
        evalBefore: const PositionEvaluation(whiteCp: 100),
        evalAfter: const PositionEvaluation(whiteCp: -300),
        centipawnLoss: 400,
        classification: MoveClassification.blunder,
      ),
    );
  }
  for (var i = 0; i < missedWins; i++) {
    moves.add(
      MoveAnalysis(
        gameId: gameId,
        positionIndex: blunders + i + 1,
        ply: blunders + i + 1,
        moveNumber: blunders + i + 1,
        side: PlayerColor.white,
        fenBefore: _endgameFen,
        fenAfter: _endgameFen,
        playedMoveSan: 'Kf1',
        playedMoveUci: 'e1f1',
        evalBefore: const PositionEvaluation(whiteMateIn: 2),
        evalAfter: const PositionEvaluation(whiteCp: 50),
        centipawnLoss: 900,
        classification: MoveClassification.missedWin,
        forcedMateAvailable: true,
        forcedMateMissed: true,
      ),
    );
  }
  if (moves.isEmpty) {
    moves.add(
      const MoveAnalysis(
        positionIndex: 1,
        ply: 1,
        moveNumber: 1,
        side: PlayerColor.white,
        fenBefore: 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
        fenAfter: 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
        playedMoveSan: 'e4',
        playedMoveUci: 'e2e4',
        evalBefore: PositionEvaluation(whiteCp: 20),
        evalAfter: PositionEvaluation(whiteCp: 20),
        centipawnLoss: 0,
        classification: MoveClassification.best,
      ),
    );
  }

  return GameAnalysis(
    gameId: gameId,
    platform: ChessPlatform.lichess,
    analyzedAtUtc: DateTime.utc(2026, 12, 7),
    engineName: 'Stockfish 19',
    engineVersion: '19',
    configuration: const EngineConfiguration(depth: 12),
    moves: moves,
    whiteAccuracy: whiteAcc,
    blackAccuracy: blackAcc,
    whiteAvgCpLoss: 24.0,
    blackAvgCpLoss: 42.0,
  );
}

void main() {
  const service = PlayerAnalyticsService();

  test(
    'OpeningNormalizer preserves distinct variations while cleaning noise',
    () {
      expect(
        OpeningNormalizer.normalize('  Sicilian   Defense: Najdorf  1. e4 c5 '),
        'Sicilian Defense: Najdorf',
      );
      expect(
        OpeningNormalizer.normalize('Sicilian Defense: Dragon'),
        'Sicilian Defense: Dragon',
      );
      expect(OpeningNormalizer.normalize(null, eco: 'c50'), 'ECO C50');
      expect(OpeningNormalizer.normalize(null), 'Unknown Opening');
    },
  );

  test('handles empty datasets cleanly without fabricated metrics', () {
    final report = service.buildReport(
      allGames: const [],
      analysisLookup: (_) => null,
      chessComAccount: null,
      lichessAccount: null,
      filter: const AnalyticsFilter(),
    );

    expect(report.isEmpty, isTrue);
    expect(report.overall.totalGames, 0);
    expect(report.overall.winRate, 0.0);
    expect(report.openings, isEmpty);
    expect(report.weaknesses, isEmpty);
    expect(report.gameQuality.analyzedGamesCount, 0);
  });

  test('computes W/L/D, platform separation, color, time-control, ratings, and weakness detection', () {
    final now = DateTime.utc(2026, 12, 8);
    final games = [
      // 3 Lichess blitz wins as White
      _game(
        id: 'l1',
        platform: ChessPlatform.lichess,
        whiteRating: 1500,
        playedAtUtc: DateTime.utc(2026, 12, 1),
      ),
      _game(
        id: 'l2',
        platform: ChessPlatform.lichess,
        whiteRating: 1520,
        playedAtUtc: DateTime.utc(2026, 12, 3),
      ),
      _game(
        id: 'l3',
        platform: ChessPlatform.lichess,
        whiteRating: 1550,
        playedAtUtc: DateTime.utc(2026, 12, 5),
      ),
      // 2 Chess.com rapid losses as Black (different platform & color!)
      _game(
        id: 'c1',
        platform: ChessPlatform.chessCom,
        playerColor: PlayerColor.black,
        result: GameResult.whiteWin,
        tc: TimeControlCategory.rapid,
        opening: 'French Defense',
        eco: 'C00',
        blackRating: 1200,
        playedAtUtc: DateTime.utc(2026, 12, 4),
      ),
      _game(
        id: 'c2',
        platform: ChessPlatform.chessCom,
        playerColor: PlayerColor.black,
        result: GameResult.whiteWin,
        tc: TimeControlCategory.rapid,
        opening: 'French Defense',
        eco: 'C00',
        blackRating: 1185,
        playedAtUtc: DateTime.utc(2026, 10, 1),
      ),
    ];

    final analyses = {
      'l1': _analysis('l1', blunders: 2, missedWins: 2, endgameBlunder: true),
      'l2': _analysis('l2', blunders: 2, missedWins: 1, endgameBlunder: true),
    };

    final report = service.buildReport(
      allGames: games,
      analysisLookup: (id) => analyses[id],
      chessComAccount: LinkedAccount(
        platform: ChessPlatform.chessCom,
        username: 'cc_hero',
        connectedAt: now,
        ratings: const PlatformRatings(rapid: 1185),
      ),
      lichessAccount: LinkedAccount(
        platform: ChessPlatform.lichess,
        username: 'li_hero',
        connectedAt: now,
        ratings: const PlatformRatings(blitz: 1550),
      ),
      filter: const AnalyticsFilter(),
      nowUtc: now,
    );

    expect(report.overall.totalGames, 5);
    expect(report.overall.wins, 3);
    expect(report.overall.losses, 2);
    expect(report.overall.winRate, closeTo(0.6, 0.001));

    // Strict rating separation
    expect(report.lichessRating.highestRating, 1550);
    expect(report.lichessRating.lowestRating, 1500);
    expect(report.lichessRating.periodDelta, 50);
    expect(report.lichessRating.trendDirection, RatingTrendDirection.up);
    expect(report.chessComRating.highestRating, 1200);
    expect(report.chessComRating.lowestRating, 1185);

    // Color stats
    expect(report.whiteStats.totalGames, 3);
    expect(report.whiteStats.winRate, 1.0);
    expect(report.blackStats.totalGames, 2);
    expect(report.blackStats.winRate, 0.0);

    // Time control sample flags (< 5 games -> isLowSample)
    expect(report.timeControlStats.every((t) => t.isLowSample), isTrue);

    // Game quality & weaknesses
    expect(report.gameQuality.analyzedGamesCount, 2);
    expect(report.weaknesses.any((w) => w.id == 'weak_blunders'), isTrue);
    expect(report.weaknesses.any((w) => w.id == 'weak_missed_wins'), isTrue);
    expect(report.weaknesses.any((w) => w.id == 'weak_endgame'), isTrue);

    // Platform + Date filtering
    final ccLastMonth = service.buildReport(
      allGames: games,
      analysisLookup: (id) => analyses[id],
      chessComAccount: null,
      lichessAccount: null,
      filter: const AnalyticsFilter(
        platformScope: AnalyticsPlatformScope.chessCom,
        dateRange: AnalyticsDateRange.lastMonth,
      ),
      nowUtc: now,
    );
    expect(ccLastMonth.overall.totalGames, 1);
    expect(ccLastMonth.sourceLabel, 'Chess.com Only');
  });

  test(
    'PlayerAnalyticsCache reuses cached report and invalidates on change',
    () {
      final cache = PlayerAnalyticsCache();
      final games = [_game(id: 'g1')];

      final r1 = cache.getOrCompute(
        allGames: games,
        analysisLookup: (_) => null,
        chessComAccount: null,
        lichessAccount: null,
        filter: const AnalyticsFilter(),
        analysisSignature: 'idle:',
        service: service,
      );
      final r2 = cache.getOrCompute(
        allGames: games,
        analysisLookup: (_) => null,
        chessComAccount: null,
        lichessAccount: null,
        filter: const AnalyticsFilter(),
        analysisSignature: 'idle:',
        service: service,
      );
      expect(identical(r1, r2), isTrue);
      expect(cache.computeCount, 1);

      // Filter change invalidates cache
      cache.getOrCompute(
        allGames: games,
        analysisLookup: (_) => null,
        chessComAccount: null,
        lichessAccount: null,
        filter: const AnalyticsFilter(dateRange: AnalyticsDateRange.lastMonth),
        analysisSignature: 'idle:',
        service: service,
      );
      expect(cache.computeCount, 2);
    },
  );
}
