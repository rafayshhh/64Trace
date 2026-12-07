/// Careful, conservative opening name normalizer that preserves distinct
/// variations while cleaning formatting artifacts.
abstract final class OpeningNormalizer {
  static String normalize(String? rawOpening, {String? eco}) {
    final trimmed = rawOpening?.trim() ?? '';
    if (trimmed.isEmpty || trimmed == '?') {
      if (eco != null && eco.trim().isNotEmpty && eco.trim() != '?') {
        return 'ECO ${eco.trim().toUpperCase()}';
      }
      return 'Unknown Opening';
    }

    // Collapse internal whitespace.
    var cleaned = trimmed.replaceAll(RegExp(r'\s+'), ' ');
    // Strip trailing inline move sequences like "1. e4 e5" if embedded by PGN exporters.
    cleaned = cleaned.replaceFirst(RegExp(r'\s+\d+\..*$'), '').trim();
    if (cleaned.isEmpty) return 'Unknown Opening';
    return cleaned;
  }

  static String groupKey(String? rawOpening, {String? eco}) {
    final norm = normalize(rawOpening, eco: eco);
    return norm.toLowerCase();
  }
}
