import 'dart:math' as math;

import '../models/training_enums.dart';
import '../models/training_position.dart';
import '../models/training_records.dart';
import 'mistake_library_service.dart';

/// Deterministic local spaced-review scheduler and mode-aware training queue builder.
class ReviewScheduler {
  const ReviewScheduler({this.libraryService = const MistakeLibraryService()});

  final MistakeLibraryService libraryService;

  static const double minEaseFactor = 1.3;
  static const double maxEaseFactor = 2.5;
  static const int maxIntervalDays = 90;

  /// Updates [previous] spaced review metadata for a new attempt with [outcome].
  PositionReviewRecord updateReviewRecord({
    PositionReviewRecord? previous,
    required TrainingPosition position,
    required TrainingOutcome outcome,
    required DateTime attemptedAtUtc,
  }) {
    final utcNow = attemptedAtUtc.toUtc();
    final prevStreak = previous?.consecutiveCorrect ?? 0;
    final prevAttempts = previous?.totalAttempts ?? 0;
    final prevIncorrect = previous?.totalIncorrect ?? 0;
    final prevInterval = previous?.intervalDays ?? 0;
    final prevEase = previous?.easeFactor ?? 2.0;

    switch (outcome) {
      case TrainingOutcome.incorrect:
        final nextEase = math.max(minEaseFactor, prevEase - 0.25);
        return PositionReviewRecord(
          positionId: position.positionId,
          gameId: position.gameId,
          consecutiveCorrect: 0,
          totalAttempts: prevAttempts + 1,
          totalIncorrect: prevIncorrect + 1,
          intervalDays: 0,
          easeFactor: nextEase,
          nextReviewAtUtc: utcNow.add(const Duration(hours: 4)),
          lastReviewedAtUtc: utcNow,
          lastOutcome: outcome,
        );

      case TrainingOutcome.acceptableAlternative:
        final nextStreak = math.max(1, prevStreak);
        final nextInterval = prevInterval <= 0
            ? 1
            : (prevInterval * 1.2).round().clamp(1, maxIntervalDays);
        return PositionReviewRecord(
          positionId: position.positionId,
          gameId: position.gameId,
          consecutiveCorrect: nextStreak,
          totalAttempts: prevAttempts + 1,
          totalIncorrect: prevIncorrect,
          intervalDays: nextInterval,
          easeFactor: prevEase.clamp(minEaseFactor, maxEaseFactor),
          nextReviewAtUtc: utcNow.add(Duration(days: nextInterval)),
          lastReviewedAtUtc: utcNow,
          lastOutcome: outcome,
        );

      case TrainingOutcome.correct:
        final nextStreak = prevStreak + 1;
        final nextEase = math.min(maxEaseFactor, prevEase + 0.1);
        final int nextInterval;
        if (nextStreak == 1) {
          nextInterval = 1;
        } else if (nextStreak == 2) {
          nextInterval = 3;
        } else {
          nextInterval = (math.max(1, prevInterval) * nextEase).round().clamp(
            3,
            maxIntervalDays,
          );
        }
        return PositionReviewRecord(
          positionId: position.positionId,
          gameId: position.gameId,
          consecutiveCorrect: nextStreak,
          totalAttempts: prevAttempts + 1,
          totalIncorrect: prevIncorrect,
          intervalDays: nextInterval,
          easeFactor: nextEase,
          nextReviewAtUtc: utcNow.add(Duration(days: nextInterval)),
          lastReviewedAtUtc: utcNow,
          lastOutcome: outcome,
        );
    }
  }

  /// Filters [allPositions] according to [mode] and optional [customFilter].
  List<TrainingPosition> filterForMode({
    required List<TrainingPosition> allPositions,
    required TrainingMode mode,
    MistakeFilterCriteria? customFilter,
    DateTime? nowUtc,
  }) {
    final base = switch (mode) {
      TrainingMode.mistakeReview =>
        allPositions.where((p) => p.isCoreMistake).toList(),
      TrainingMode.missedOpportunities =>
        allPositions.where((p) => p.isMissedOpportunity).toList(),
      TrainingMode.mixedPractice => List<TrainingPosition>.of(allPositions),
      TrainingMode.openingReview =>
        allPositions.where((p) => p.isOpeningPhase).toList(),
      TrainingMode.customReview => libraryService.filterAndSort(
        allPositions,
        customFilter ?? const MistakeFilterCriteria(),
        nowUtc: nowUtc,
      ),
    };
    return base;
  }

  /// Selects an ordered queue of up to [limit] positions for [mode].
  ///
  /// Prioritizes due positions (previously missed first), then unseen positions
  /// (by severity & recency). When [ignoreSchedule] is true ("Practice Now"),
  /// future-scheduled positions are included after due and unseen positions.
  List<TrainingPosition> selectPositions({
    required List<TrainingPosition> allPositions,
    required TrainingMode mode,
    required Map<String, PositionReviewRecord> reviewByPositionId,
    int limit = 10,
    bool ignoreSchedule = false,
    MistakeFilterCriteria? customFilter,
    DateTime? nowUtc,
  }) {
    if (limit <= 0) return const [];
    final utcNow = (nowUtc ?? DateTime.now()).toUtc();
    final eligible = filterForMode(
      allPositions: allPositions,
      mode: mode,
      customFilter: customFilter,
      nowUtc: utcNow,
    );
    if (eligible.isEmpty) return const [];

    final dueSeen = <TrainingPosition>[];
    final unseen = <TrainingPosition>[];
    final scheduledLater = <TrainingPosition>[];

    for (final pos in eligible) {
      final review = reviewByPositionId[pos.positionId];
      if (review == null) {
        unseen.add(pos);
      } else if (review.isDueAt(utcNow)) {
        dueSeen.add(pos);
      } else {
        scheduledLater.add(pos);
      }
    }

    dueSeen.sort((a, b) {
      final ra = reviewByPositionId[a.positionId]!;
      final rb = reviewByPositionId[b.positionId]!;
      // Failed / repeatedly missed positions first.
      final aFailedLast = ra.lastOutcome == TrainingOutcome.incorrect ? 1 : 0;
      final bFailedLast = rb.lastOutcome == TrainingOutcome.incorrect ? 1 : 0;
      if (aFailedLast != bFailedLast) {
        return bFailedLast.compareTo(aFailedLast);
      }
      final incorrectCmp = rb.totalIncorrect.compareTo(ra.totalIncorrect);
      if (incorrectCmp != 0) return incorrectCmp;
      final dueCmp = ra.nextReviewAtUtc.compareTo(rb.nextReviewAtUtc);
      if (dueCmp != 0) return dueCmp;
      return b.severityScore.compareTo(a.severityScore);
    });

    unseen.sort((a, b) {
      final sevCmp = b.severityScore.compareTo(a.severityScore);
      if (sevCmp != 0) return sevCmp;
      return b.gameTimestampUtc.compareTo(a.gameTimestampUtc);
    });

    scheduledLater.sort((a, b) {
      final ra = reviewByPositionId[a.positionId]!;
      final rb = reviewByPositionId[b.positionId]!;
      final dueCmp = ra.nextReviewAtUtc.compareTo(rb.nextReviewAtUtc);
      if (dueCmp != 0) return dueCmp;
      return b.severityScore.compareTo(a.severityScore);
    });

    final ordered = <TrainingPosition>[...dueSeen, ...unseen];
    if (ignoreSchedule) {
      ordered.addAll(scheduledLater);
    }

    return ordered.take(limit).toList(growable: false);
  }
}
