import '../../../core/storage/local_storage_service.dart';
import '../models/training_records.dart';

/// Local Hive persistence repository for training sessions, attempts,
/// spaced-review scheduling metadata, and training preferences.
class TrainingRepository {
  TrainingRepository({required this._storage});

  final LocalStorageService _storage;

  static const String _sessionPrefix = 'session:';
  static const String _attemptPrefix = 'attempt:';
  static const String _reviewPrefix = 'review:';
  static const String _preferencesKey = 'preferences';

  static String sessionKey(String sessionId) => '$_sessionPrefix$sessionId';
  static String attemptKey(String attemptId) => '$_attemptPrefix$attemptId';
  static String reviewKey(String positionId) => '$_reviewPrefix$positionId';

  List<TrainingSessionRecord> getAllSessions() {
    final sessions = <TrainingSessionRecord>[];
    for (final entry in _storage.trainingBox.toMap().entries) {
      final key = entry.key;
      if (key is! String || !key.startsWith(_sessionPrefix)) continue;
      try {
        sessions.add(TrainingSessionRecord.fromJsonString(entry.value));
      } catch (_) {
        // Safely skip corrupt session records.
      }
    }
    sessions.sort((a, b) => b.completedAtUtc.compareTo(a.completedAtUtc));
    return sessions;
  }

  Future<bool> saveSession(TrainingSessionRecord record) async {
    final key = sessionKey(record.sessionId);
    if (_storage.trainingBox.containsKey(key)) return false;
    await _storage.trainingBox.put(key, record.toJsonString());
    return true;
  }

  List<TrainingAttempt> getAllAttempts() {
    final attempts = <TrainingAttempt>[];
    for (final entry in _storage.trainingBox.toMap().entries) {
      final key = entry.key;
      if (key is! String || !key.startsWith(_attemptPrefix)) continue;
      try {
        attempts.add(TrainingAttempt.fromJsonString(entry.value));
      } catch (_) {
        // Safely skip corrupt attempt records.
      }
    }
    attempts.sort((a, b) => b.attemptedAtUtc.compareTo(a.attemptedAtUtc));
    return attempts;
  }

  Future<bool> saveAttempt(TrainingAttempt attempt) async {
    final key = attemptKey(attempt.attemptId);
    if (_storage.trainingBox.containsKey(key)) return false;
    await _storage.trainingBox.put(key, attempt.toJsonString());
    return true;
  }

  Map<String, PositionReviewRecord> getReviewMap() {
    final map = <String, PositionReviewRecord>{};
    for (final entry in _storage.trainingBox.toMap().entries) {
      final key = entry.key;
      if (key is! String || !key.startsWith(_reviewPrefix)) continue;
      try {
        final record = PositionReviewRecord.fromJsonString(entry.value);
        map[record.positionId] = record;
      } catch (_) {
        // Safely skip corrupt review records.
      }
    }
    return map;
  }

  PositionReviewRecord? getReview(String positionId) {
    final raw = _storage.trainingBox.get(reviewKey(positionId));
    if (raw == null || raw.isEmpty) return null;
    try {
      return PositionReviewRecord.fromJsonString(raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveReviewRecord(PositionReviewRecord record) async {
    await _storage.trainingBox.put(
      reviewKey(record.positionId),
      record.toJsonString(),
    );
  }

  TrainingPreferences getPreferences() {
    final raw = _storage.trainingBox.get(_preferencesKey);
    if (raw == null || raw.isEmpty) return const TrainingPreferences();
    try {
      return TrainingPreferences.fromJsonString(raw);
    } catch (_) {
      return const TrainingPreferences();
    }
  }

  Future<void> savePreferences(TrainingPreferences prefs) async {
    await _storage.trainingBox.put(_preferencesKey, prefs.toJsonString());
  }
}
