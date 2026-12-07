import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../analysis/models/move_classification.dart';
import 'training_enums.dart';

/// Constructive feedback displayed after a training candidate move or answer reveal.
@immutable
class TrainingFeedback {
  const TrainingFeedback({
    required this.outcome,
    required this.attemptedMoveSan,
    required this.attemptedMoveUci,
    required this.expectedBestSan,
    required this.expectedBestUci,
    required this.userOriginalMoveSan,
    required this.recommendedLineSan,
    required this.message,
    this.deltaCp,
    this.evaluatedByLiveEngine = false,
  });

  final TrainingOutcome outcome;
  final String attemptedMoveSan;
  final String attemptedMoveUci;
  final String expectedBestSan;
  final String expectedBestUci;
  final String userOriginalMoveSan;
  final List<String> recommendedLineSan;
  final String message;

  /// Centipawn loss of the attempted move vs best move (from mover POV), when available.
  final int? deltaCp;
  final bool evaluatedByLiveEngine;
}

/// Persisted record of a single move attempt on a [TrainingPosition].
@immutable
class TrainingAttempt {
  TrainingAttempt({
    required this.sessionId,
    required this.positionId,
    required this.gameId,
    required this.mode,
    required this.classification,
    required this.outcome,
    required this.attemptedMoveUci,
    required this.attemptedMoveSan,
    required this.timeSpentMs,
    required this.attemptedAtUtc,
    String? attemptId,
  }) : attemptId =
           attemptId ??
           buildDeterministicId(
             sessionId: sessionId,
             positionId: positionId,
             attemptedAtUtc: attemptedAtUtc,
             attemptedMoveUci: attemptedMoveUci,
           );

  final String attemptId;
  final String sessionId;
  final String positionId;
  final String gameId;
  final TrainingMode mode;
  final MoveClassification classification;
  final TrainingOutcome outcome;
  final String attemptedMoveUci;
  final String attemptedMoveSan;
  final int timeSpentMs;
  final DateTime attemptedAtUtc;

  static String buildDeterministicId({
    required String sessionId,
    required String positionId,
    required DateTime attemptedAtUtc,
    required String attemptedMoveUci,
  }) {
    final fingerprint =
        '$sessionId|$positionId|${attemptedAtUtc.toUtc().millisecondsSinceEpoch}|$attemptedMoveUci';
    return 'att_${_fnv1a64Hex(fingerprint)}';
  }

  Map<String, dynamic> toJson() => {
    'attemptId': attemptId,
    'sessionId': sessionId,
    'positionId': positionId,
    'gameId': gameId,
    'mode': mode.name,
    'classification': classification.name,
    'outcome': outcome.name,
    'attemptedMoveUci': attemptedMoveUci,
    'attemptedMoveSan': attemptedMoveSan,
    'timeSpentMs': timeSpentMs,
    'attemptedAtUtc': attemptedAtUtc.toUtc().toIso8601String(),
  };

  String toJsonString() => jsonEncode(toJson());

  factory TrainingAttempt.fromJson(Map<String, dynamic> json) {
    return TrainingAttempt(
      attemptId: json['attemptId'] as String?,
      sessionId: json['sessionId'] as String,
      positionId: json['positionId'] as String,
      gameId: json['gameId'] as String,
      mode: TrainingMode.values.byName(
        (json['mode'] as String?) ?? TrainingMode.mixedPractice.name,
      ),
      classification: MoveClassification.values.byName(
        (json['classification'] as String?) ?? MoveClassification.unknown.name,
      ),
      outcome: TrainingOutcome.values.byName(
        (json['outcome'] as String?) ?? TrainingOutcome.incorrect.name,
      ),
      attemptedMoveUci: (json['attemptedMoveUci'] as String?) ?? '',
      attemptedMoveSan: (json['attemptedMoveSan'] as String?) ?? '',
      timeSpentMs: (json['timeSpentMs'] as int?) ?? 0,
      attemptedAtUtc: DateTime.parse(json['attemptedAtUtc'] as String).toUtc(),
    );
  }

