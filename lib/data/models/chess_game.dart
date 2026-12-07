import 'dart:convert';

import 'game_metadata.dart';
import 'game_player.dart';
import 'game_result.dart';
import 'linked_account.dart';

class ChessGame {
  const ChessGame({
    required this.id,
    required this.platform,
    required this.white,
    required this.black,
    required this.result,
    required this.pgn,
    required this.importedAtUtc,
    this.externalId,
    this.playedAtUtc,
    this.timeControl,
    this.timeControlCategory = TimeControlCategory.unknown,
    this.rated,
    this.opening,
    this.eco,
    this.playerColor,
    this.metadata = const GameMetadata(),
  });

  final String id;
  final ChessPlatform platform;
  final String? externalId;
  final GamePlayer white;
  final GamePlayer black;
  final GameResult result;
  final DateTime? playedAtUtc;
  final String? timeControl;
  final TimeControlCategory timeControlCategory;
  final bool? rated;
  final String? opening;
  final String? eco;
  final PlayerColor? playerColor;
  final String pgn;
  final DateTime importedAtUtc;
  final GameMetadata metadata;

  /// Deterministic local ID for deduplication across refreshes and restarts.
  /// Uses FNV-1a 64-bit hashing via [BigInt] for identical results on Android & Web.
  static String buildDeterministicId({
    required ChessPlatform platform,
    String? externalId,
    required String whiteUsername,
    required String blackUsername,
    DateTime? playedAtUtc,
    String? timeControl,
    required String pgn,
  }) {
    if (externalId != null && externalId.trim().isNotEmpty) {
      return '${platform.name}:${externalId.trim()}';
    }
    final ts = playedAtUtc?.toUtc().millisecondsSinceEpoch ?? 0;
    final tc = timeControl ?? '';
    final normalizedPgn = pgn.trim();
    final fingerprint =
        '${platform.name}|${whiteUsername.toLowerCase()}|${blackUsername.toLowerCase()}|$ts|$tc|$normalizedPgn';
    return '${platform.name}:fp_${_fnv1a64Hex(fingerprint)}';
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

  Map<String, dynamic> toJson() => {
    'id': id,
    'platform': platform.name,
    'externalId': externalId,
    'white': white.toJson(),
    'black': black.toJson(),
    'result': result.name,
    'playedAtUtc': playedAtUtc?.toIso8601String(),
    'timeControl': timeControl,
    'timeControlCategory': timeControlCategory.name,
    'rated': rated,
    'opening': opening,
    'eco': eco,
    'playerColor': playerColor?.name,
    'pgn': pgn,
    'importedAtUtc': importedAtUtc.toIso8601String(),
    'metadata': metadata.toJson(),
  };

  String toJsonString() => jsonEncode(toJson());

  factory ChessGame.fromJson(Map<String, dynamic> json) {
    return ChessGame(
      id: json['id'] as String,
      platform: ChessPlatform.values.byName(json['platform'] as String),
      externalId: json['externalId'] as String?,
      white: GamePlayer.fromJson(json['white'] as Map<String, dynamic>),
      black: GamePlayer.fromJson(json['black'] as Map<String, dynamic>),
      result: GameResult.values.byName(json['result'] as String),
      playedAtUtc: json['playedAtUtc'] != null
          ? DateTime.tryParse(json['playedAtUtc'] as String)?.toUtc()
          : null,
      timeControl: json['timeControl'] as String?,
      timeControlCategory: json['timeControlCategory'] != null
          ? TimeControlCategory.values.byName(
              json['timeControlCategory'] as String,
            )
          : TimeControlCategory.unknown,
      rated: json['rated'] as bool?,
      opening: json['opening'] as String?,
      eco: json['eco'] as String?,
      playerColor: json['playerColor'] != null
          ? PlayerColor.values.byName(json['playerColor'] as String)
          : null,
      pgn: (json['pgn'] as String?) ?? '',
      importedAtUtc: DateTime.parse(json['importedAtUtc'] as String).toUtc(),
      metadata: json['metadata'] != null
          ? GameMetadata.fromJson(json['metadata'] as Map<String, dynamic>)
          : const GameMetadata(),
    );
  }

  factory ChessGame.fromJsonString(String raw) =>
      ChessGame.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
