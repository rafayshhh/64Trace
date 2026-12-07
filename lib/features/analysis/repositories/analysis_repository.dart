import '../../../core/storage/local_storage_service.dart';
import '../models/game_analysis.dart';

/// Local-first persistence for [GameAnalysis] records, keyed by `ChessGame.id`.
/// Completely isolated from platform rating stores (`accounts_box`).
class AnalysisRepository {
  AnalysisRepository({required this._storage});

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

  /// Saves or overwrites analysis for [analysis.gameId] (prevents duplicates).
  Future<void> saveAnalysis(GameAnalysis analysis) async {
    await _storage.analysisBox.put(analysis.gameId, analysis.toJsonString());
  }

  Future<void> deleteAnalysis(String gameId) async {
    await _storage.analysisBox.delete(gameId);
  }

  Future<void> clearAllAnalyses() async {
    await _storage.analysisBox.clear();
  }
}