  factory TrainingAttempt.fromJsonString(String raw) =>
      TrainingAttempt.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

/// Persisted summary of a completed training session.
@immutable
class TrainingSessionRecord {
  TrainingSessionRecord({
    required this.mode,
    required this.positionIds,
    required this.positionsAttempted,
    required this.correctAttempts,
    required this.alternativeAttempts,
    required this.incorrectAttempts,
    required this.totalTimeSpentMs,
    required this.completedAtUtc,
    String? sessionId,
    this.schemaVersion = currentSchemaVersion,
  }) : sessionId =
           sessionId ??
           buildDeterministicId(
             mode: mode,
             completedAtUtc: completedAtUtc,
             positionIds: positionIds,
           );

  static const int currentSchemaVersion = 1;

  final String sessionId;
  final TrainingMode mode;
  final List<String> positionIds;
  final int positionsAttempted;
  final int correctAttempts;
  final int alternativeAttempts;
  final int incorrectAttempts;
  final int totalTimeSpentMs;
  final DateTime completedAtUtc;
  final int schemaVersion;

  int get solvedCount => correctAttempts + alternativeAttempts;

  static String buildDeterministicId({
    required TrainingMode mode,
    required DateTime completedAtUtc,
    required List<String> positionIds,
  }) {
    final fingerprint =
        '${mode.name}|${completedAtUtc.toUtc().millisecondsSinceEpoch}|${positionIds.join(',')}';
    return 'sess_${_fnv1a64Hex(fingerprint)}';
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'sessionId': sessionId,
    'mode': mode.name,
    'positionIds': positionIds,
    'positionsAttempted': positionsAttempted,
    'correctAttempts': correctAttempts,
    'alternativeAttempts': alternativeAttempts,
    'incorrectAttempts': incorrectAttempts,
    'totalTimeSpentMs': totalTimeSpentMs,
    'completedAtUtc': completedAtUtc.toUtc().toIso8601String(),
  };

  String toJsonString() => jsonEncode(toJson());

  factory TrainingSessionRecord.fromJson(Map<String, dynamic> json) {
    return TrainingSessionRecord(
      schemaVersion: (json['schemaVersion'] as int?) ?? 1,
      sessionId: json['sessionId'] as String?,
      mode: TrainingMode.values.byName(
        (json['mode'] as String?) ?? TrainingMode.mixedPractice.name,
      ),
      positionIds: (json['positionIds'] as List<dynamic>? ?? const [])
          .cast<String>(),
      positionsAttempted: (json['positionsAttempted'] as int?) ?? 0,
      correctAttempts: (json['correctAttempts'] as int?) ?? 0,
      alternativeAttempts: (json['alternativeAttempts'] as int?) ?? 0,
      incorrectAttempts: (json['incorrectAttempts'] as int?) ?? 0,
      totalTimeSpentMs: (json['totalTimeSpentMs'] as int?) ?? 0,
      completedAtUtc: DateTime.parse(json['completedAtUtc'] as String).toUtc(),
    );
  }

  factory TrainingSessionRecord.fromJsonString(String raw) =>
      TrainingSessionRecord.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

/// Persisted lightweight spaced-review schedule metadata for a single [TrainingPosition].
@immutable
class PositionReviewRecord {
  const PositionReviewRecord({
    required this.positionId,
    required this.gameId,
    required this.consecutiveCorrect,
    required this.totalAttempts,
    required this.totalIncorrect,
    required this.intervalDays,
    required this.easeFactor,
    required this.nextReviewAtUtc,
    required this.lastReviewedAtUtc,
    required this.lastOutcome,
  });

  final String positionId;
  final String gameId;
  final int consecutiveCorrect;
  final int totalAttempts;
  final int totalIncorrect;
  final int intervalDays;
  final double easeFactor;
  final DateTime nextReviewAtUtc;
  final DateTime lastReviewedAtUtc;
  final TrainingOutcome lastOutcome;

  bool isDueAt(DateTime utcNow) => !nextReviewAtUtc.isAfter(utcNow);

