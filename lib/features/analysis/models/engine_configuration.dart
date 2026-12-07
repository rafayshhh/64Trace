/// Configurable Stockfish search parameters with mobile- and browser-safe defaults.
class EngineConfiguration {
  const EngineConfiguration({
    this.depth = 12,
    this.movetimeMs = 1200,
    this.multiPv = 1,
    this.threads = 1,
    this.hashMb = 16,
    this.schemaVersion = currentSchemaVersion,
  }) : assert(depth >= 1 && depth <= 30),
       assert(multiPv >= 1 && multiPv <= 5),
       assert(threads >= 1 && threads <= 8),
       assert(hashMb >= 1 && hashMb <= 256);

  static const int currentSchemaVersion = 1;

  /// Maximum search depth per position.
  final int depth;

  /// Optional per-position search time cap in milliseconds.
  final int? movetimeMs;

  /// Number of principal variation lines requested from Stockfish.
  final int multiPv;

  /// Worker thread count (effective on native Android; single-threaded on Web WASM).
  final int threads;

  /// Hash table size in megabytes.
  final int hashMb;

  final int schemaVersion;

  EngineConfiguration copyWith({
    int? depth,
    int? movetimeMs,
    bool clearMovetime = false,
    int? multiPv,
    int? threads,
    int? hashMb,
  }) {
    return EngineConfiguration(
      depth: (depth ?? this.depth).clamp(1, 30),
      movetimeMs: clearMovetime ? null : (movetimeMs ?? this.movetimeMs),
      multiPv: (multiPv ?? this.multiPv).clamp(1, 5),
      threads: (threads ?? this.threads).clamp(1, 8),
      hashMb: (hashMb ?? this.hashMb).clamp(1, 256),
      schemaVersion: schemaVersion,
    );
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'depth': depth,
    'movetimeMs': movetimeMs,
    'multiPv': multiPv,
    'threads': threads,
    'hashMb': hashMb,
  };

  factory EngineConfiguration.fromJson(Map<String, dynamic> json) {
    return EngineConfiguration(
      depth: ((json['depth'] as int?) ?? 12).clamp(1, 30),
      movetimeMs: json['movetimeMs'] as int?,
      multiPv: ((json['multiPv'] as int?) ?? 1).clamp(1, 5),
      threads: ((json['threads'] as int?) ?? 1).clamp(1, 8),
      hashMb: ((json['hashMb'] as int?) ?? 16).clamp(1, 256),
      schemaVersion: (json['schemaVersion'] as int?) ?? 1,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EngineConfiguration &&
          depth == other.depth &&
          movetimeMs == other.movetimeMs &&
          multiPv == other.multiPv &&
          threads == other.threads &&
          hashMb == other.hashMb &&
          schemaVersion == other.schemaVersion;

  @override
  int get hashCode =>
      Object.hash(depth, movetimeMs, multiPv, threads, hashMb, schemaVersion);
}
