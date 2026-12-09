import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/chess_game.dart';
import '../../../data/models/linked_account.dart';
import '../../accounts/account_controller.dart';
import '../../analysis/controllers/analysis_controller.dart';
import '../../analysis/models/game_analysis.dart';
import '../../imports/import_controller.dart';
import '../models/analytics_filter.dart';
import '../models/analytics_report.dart';
import '../services/player_analytics_service.dart';

final playerAnalyticsServiceProvider = Provider<PlayerAnalyticsService>(
  (ref) => const PlayerAnalyticsService(),
);

final analyticsFilterProvider = StateProvider<AnalyticsFilter>(
  (ref) => const AnalyticsFilter(),
);

/// Memoized cache for [PlayerAnalyticsReport] keyed by filter and data signatures
/// so widget rebuilds avoid recomputing aggregations unnecessarily.
class PlayerAnalyticsCache {
  String? _lastSignature;
  PlayerAnalyticsReport? _lastReport;

  int computeCount = 0;

  PlayerAnalyticsReport getOrCompute({
    required List<ChessGame> allGames,
    required GameAnalysis? Function(String gameId) analysisLookup,
    required LinkedAccount? chessComAccount,
    required LinkedAccount? lichessAccount,
    required AnalyticsFilter filter,
    required String analysisSignature,
    required PlayerAnalyticsService service,
  }) {
    final latestGameMs = allGames.isEmpty
        ? 0
        : (allGames.first.playedAtUtc ?? allGames.first.importedAtUtc)
              .millisecondsSinceEpoch;
    final signature =
        '${filter.hashCode}|g:${allGames.length}:$latestGameMs|$analysisSignature|'
        'cc:${chessComAccount?.username ?? ''}|li:${lichessAccount?.username ?? ''}';

    if (_lastSignature == signature && _lastReport != null) {
      return _lastReport!;
    }

    computeCount++;
    final report = service.buildReport(
      allGames: allGames,
      analysisLookup: analysisLookup,
      chessComAccount: chessComAccount,
      lichessAccount: lichessAccount,
      filter: filter,
    );
    _lastSignature = signature;
    _lastReport = report;
    return report;
  }

  void invalidate() {
    _lastSignature = null;
    _lastReport = null;
  }
}

final playerAnalyticsCacheProvider = Provider<PlayerAnalyticsCache>((ref) {
  ref.watch(localDataRevisionProvider);
  return PlayerAnalyticsCache();
});

final playerAnalyticsReportProvider = Provider<PlayerAnalyticsReport>((ref) {
  final games = ref.watch(gamesListProvider);
  final accounts = ref.watch(accountsControllerProvider);
  final filter = ref.watch(analyticsFilterProvider);
  final analysisState = ref.watch(
    analysisControllerProvider.select(
      (s) => (s.status, s.analysis?.analysisId),
    ),
  );

  final analysisRepo = ref.watch(analysisRepositoryProvider);
  final service = ref.watch(playerAnalyticsServiceProvider);
  final cache = ref.watch(playerAnalyticsCacheProvider);

  return cache.getOrCompute(
    allGames: games,
    analysisLookup: analysisRepo.getAnalysis,
    chessComAccount: accounts.chessCom,
    lichessAccount: accounts.lichess,
    filter: filter,
    analysisSignature: '${analysisState.$1.name}:${analysisState.$2 ?? ''}',
    service: service,
  );
});
