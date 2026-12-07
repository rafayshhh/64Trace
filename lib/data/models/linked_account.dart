import 'dart:convert';

enum ChessPlatform {
  chessCom,
  lichess;

  String get displayName => switch (this) {
        ChessPlatform.chessCom => 'Chess.com',
        ChessPlatform.lichess => 'Lichess',
      };
}

class PlatformRatings {
  const PlatformRatings({
    this.bullet,
    this.blitz,
    this.rapid,
    this.classical,
  });

  final int? bullet;
  final int? blitz;
  final int? rapid;
  final int? classical;

  bool get hasAny =>
      bullet != null || blitz != null || rapid != null || classical != null;

  Map<String, dynamic> toJson() => {
        'bullet': bullet,
        'blitz': blitz,
        'rapid': rapid,
        'classical': classical,
      };

  factory PlatformRatings.fromJson(Map<String, dynamic> json) {
    return PlatformRatings(
      bullet: json['bullet'] as int?,
      blitz: json['blitz'] as int?,
      rapid: json['rapid'] as int?,
      classical: json['classical'] as int?,
    );
  }
}

class LinkedAccount {
  const LinkedAccount({
    required this.platform,
    required this.username,
    required this.connectedAt,
    this.avatarUrl,
    this.title,
    this.ratings = const PlatformRatings(),
  });

  final ChessPlatform platform;
  final String username;
  final DateTime connectedAt;
  final String? avatarUrl;
  final String? title;
  final PlatformRatings ratings;

  Map<String, dynamic> toJson() => {
        'platform': platform.name,
        'username': username,
        'connectedAt': connectedAt.toIso8601String(),
        'avatarUrl': avatarUrl,
        'title': title,
        'ratings': ratings.toJson(),
      };

  String toJsonString() => jsonEncode(toJson());

  factory LinkedAccount.fromJson(Map<String, dynamic> json) {
    return LinkedAccount(
      platform: ChessPlatform.values.byName(json['platform'] as String),
      username: json['username'] as String,
      connectedAt: DateTime.parse(json['connectedAt'] as String),
      avatarUrl: json['avatarUrl'] as String?,
      title: json['title'] as String?,
      ratings: json['ratings'] != null
          ? PlatformRatings.fromJson(json['ratings'] as Map<String, dynamic>)
          : const PlatformRatings(),
    );
  }

  factory LinkedAccount.fromJsonString(String raw) =>
      LinkedAccount.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
