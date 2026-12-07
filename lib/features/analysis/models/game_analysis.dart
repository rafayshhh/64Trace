import 'dart:convert';

import '../../../data/models/game_result.dart';
import '../../../data/models/linked_account.dart';
import 'engine_configuration.dart';
import 'move_analysis.dart';
import 'move_classification.dart';

/// Persisted engine analysis for a single [ChessGame], keyed by [gameId].
class GameAnalysis {
  const GameAnalysis({
    required this.gameId,
    required this.platform,
    required this.analyzedAtUtc,
    required this.engineName,
    required this.engineVersion,
    required this.configuration,
    required this.moves,
    this.whiteAvgCpLoss,
    this.blackAvgCpLoss,
    this.isComplete = true,
    this.schemaVersion = currentSchemaVersion,
  });

  static const int currentSchemaVersion = 1;

  final String gameId;
  final ChessPlatform platform;
  final DateTime analyzedAtUtc;
  final String engineName;
  final String engineVersion;
  final EngineConfiguration configuration;
  final List<MoveAnalysis> moves;

  /// Mean centipawn loss across White moves (null if no evaluable White moves).
  final double? whiteAvgCpLoss;

  /// Mean centipawn loss across Black moves (null if no evaluable Black moves).
  final double? blackAvgCpLoss;

  final bool isComplete;
  final int schemaVersion;

  Map<MoveClassification, int> classificationCountsFor(PlayerColor side) {
    final counts = <MoveClassification, int>{};
    for (final move in moves) {
      if (move.side == side) {
        counts[move.classification] = (counts[move.classification] ?? 0) + 1;
      }
    }
    return counts;
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'gameId': gameId,
    'platform': platform.name,
    'analyzedAtUtc': analyzedAtUtc.toUtc().toIso8601String(),
    'engineName': engineName,
    'engineVersion': engineVersion,
    'configuration': configuration.toJson(),
    'moves': moves.map((m) => m.toJson()).toList(),
    'whiteAvgCpLoss': whiteAvgCpLoss,
    'blackAvgCpLoss': blackAvgCpLoss,
    'isComplete': isComplete,
  };

  String toJsonString() => jsonEncode(toJson());

  factory GameAnalysis.fromJson(Map<String, dynamic> json) {
    final version = (json['schemaVersion'] as int?) ?? 1;
    if (version > currentSchemaVersion) {
      throw FormatException('Unsupported GameAnalysis schemaVersion: $version');
    }
    return GameAnalysis(
      schemaVersion: version,
      gameId: json['gameId'] as String,
      platform: ChessPlatform.values.byName(json['platform'] as String),
      analyzedAtUtc: DateTime.parse(json['analyzedAtUtc'] as String).toUtc(),
      engineName: (json['engineName'] as String?) ?? 'Stockfish',
      engineVersion: (json['engineVersion'] as String?) ?? 'unknown',
      configuration: EngineConfiguration.fromJson(
        json['configuration'] as Map<String, dynamic>,
      ),
      moves: (json['moves'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(MoveAnalysis.fromJson)
          .toList(),
      whiteAvgCpLoss: (json['whiteAvgCpLoss'] as num?)?.toDouble(),
      blackAvgCpLoss: (json['blackAvgCpLoss'] as num?)?.toDouble(),
      isComplete: (json['isComplete'] as bool?) ?? true,
    );
  }

  factory GameAnalysis.fromJsonString(String raw) =>
      GameAnalysis.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
