import 'dart:convert';

import 'linked_account.dart';

class ImportMetadata {
  const ImportMetadata({
    required this.platform,
    required this.username,
    required this.lastSyncUtc,
    this.lastGameTimestampUtc,
    this.lastArchiveUrl,
    this.schemaVersion = 1,
  });

  final ChessPlatform platform;
  final String username;
  final DateTime lastSyncUtc;
  final DateTime? lastGameTimestampUtc;
  final String? lastArchiveUrl;
  final int schemaVersion;

  Map<String, dynamic> toJson() => {
    'platform': platform.name,
    'username': username,
    'lastSyncUtc': lastSyncUtc.toIso8601String(),
    'lastGameTimestampUtc': lastGameTimestampUtc?.toIso8601String(),
    'lastArchiveUrl': lastArchiveUrl,
    'schemaVersion': schemaVersion,
  };

  String toJsonString() => jsonEncode(toJson());

  factory ImportMetadata.fromJson(Map<String, dynamic> json) {
    return ImportMetadata(
      platform: ChessPlatform.values.byName(json['platform'] as String),
      username: json['username'] as String,
      lastSyncUtc: DateTime.parse(json['lastSyncUtc'] as String).toUtc(),
      lastGameTimestampUtc: json['lastGameTimestampUtc'] != null
          ? DateTime.tryParse(json['lastGameTimestampUtc'] as String)?.toUtc()
          : null,
      lastArchiveUrl: json['lastArchiveUrl'] as String?,
      schemaVersion: (json['schemaVersion'] as int?) ?? 1,
    );
  }

  factory ImportMetadata.fromJsonString(String raw) =>
      ImportMetadata.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
