import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/chess_game.dart';
import '../../../data/models/linked_account.dart';
import '../../accounts/account_controller.dart';
import '../../analysis/controllers/analysis_controller.dart';
import '../../analysis/models/game_analysis.dart';
import '../../imports/import_controller.dart';
import '../../training/controllers/training_controllers.dart';
import '../../training/models/training_records.dart';
import '../models/yearly_recap.dart';
import '../services/yearly_recap_service.dart';

final yearlyRecapServiceProvider = Provider<YearlyRecapService>(
  (ref) => const YearlyRecapService(),
);

final selectedRecapYearProvider = StateProvider<int>(
  (ref) => DateTime.now().year,
);

final recapComparisonYearProvider = StateProvider<int?>((ref) => null);

class YearlyRecapCache {
  final Map<String, YearlyRecapReport> _reports = {};
  int computeCount = 0;

  YearlyRecapReport getOrCompute({
    required int year,
    required List<ChessGame> allGames,
    required GameAnalysis? Function(String gameId) analysisLookup,
    required LinkedAccount? chessComAccount,
    required LinkedAccount? lichessAccount,
    required List<TrainingSessionRecord> trainingSessions,
    required List<TrainingAttempt> trainingAttempts,
    required String analysisSignature,
    required YearlyRecapService service,
  }) {
    final latestGameMs = allGames.isEmpty
        ? 0
        : (allGames.first.playedAtUtc ?? allGames.first.importedAtUtc)
              .millisecondsSinceEpoch;
    final key =
        'y:$year|g:${allGames.length}:$latestGameMs|$analysisSignature|'
        'cc:${chessComAccount?.username ?? ''}|li:${lichessAccount?.username ?? ''}|'
        'tr:${trainingSessions.length}:${trainingAttempts.length}';

    final cached = _reports[key];
    if (cached != null) return cached;

    computeCount++;
    final report = service.buildRecap(
      year: year,
      allGames: allGames,
      analysisLookup: analysisLookup,
      chessComAccount: chessComAccount,
      lichessAccount: lichessAccount,
      trainingSessions: trainingSessions,
      trainingAttempts: trainingAttempts,
    );
    _reports[key] = report;
    return report;
  }

  void invalidate() => _reports.clear();
}

final yearlyRecapCacheProvider = Provider<YearlyRecapCache>((ref) {
  ref.watch(localDataRevisionProvider);
  return YearlyRecapCache();
});

final yearlyRecapReportProvider = Provider.family<YearlyRecapReport, int>((
  ref,
  year,
) {
  final games = ref.watch(gamesListProvider);
  final accounts = ref.watch(accountsControllerProvider);
  final sessions = ref.watch(trainingSessionsProvider);
  final attempts = ref.watch(trainingAttemptsProvider);
  final analysisState = ref.watch(
    analysisControllerProvider.select(
      (s) => (s.status, s.analysis?.analysisId),
    ),
  );
  final analysisRepo = ref.watch(analysisRepositoryProvider);
  final service = ref.watch(yearlyRecapServiceProvider);
  final cache = ref.watch(yearlyRecapCacheProvider);

  return cache.getOrCompute(
    year: year,
    allGames: games,
    analysisLookup: analysisRepo.getAnalysis,
    chessComAccount: accounts.chessCom,
    lichessAccount: accounts.lichess,
    trainingSessions: sessions,
    trainingAttempts: attempts,
    analysisSignature: '${analysisState.$1.name}:${analysisState.$2 ?? ''}',
    service: service,
  );
});

final yearComparisonProvider = Provider<YearComparisonReport?>((ref) {
  final yearA = ref.watch(selectedRecapYearProvider);
  final yearB = ref.watch(recapComparisonYearProvider);
  if (yearB == null || yearB == yearA) return null;

  final reportA = ref.watch(yearlyRecapReportProvider(yearA));
  final reportB = ref.watch(yearlyRecapReportProvider(yearB));
  return ref.watch(yearlyRecapServiceProvider).compareYears(reportA, reportB);
});
