import 'dart:convert';

import '../../../data/models/game_result.dart';
import '../../../data/models/linked_account.dart';
import 'engine_configuration.dart';
import 'game_insights.dart';
import 'move_analysis.dart';
import 'move_classification.dart';

/// Persisted engine analysis for a single [ChessGame], uniquely identified by
/// [analysisId] across game, engine version, and analysis configuration.
class GameAnalysis {
  GameAnalysis({
    required this.gameId,
    required this.platform,
    required this.analyzedAtUtc,
    required this.engineName,
    required this.engineVersion,
    required this.configuration,
    required this.moves,
    String? analysisId,
    this.whiteAvgCpLoss,
    this.blackAvgCpLoss,
    this.whiteAccuracy,
    this.blackAccuracy,
    this.accuracyDisclaimer = defaultAccuracyDisclaimer,
    this.insights,
    this.isComplete = true,
    this.schemaVersion = currentSchemaVersion,
  }) : analysisId =
           analysisId ??
           buildDeterministicAnalysisId(
             gameId: gameId,
             engineName: engineName,
             engineVersion: engineVersion,
             configuration: configuration,
           );

  static const int currentSchemaVersion = 2;

  static const String defaultAccuracyDisclaimer =
      '64Trace accuracy is a proprietary local estimate derived from engine win-probability changes; it is not an official Chess.com or Lichess rating and does not measure overall playing skill.';

  /// Deterministic cross-platform identifier (`<gameId>:<fnv1a64>`).
  final String analysisId;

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

  /// Proprietary White accuracy estimate in `[0.0, 100.0]`, or null if unavailable.
  final double? whiteAccuracy;

  /// Proprietary Black accuracy estimate in `[0.0, 100.0]`, or null if unavailable.
  final double? blackAccuracy;

  /// Transparent methodology disclosure for [whiteAccuracy] / [blackAccuracy].
  final String accuracyDisclaimer;

  /// Game-level move counts, biggest swings, critical moments, and turning points.
  final GameInsights? insights;

  final bool isComplete;
  final int schemaVersion;

  List<CriticalMoment> get criticalMoments =>
      insights?.criticalMoments ?? const [];

  static String buildDeterministicAnalysisId({
    required String gameId,
    required String engineName,
    required String engineVersion,
    required EngineConfiguration configuration,
  }) {
    final fingerprint =
        '$gameId|${engineName.trim().toLowerCase()}|${engineVersion.trim()}|'
        'd${configuration.depth}|t${configuration.movetimeMs ?? 0}|'
        'pv${configuration.multiPv}|h${configuration.hashMb}|th${configuration.threads}';
    return '$gameId:${_fnv1a64Hex(fingerprint)}';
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
    'analysisId': analysisId,
    'gameId': gameId,
    'platform': platform.name,
    'analyzedAtUtc': analyzedAtUtc.toUtc().toIso8601String(),
    'engineName': engineName,
    'engineVersion': engineVersion,
    'configuration': configuration.toJson(),
    'moves': moves.map((m) => m.toJson()).toList(),
    'whiteAvgCpLoss': whiteAvgCpLoss,
    'blackAvgCpLoss': blackAvgCpLoss,
    'whiteAccuracy': whiteAccuracy,
    'blackAccuracy': blackAccuracy,
    'accuracyDisclaimer': accuracyDisclaimer,
    'insights': insights?.toJson(),
    'isComplete': isComplete,
  };

  String toJsonString() => jsonEncode(toJson());

  factory GameAnalysis.fromJson(Map<String, dynamic> json) {
    final version = (json['schemaVersion'] as int?) ?? 1;
    if (version > currentSchemaVersion) {
      throw FormatException('Unsupported GameAnalysis schemaVersion: $version');
    }
    final insightsRaw = json['insights'];
    return GameAnalysis(
      schemaVersion: version,
      analysisId: json['analysisId'] as String?,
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
      whiteAccuracy: (json['whiteAccuracy'] as num?)?.toDouble(),
      blackAccuracy: (json['blackAccuracy'] as num?)?.toDouble(),
      accuracyDisclaimer:
          (json['accuracyDisclaimer'] as String?) ?? defaultAccuracyDisclaimer,
      insights: insightsRaw is Map<String, dynamic>
          ? GameInsights.fromJson(insightsRaw)
          : null,
      isComplete: (json['isComplete'] as bool?) ?? true,
    );
  }

  factory GameAnalysis.fromJsonString(String raw) =>
      GameAnalysis.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
