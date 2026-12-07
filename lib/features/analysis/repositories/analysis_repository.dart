import '../../../core/storage/local_storage_service.dart';
import '../models/engine_configuration.dart';
import '../models/game_analysis.dart';
import '../models/position_analysis_result.dart';

/// Local-first persistence for [GameAnalysis] records, configuration variants,
/// and pause/resume checkpoints inside `analysis_box`.
/// Completely isolated from platform rating stores (`accounts_box`) and imported PGNs (`games_box`).
class AnalysisRepository {
  AnalysisRepository({required this._storage});

  static const String _checkpointPrefix = 'checkpoint:';
  static const String _variantPrefix = 'variant:';

  final LocalStorageService _storage;

  GameAnalysis? getAnalysis(String gameId) {
    final raw = _storage.analysisBox.get(gameId);
    if (raw == null || raw.isEmpty) return null;
    try {
      return GameAnalysis.fromJsonString(raw);
    } catch (_) {
      // Safely skip corrupt or incompatible records rather than crashing.
      return null;
    }
  }

  bool hasAnalysis(String gameId) => getAnalysis(gameId) != null;

  /// Saves the latest analysis under [analysis.gameId] (preventing duplicates).
  ///
  /// When [keepVariants] is true, also stores a deterministic configuration +
  /// engine-version keyed record so previous runs with different settings remain
  /// identifiable and retrievable via [getAnalysisVariants].
  Future<void> saveAnalysis(
    GameAnalysis analysis, {
    bool keepVariants = false,
  }) async {
    final encoded = analysis.toJsonString();
    await _storage.analysisBox.put(analysis.gameId, encoded);
    if (keepVariants) {
      final variantKey = _variantKey(analysis.gameId, analysis.analysisId);
      await _storage.analysisBox.put(variantKey, encoded);
    }
  }

  /// Returns all saved configuration/engine-version analyses for [gameId], newest first.
  List<GameAnalysis> getAnalysisVariants(String gameId) {
    final prefix = '$_variantPrefix$gameId:';
    final results = <GameAnalysis>[];
    final seenIds = <String>{};

    for (final key in _storage.analysisBox.keys.whereType<String>()) {
      if (!key.startsWith(prefix)) continue;
      final raw = _storage.analysisBox.get(key);
      if (raw == null || raw.isEmpty) continue;
      try {
        final decoded = GameAnalysis.fromJsonString(raw);
        if (seenIds.add(decoded.analysisId)) {
          results.add(decoded);
        }
      } catch (_) {
        // Safely skip corrupt variant entries.
      }
    }

    final primary = getAnalysis(gameId);
    if (primary != null && seenIds.add(primary.analysisId)) {
      results.add(primary);
    }

    results.sort((a, b) => b.analyzedAtUtc.compareTo(a.analyzedAtUtc));
    return results;
  }

  /// Retrieves a specific analysis matching exact [configuration] and [engineVersion].
  GameAnalysis? getAnalysisByConfiguration({
    required String gameId,
    required String engineName,
    required String engineVersion,
    required EngineConfiguration configuration,
  }) {
    final expectedId = GameAnalysis.buildDeterministicAnalysisId(
      gameId: gameId,
      engineName: engineName,
      engineVersion: engineVersion,
      configuration: configuration,
    );
    final raw = _storage.analysisBox.get(_variantKey(gameId, expectedId));
    if (raw != null && raw.isNotEmpty) {
      try {
        return GameAnalysis.fromJsonString(raw);
      } catch (_) {
        return null;
      }
    }
    final primary = getAnalysis(gameId);
    if (primary != null && primary.analysisId == expectedId) {
      return primary;
    }
    return null;
  }

  Future<void> deleteAnalysis(String gameId) async {
    await _storage.analysisBox.delete(gameId);
    final prefix = '$_variantPrefix$gameId:';
    final variantKeys = _storage.analysisBox.keys
        .whereType<String>()
        .where((k) => k.startsWith(prefix))
        .toList();
    for (final k in variantKeys) {
      await _storage.analysisBox.delete(k);
    }
    await deleteCheckpoint(gameId);
  }

  AnalysisCheckpoint? getCheckpoint(String gameId) {
    final raw = _storage.analysisBox.get('$_checkpointPrefix$gameId');
    if (raw == null || raw.isEmpty) return null;
    try {
      return AnalysisCheckpoint.fromJsonString(raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveCheckpoint(AnalysisCheckpoint checkpoint) async {
    await _storage.analysisBox.put(
      '$_checkpointPrefix${checkpoint.gameId}',
      checkpoint.toJsonString(),
    );
  }

  Future<void> deleteCheckpoint(String gameId) async {
    await _storage.analysisBox.delete('$_checkpointPrefix$gameId');
  }

  Future<void> clearAllAnalyses() async {
    await _storage.analysisBox.clear();
  }

  String _variantKey(String gameId, String analysisId) =>
      '$_variantPrefix$gameId:$analysisId';
}
