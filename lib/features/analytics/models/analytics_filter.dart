import 'package:flutter/foundation.dart';

import '../../../data/models/game_result.dart';
import '../../../data/models/linked_account.dart';

enum AnalyticsPlatformScope {
  both,
  chessCom,
  lichess;

  String get displayName => switch (this) {
    AnalyticsPlatformScope.both => 'Both Platforms (Combined)',
    AnalyticsPlatformScope.chessCom => 'Chess.com Only',
    AnalyticsPlatformScope.lichess => 'Lichess Only',
  };

  ChessPlatform? get singlePlatform => switch (this) {
    AnalyticsPlatformScope.both => null,
    AnalyticsPlatformScope.chessCom => ChessPlatform.chessCom,
    AnalyticsPlatformScope.lichess => ChessPlatform.lichess,
  };
}

enum AnalyticsDateRange {
  allTime,
  lastYear,
  last6Months,
  last3Months,
  lastMonth;

  String get displayName => switch (this) {
    AnalyticsDateRange.allTime => 'All Time',
    AnalyticsDateRange.lastYear => 'Last Year',
    AnalyticsDateRange.last6Months => 'Last 6 Months',
    AnalyticsDateRange.last3Months => 'Last 3 Months',
    AnalyticsDateRange.lastMonth => 'Last Month',
  };

  DateTime? cutoffUtc(DateTime nowUtc) => switch (this) {
    AnalyticsDateRange.allTime => null,
    AnalyticsDateRange.lastYear => nowUtc.subtract(const Duration(days: 365)),
    AnalyticsDateRange.last6Months => nowUtc.subtract(
      const Duration(days: 180),
    ),
    AnalyticsDateRange.last3Months => nowUtc.subtract(const Duration(days: 90)),
    AnalyticsDateRange.lastMonth => nowUtc.subtract(const Duration(days: 30)),
  };
}

enum AnalyticsRatedFilter {
  all,
  ratedOnly,
  casualOnly;

  String get displayName => switch (this) {
    AnalyticsRatedFilter.all => 'All Games',
    AnalyticsRatedFilter.ratedOnly => 'Rated Only',
    AnalyticsRatedFilter.casualOnly => 'Casual Only',
  };
}

@immutable
class AnalyticsFilter {
  const AnalyticsFilter({
    this.platformScope = AnalyticsPlatformScope.both,
    this.dateRange = AnalyticsDateRange.allTime,
    this.timeControl,
    this.color,
    this.ratedFilter = AnalyticsRatedFilter.all,
    this.openingQuery,
    this.result,
  });

  final AnalyticsPlatformScope platformScope;
  final AnalyticsDateRange dateRange;
  final TimeControlCategory? timeControl;
  final PlayerColor? color;
  final AnalyticsRatedFilter ratedFilter;
  final String? openingQuery;
  final GameResult? result;

  bool get hasActiveFilters =>
      platformScope != AnalyticsPlatformScope.both ||
      dateRange != AnalyticsDateRange.allTime ||
      timeControl != null ||
      color != null ||
      ratedFilter != AnalyticsRatedFilter.all ||
      (openingQuery != null && openingQuery!.trim().isNotEmpty) ||
      result != null;

  AnalyticsFilter copyWith({
    AnalyticsPlatformScope? platformScope,
    AnalyticsDateRange? dateRange,
    TimeControlCategory? timeControl,
    bool clearTimeControl = false,
    PlayerColor? color,
    bool clearColor = false,
    AnalyticsRatedFilter? ratedFilter,
    String? openingQuery,
    bool clearOpeningQuery = false,
    GameResult? result,
    bool clearResult = false,
  }) {
    return AnalyticsFilter(
      platformScope: platformScope ?? this.platformScope,
      dateRange: dateRange ?? this.dateRange,
      timeControl: clearTimeControl ? null : (timeControl ?? this.timeControl),
      color: clearColor ? null : (color ?? this.color),
      ratedFilter: ratedFilter ?? this.ratedFilter,
      openingQuery: clearOpeningQuery
          ? null
          : (openingQuery ?? this.openingQuery),
      result: clearResult ? null : (result ?? this.result),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AnalyticsFilter &&
        other.platformScope == platformScope &&
        other.dateRange == dateRange &&
        other.timeControl == timeControl &&
        other.color == color &&
        other.ratedFilter == ratedFilter &&
        other.openingQuery == openingQuery &&
        other.result == result;
  }

  @override
  int get hashCode => Object.hash(
    platformScope,
    dateRange,
    timeControl,
    color,
    ratedFilter,
    openingQuery,
    result,
  );
}
