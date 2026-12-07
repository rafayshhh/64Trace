import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'engine_configuration.dart';
import 'engine_evaluation.dart';
import 'game_position.dart';
import 'game_position_sequence.dart';

/// Engine evaluation paired with the exact [GamePosition] and engine metadata.
@immutable
class PositionAnalysisEntry {
  const PositionAnalysisEntry({
    required this.position,
    required this.evaluation,
    required this.engineName,
    required this.engineVersion,
    required this.evaluatedAtUtc,
  });

  final GamePosition position;
  final EngineEvaluation evaluation;
  final String engineName;
  final String engineVersion;
  final DateTime evaluatedAtUtc;
}

/// Ordered collection of [PositionAnalysisEntry] results covering a [GamePositionSequence].
@immutable
class PositionSequenceAnalysisResult {
  const PositionSequenceAnalysisResult({
    required this.sequence,
    required this.entries,
    required this.entriesByIndex,
    required this.configuration,
    required this.engineName,
    required this.engineVersion,
    required this.elapsed,
    this.isComplete = true,
  });

  final GamePositionSequence sequence;
  final List<PositionAnalysisEntry> entries;
  final Map<int, PositionAnalysisEntry> entriesByIndex;
  final EngineConfiguration configuration;
  final String engineName;
  final String engineVersion;
  final Duration elapsed;
  final bool isComplete;

  PositionAnalysisEntry? entryForPosition(int positionIndex) =>
      entriesByIndex[positionIndex];
}

/// Serializable checkpoint of completed per-position evaluations for pause/resume.
@immutable
class AnalysisCheckpoint {
  const AnalysisCheckpoint({
    required this.gameId,
    required this.configuration,
    required this.evaluatedByIndex,
    required this.savedAtUtc,
    this.schemaVersion = currentSchemaVersion,
  });

  static const int currentSchemaVersion = 1;

  final String gameId;
  final EngineConfiguration configuration;
  final Map<int, EngineEvaluation> evaluatedByIndex;
  final DateTime savedAtUtc;
  final int schemaVersion;

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'gameId': gameId,
    'configuration': configuration.toJson(),
    'evaluatedByIndex': {
      for (final entry in evaluatedByIndex.entries)
        entry.key.toString(): entry.value.toJson(),
    },
    'savedAtUtc': savedAtUtc.toUtc().toIso8601String(),
  };

  String toJsonString() => jsonEncode(toJson());

  factory AnalysisCheckpoint.fromJson(Map<String, dynamic> json) {
    final version = (json['schemaVersion'] as int?) ?? 1;
    if (version > currentSchemaVersion) {
      throw FormatException(
        'Unsupported AnalysisCheckpoint schemaVersion: $version',
      );
    }
    final rawMap =
        json['evaluatedByIndex'] as Map<String, dynamic>? ?? const {};
    final parsed = <int, EngineEvaluation>{};
    for (final entry in rawMap.entries) {
      final idx = int.tryParse(entry.key);
      final value = entry.value;
      if (idx != null && value is Map<String, dynamic>) {
        parsed[idx] = EngineEvaluation.fromJson(value);
      }
    }
    return AnalysisCheckpoint(
      schemaVersion: version,
      gameId: json['gameId'] as String,
      configuration: EngineConfiguration.fromJson(
        json['configuration'] as Map<String, dynamic>,
      ),
      evaluatedByIndex: Map<int, EngineEvaluation>.unmodifiable(parsed),
      savedAtUtc: DateTime.parse(json['savedAtUtc'] as String).toUtc(),
    );
  }

  factory AnalysisCheckpoint.fromJsonString(String raw) =>
      AnalysisCheckpoint.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
