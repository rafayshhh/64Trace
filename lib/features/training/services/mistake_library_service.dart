import 'package:flutter/foundation.dart';

import '../../../data/models/game_result.dart';
import '../../analysis/models/move_classification.dart';
import '../models/training_enums.dart';
import '../models/training_position.dart';

/// Filter & sort specification for querying [TrainingPosition] records.
@immutable
class MistakeFilterCriteria {
  const MistakeFilterCriteria({
    this.classifications = const {},
    this.result,
    this.openingQuery,
    this.timePeriod = TimeFilterPeriod.all,
    this.customStartUtc,
    this.customEndUtc,
    this.searchQuery = '',
    this.sortOrder = MistakeSortOrder.dateNewest,
    this.openingPhaseOnly = false,
    this.endgamePhaseOnly = false,
  });

  final Set<MoveClassification> classifications;
  final GameResult? result;
  final String? openingQuery;
  final TimeFilterPeriod timePeriod;
  final DateTime? customStartUtc;
  final DateTime? customEndUtc;
  final String searchQuery;
  final MistakeSortOrder sortOrder;
  final bool openingPhaseOnly;
  final bool endgamePhaseOnly;

  bool get hasActiveFilters =>
      classifications.isNotEmpty ||
      result != null ||
      (openingQuery != null && openingQuery!.trim().isNotEmpty) ||
      timePeriod != TimeFilterPeriod.all ||
      searchQuery.trim().isNotEmpty ||
      openingPhaseOnly ||
      endgamePhaseOnly;

  MistakeFilterCriteria copyWith({
    Set<MoveClassification>? classifications,
    GameResult? result,
    bool clearResult = false,
    String? openingQuery,
    bool clearOpeningQuery = false,
    TimeFilterPeriod? timePeriod,
    DateTime? customStartUtc,
    DateTime? customEndUtc,
    bool clearCustomDates = false,
    String? searchQuery,
    MistakeSortOrder? sortOrder,
    bool? openingPhaseOnly,
    bool? endgamePhaseOnly,
  }) {
    return MistakeFilterCriteria(
      classifications: classifications ?? this.classifications,
      result: clearResult ? null : (result ?? this.result),
      openingQuery: clearOpeningQuery
          ? null
          : (openingQuery ?? this.openingQuery),
      timePeriod: timePeriod ?? this.timePeriod,
      customStartUtc: clearCustomDates
          ? null
          : (customStartUtc ?? this.customStartUtc),
      customEndUtc: clearCustomDates
          ? null
          : (customEndUtc ?? this.customEndUtc),
      searchQuery: searchQuery ?? this.searchQuery,
      sortOrder: sortOrder ?? this.sortOrder,
      openingPhaseOnly: openingPhaseOnly ?? this.openingPhaseOnly,
      endgamePhaseOnly: endgamePhaseOnly ?? this.endgamePhaseOnly,
    );
  }
}

/// Pure filtering, searching, and sorting service for [MistakeLibraryScreen]
/// and Custom Review session building.
class MistakeLibraryService {
  const MistakeLibraryService();

  List<TrainingPosition> filterAndSort(
    List<TrainingPosition> positions,
    MistakeFilterCriteria criteria, {
    DateTime? nowUtc,
  }) {
    final utcNow = (nowUtc ?? DateTime.now()).toUtc();
    final query = criteria.searchQuery.trim().toLowerCase();
    final openingFilter = criteria.openingQuery?.trim().toLowerCase();

    final filtered = positions.where((p) {
      if (criteria.classifications.isNotEmpty) {
        final matchesClass =
            criteria.classifications.contains(p.classification) ||
            (criteria.classifications.contains(MoveClassification.missedWin) &&
                p.forcedMateMissed);
        if (!matchesClass) return false;
      }

      if (criteria.result != null && p.game.result != criteria.result) {
        return false;
      }

      if (criteria.openingPhaseOnly && !p.isOpeningPhase) {
        return false;
      }

      if (criteria.endgamePhaseOnly && !p.isEndgamePhase) {
        return false;
      }

      if (openingFilter != null && openingFilter.isNotEmpty) {
        final openingText = '${p.game.eco ?? ''} ${p.game.opening ?? ''}'
            .toLowerCase();
        if (!openingText.contains(openingFilter)) return false;
      }

      if (!_matchesTimePeriod(p.gameTimestampUtc, criteria, utcNow)) {
        return false;
      }

      if (query.isNotEmpty) {
        final haystack = [
          p.game.white.username,
          p.game.black.username,
          p.game.opening ?? '',
          p.game.eco ?? '',
          p.playedMoveSan,
          p.bestMoveSan ?? '',
          p.explanation ?? '',
          p.classification.displayName,
        ].join(' ').toLowerCase();
        if (!haystack.contains(query)) return false;
      }

      return true;
    }).toList();

    switch (criteria.sortOrder) {
      case MistakeSortOrder.dateNewest:
        filtered.sort((a, b) {
          final cmp = b.gameTimestampUtc.compareTo(a.gameTimestampUtc);
          return cmp != 0 ? cmp : a.ply.compareTo(b.ply);
        });
      case MistakeSortOrder.dateOldest:
        filtered.sort((a, b) {
          final cmp = a.gameTimestampUtc.compareTo(b.gameTimestampUtc);
          return cmp != 0 ? cmp : a.ply.compareTo(b.ply);
        });
      case MistakeSortOrder.severityWorst:
        filtered.sort((a, b) {
          final cmp = b.severityScore.compareTo(a.severityScore);
          if (cmp != 0) return cmp;
          return b.gameTimestampUtc.compareTo(a.gameTimestampUtc);
        });
      case MistakeSortOrder.gameGrouped:
        filtered.sort((a, b) {
          final dateCmp = b.gameTimestampUtc.compareTo(a.gameTimestampUtc);
          if (dateCmp != 0) return dateCmp;
          final idCmp = a.gameId.compareTo(b.gameId);
          if (idCmp != 0) return idCmp;
          return a.ply.compareTo(b.ply);
        });
    }

    return filtered;
  }

  /// Lists distinct non-empty opening labels present across [positions], ordered alphabetically.
  List<String> extractAvailableOpenings(List<TrainingPosition> positions) {
    final openings = <String>{};
    for (final p in positions) {
      final raw = p.game.opening?.trim();
      if (raw != null && raw.isNotEmpty) {
        openings.add(raw);
      }
    }
    final sorted = openings.toList()..sort();
    return sorted;
  }

  static bool _matchesTimePeriod(
    DateTime gameUtc,
    MistakeFilterCriteria criteria,
    DateTime utcNow,
  ) {
    return switch (criteria.timePeriod) {
      TimeFilterPeriod.all => true,
      TimeFilterPeriod.last7Days => !gameUtc.isBefore(
        utcNow.subtract(const Duration(days: 7)),
      ),
      TimeFilterPeriod.last30Days => !gameUtc.isBefore(
        utcNow.subtract(const Duration(days: 30)),
      ),
      TimeFilterPeriod.last90Days => !gameUtc.isBefore(
        utcNow.subtract(const Duration(days: 90)),
      ),
      TimeFilterPeriod.custom =>
        (criteria.customStartUtc == null ||
                !gameUtc.isBefore(criteria.customStartUtc!.toUtc())) &&
            (criteria.customEndUtc == null ||
                !gameUtc.isAfter(criteria.customEndUtc!.toUtc())),
    };
  }
}