  Map<String, dynamic> toJson() => {
    'positionId': positionId,
    'gameId': gameId,
    'consecutiveCorrect': consecutiveCorrect,
    'totalAttempts': totalAttempts,
    'totalIncorrect': totalIncorrect,
    'intervalDays': intervalDays,
    'easeFactor': easeFactor,
    'nextReviewAtUtc': nextReviewAtUtc.toUtc().toIso8601String(),
    'lastReviewedAtUtc': lastReviewedAtUtc.toUtc().toIso8601String(),
    'lastOutcome': lastOutcome.name,
  };

  String toJsonString() => jsonEncode(toJson());

  factory PositionReviewRecord.fromJson(Map<String, dynamic> json) {
    return PositionReviewRecord(
      positionId: json['positionId'] as String,
      gameId: json['gameId'] as String,
      consecutiveCorrect: (json['consecutiveCorrect'] as int?) ?? 0,
      totalAttempts: (json['totalAttempts'] as int?) ?? 0,
      totalIncorrect: (json['totalIncorrect'] as int?) ?? 0,
      intervalDays: (json['intervalDays'] as int?) ?? 0,
      easeFactor: (json['easeFactor'] as num?)?.toDouble() ?? 2.0,
      nextReviewAtUtc: DateTime.parse(json['nextReviewAtUtc'] as String)
          .toUtc(),
      lastReviewedAtUtc: DateTime.parse(json['lastReviewedAtUtc'] as String)
          .toUtc(),
      lastOutcome: TrainingOutcome.values.byName(
        (json['lastOutcome'] as String?) ?? TrainingOutcome.incorrect.name,
      ),
    );
  }

  factory PositionReviewRecord.fromJsonString(String raw) =>
      PositionReviewRecord.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

/// User-configurable local training session preferences.
@immutable
class TrainingPreferences {
  const TrainingPreferences({
    this.preferredMode = TrainingMode.mixedPractice,
    this.sessionLength = 10,
    this.acceptableCpTolerance = 35,
    this.ignoreScheduleForPractice = false,
  });

  final TrainingMode preferredMode;
  final int sessionLength;
  final int acceptableCpTolerance;
  final bool ignoreScheduleForPractice;

  TrainingPreferences copyWith({
    TrainingMode? preferredMode,
    int? sessionLength,
    int? acceptableCpTolerance,
    bool? ignoreScheduleForPractice,
  }) {
    return TrainingPreferences(
      preferredMode: preferredMode ?? this.preferredMode,
      sessionLength: sessionLength ?? this.sessionLength,
      acceptableCpTolerance:
          acceptableCpTolerance ?? this.acceptableCpTolerance,
      ignoreScheduleForPractice:
          ignoreScheduleForPractice ?? this.ignoreScheduleForPractice,
    );
  }

  Map<String, dynamic> toJson() => {
    'preferredMode': preferredMode.name,
    'sessionLength': sessionLength,
    'acceptableCpTolerance': acceptableCpTolerance,
    'ignoreScheduleForPractice': ignoreScheduleForPractice,
  };

  String toJsonString() => jsonEncode(toJson());

  factory TrainingPreferences.fromJson(Map<String, dynamic> json) {
    return TrainingPreferences(
      preferredMode: TrainingMode.values.byName(
        (json['preferredMode'] as String?) ?? TrainingMode.mixedPractice.name,
      ),
      sessionLength: ((json['sessionLength'] as int?) ?? 10).clamp(1, 50),
      acceptableCpTolerance: ((json['acceptableCpTolerance'] as int?) ?? 35)
          .clamp(10, 80),
      ignoreScheduleForPractice:
          (json['ignoreScheduleForPractice'] as bool?) ?? false,
    );
  }

  factory TrainingPreferences.fromJsonString(String raw) =>
      TrainingPreferences.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

String _fnv1a64Hex(String input) {
  var hash = BigInt.parse('cbf29ce484222325', radix: 16);
  final prime = BigInt.parse('100000001b3', radix: 16);
  final mask = BigInt.parse('ffffffffffffffff', radix: 16);
  for (final unit in input.codeUnits) {
    hash = (hash ^ BigInt.from(unit)) & mask;
    hash = (hash * prime) & mask;
  }
  return hash.toRadixString(16).padLeft(16, '0');
}
