enum GameResult {
  whiteWin,
  blackWin,
  draw,
  unknown;

  String get pgnNotation => switch (this) {
    GameResult.whiteWin => '1-0',
    GameResult.blackWin => '0-1',
    GameResult.draw => '1/2-1/2',
    GameResult.unknown => '*',
  };

  static GameResult fromPgn(String? raw) => switch (raw?.trim()) {
    '1-0' => GameResult.whiteWin,
    '0-1' => GameResult.blackWin,
    '1/2-1/2' => GameResult.draw,
    _ => GameResult.unknown,
  };
}

enum PlayerColor { white, black }

enum TimeControlCategory {
  bullet,
  blitz,
  rapid,
  classical,
  correspondence,
  unknown;

  String get displayName => switch (this) {
    TimeControlCategory.bullet => 'Bullet',
    TimeControlCategory.blitz => 'Blitz',
    TimeControlCategory.rapid => 'Rapid',
    TimeControlCategory.classical => 'Classical',
    TimeControlCategory.correspondence => 'Correspondence',
    TimeControlCategory.unknown => 'Other',
  };

  /// Classifies standard PGN TimeControl strings (e.g. "180+2", "600", "1/86400").
  static TimeControlCategory fromTimeControl(String? raw) {
    if (raw == null || raw.isEmpty || raw == '-') {
      return TimeControlCategory.unknown;
    }
    if (raw.contains('/')) {
      return TimeControlCategory.correspondence;
    }
    final parts = raw.split('+');
    final baseSeconds = int.tryParse(parts.first);
    if (baseSeconds == null) return TimeControlCategory.unknown;
    final increment = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    final estimatedTotal = baseSeconds + 40 * increment;

    if (estimatedTotal < 180) return TimeControlCategory.bullet;
    if (estimatedTotal < 600) return TimeControlCategory.blitz;
    if (estimatedTotal < 1800) return TimeControlCategory.rapid;
    return TimeControlCategory.classical;
  }
}
