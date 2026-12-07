class GamePlayer {
  const GamePlayer({required this.username, this.rating});

  final String username;
  final int? rating;

  Map<String, dynamic> toJson() => {'username': username, 'rating': rating};

  factory GamePlayer.fromJson(Map<String, dynamic> json) {
    return GamePlayer(
      username: (json['username'] as String?) ?? 'Unknown',
      rating: json['rating'] as int?,
    );
  }
}
