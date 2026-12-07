import 'package:dartchess_webok/dartchess_webok.dart';

import '../../../data/models/chess_game.dart';
import '../../analysis/models/game_analysis.dart';
import '../../analysis/models/move_classification.dart';
import '../models/analytics_report.dart';

/// Rule-based weakness detector grounded strictly in stored games and [GameAnalysis] records.
class WeaknessDetectionService {
  const WeaknessDetectionService();

  static String _confidenceFor(int sampleCount) {
    if (sampleCount >= 12) return 'Strong';
    if (sampleCount >= 5) return 'Moderate';
    return 'Low';
  }

  List<WeaknessInsight> detect({
    required List<ChessGame> games,
    required GameAnalysis? Function(String gameId) analysisLookup,
    required List<OpeningStats> openings,
    required List<TimeControlStats> timeControls,
  }) {
    final insights = <WeaknessInsight>[];

    final blunderGames = <String>{};
    var blunderCount = 0;
    final missedWinGames = <String>{};
    var missedWinCount = 0;
    final endgameErrorGames = <String>{};
    var endgameErrorCount = 0;
    var analyzedGamesCount = 0;

    for (final game in games) {
      final analysis = analysisLookup(game.id);
      if (analysis == null || analysis.moves.isEmpty) continue;
      analyzedGamesCount++;

      for (final move in analysis.moves) {
        if (game.playerColor != null && move.side != game.playerColor) continue;

        if (move.classification == MoveClassification.blunder) {
          blunderCount++;
          blunderGames.add(game.id);
        }
        if (move.classification == MoveClassification.missedWin ||
            move.forcedMateMissed) {
          missedWinCount++;
          missedWinGames.add(game.id);
        }

        if ((move.classification == MoveClassification.mistake ||
                move.classification == MoveClassification.blunder) &&
            _isEndgameFen(move.fenBefore)) {
          endgameErrorCount++;
          endgameErrorGames.add(game.id);
        }
      }
    }

    if (blunderCount >= 3 && analyzedGamesCount >= 2) {
      insights.add(
        WeaknessInsight(
          id: 'weak_blunders',
          title: 'Frequent Major Blunders',
          summary:
              '$blunderCount blunders recorded across ${blunderGames.length} analyzed game(s).',
          supportingStats:
              '${(blunderCount / analyzedGamesCount).toStringAsFixed(2)} blunders/analyzed game',
          analyzedGamesCount: analyzedGamesCount,
          confidenceLabel: _confidenceFor(analyzedGamesCount),
          supportingGameIds: blunderGames.toList(),
          suggestedPracticeArea: 'Mistake Review in Training Center',
        ),
      );
    }

    if (missedWinCount >= 3 && analyzedGamesCount >= 2) {
      insights.add(
        WeaknessInsight(
          id: 'weak_missed_wins',
          title: 'Missed Tactical & Winning Chances',
          summary:
              '$missedWinCount winning continuations or forced mates missed across ${missedWinGames.length} game(s).',
          supportingStats: '$missedWinCount missed win(s)',
          analyzedGamesCount: analyzedGamesCount,
          confidenceLabel: _confidenceFor(missedWinGames.length),
          supportingGameIds: missedWinGames.toList(),
          suggestedPracticeArea: 'Missed Opportunities Training Mode',
        ),
      );
    }

    if (endgameErrorCount >= 3) {
      insights.add(
        WeaknessInsight(
          id: 'weak_endgame',
          title: 'Endgame Precision Drops',
          summary:
              '$endgameErrorCount mistakes or blunders occurred in simplified endgame positions.',
          supportingStats:
              '$endgameErrorCount endgame error(s) in ${endgameErrorGames.length} game(s)',
          analyzedGamesCount: analyzedGamesCount,
          confidenceLabel: _confidenceFor(endgameErrorGames.length),
          supportingGameIds: endgameErrorGames.toList(),
          suggestedPracticeArea: 'Endgame & Mistake Review',
        ),
      );
    }

    final weakOpenings = openings
        .where((o) => !o.isLowSample && o.winRate < 0.40)
        .toList();
    if (weakOpenings.isNotEmpty) {
      final worst = weakOpenings.first;
      insights.add(
        WeaknessInsight(
          id: 'weak_opening_${_fnv1a64Hex(worst.normalizedName)}',
          title: 'Low Win Rate in ${worst.normalizedName}',
          summary:
              '${(worst.winRate * 100).round()}% win rate across ${worst.gamesCount} games.',
          supportingStats:
              '${worst.wins}W / ${worst.losses}L / ${worst.draws}D',
          analyzedGamesCount: worst.gamesCount,
          confidenceLabel: _confidenceFor(worst.gamesCount),
          supportingGameIds: worst.gameIds,
          suggestedPracticeArea: 'Opening Review (${worst.normalizedName})',
        ),
      );
    }

    final validTcs = timeControls.where((t) => !t.isLowSample).toList();
    if (validTcs.length >= 2) {
      validTcs.sort((a, b) => a.winRate.compareTo(b.winRate));
      final lowest = validTcs.first;
      final highest = validTcs.last;
      if (highest.winRate - lowest.winRate >= 0.15) {
        insights.add(
          WeaknessInsight(
            id: 'weak_tc_${lowest.category.name}',
            title:
                'Lower Win Rate in ${lowest.category.displayName} vs ${highest.category.displayName}',
            summary:
                '${(lowest.winRate * 100).round()}% win rate in ${lowest.category.displayName} (${lowest.gamesCount} games) compared to ${(highest.winRate * 100).round()}% in ${highest.category.displayName}.',
            supportingStats:
                'Gap: ${((highest.winRate - lowest.winRate) * 100).round()} percentage points',
            analyzedGamesCount: lowest.gamesCount,
            confidenceLabel: _confidenceFor(lowest.gamesCount),
            supportingGameIds: const [],
            suggestedPracticeArea:
                '${lowest.category.displayName} Mistake Review',
          ),
        );
      }
    }

    return insights;
  }

  static bool _isEndgameFen(String fen) {
    try {
      final board = Board.parseFen(fen.trim().split(' ').first);
      var pieces = 0;
      var nonKingPawnCp = 0;
      for (var sq = 0; sq < 64; sq++) {
        final p = board.pieceAt(sq);
        if (p == null) continue;
        pieces++;
        nonKingPawnCp += switch (p.role) {
          Role.knight => 320,
          Role.bishop => 330,
          Role.rook => 500,
          Role.queen => 900,
          _ => 0,
        };
      }
      return pieces <= 6 || nonKingPawnCp <= 1200;
    } catch (_) {
      return false;
    }
  }

  static String _fnv1a64Hex(String input) {
    var hash = BigInt.parse('cbf29ce484222325', radix: 16);
    final prime = BigInt.parse('100000001b3', radix: 16);
    final mask = BigInt.parse('ffffffffffffffff', radix: 16);
    for (final unit in input.codeUnits) {
      hash = (hash ^ BigInt.from(unit)) & mask;
      hash = (hash * prime) & mask;
    }
    return hash.toRadixString(16).padLeft(16, '0');
  }
}
