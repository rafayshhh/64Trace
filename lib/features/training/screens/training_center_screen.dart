import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routing/app_router.dart';
import '../../../app/theme/app_tokens.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../data/models/game_result.dart';
import '../../analysis/models/move_classification.dart';
import '../controllers/training_controllers.dart';
import '../models/training_enums.dart';
import '../models/training_position.dart';
import '../services/mistake_library_service.dart';

class TrainingCenterScreen extends ConsumerWidget {
  const TrainingCenterScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final metrics = ref.watch(trainingDashboardMetricsProvider);
    final positions = ref.watch(trainingPositionsProvider);
    final prefs = ref.watch(trainingPreferencesProvider);
    final scheduler = ref.watch(reviewSchedulerProvider);
    final reviews = ref.watch(trainingReviewMapProvider);

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runSpacing: AppSpacing.md,
            spacing: AppSpacing.md,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Review & Training Center',
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Practice critical positions extracted directly from your analyzed games.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => context.go(AppRoutes.trainingMistakes),
                    icon: const Icon(Icons.menu_book_outlined, size: 18),
                    label: Text('Mistake Library (${positions.length})'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => context.go(AppRoutes.trainingProgress),
                    icon: const Icon(Icons.insights_outlined, size: 18),
                    label: const Text('Progress'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          if (!metrics.hasAnalyzedData)
            AppCard(
              child: EmptyStateView(
                icon: Icons.school_outlined,
                title: metrics.totalImportedGames == 0
                    ? 'No Games Imported Yet'
                    : 'No Analyzed Games Yet',
                description: metrics.totalImportedGames == 0
                    ? 'Import games from Chess.com or Lichess, then run Stockfish analysis to unlock personalized positions and mistake review.'
                    : 'You have ${metrics.totalImportedGames} imported game(s), but none have completed Stockfish analysis yet. Open any game and run analysis to generate training positions.',
                action: FilledButton.icon(
                  onPressed: () => context.go(AppRoutes.games),
                  icon: const Icon(Icons.history_rounded, size: 18),
                  label: const Text('Go to Games'),
                ),
              ),
            )
          else ...[
            _StatsOverviewSection(metrics: metrics),
            const SizedBox(height: AppSpacing.lg),
            _PreferencesBar(prefs: prefs),
            const SizedBox(height: AppSpacing.xl),
            Text('Training Modes', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            if (positions.isEmpty)
              AppCard(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    'All ${metrics.totalPositionsReviewed} analyzed moves in your archive were solid (${metrics.analyzedGamesCount} game(s) checked). No inaccuracies, mistakes, or blunders are queued for review.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final cardWidth = constraints.maxWidth >= 900
                      ? (constraints.maxWidth - AppSpacing.md * 2) / 3
                      : (constraints.maxWidth >= 600
                            ? (constraints.maxWidth - AppSpacing.md) / 2
                            : constraints.maxWidth);
                  return Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.md,
                    children: TrainingMode.values.map((mode) {
                      final totalModeMatches = scheduler
                          .filterForMode(allPositions: positions, mode: mode)
                          .length;
                      final scheduledQueue = mode == TrainingMode.customReview
                          ? positions.take(prefs.sessionLength).toList()
                          : scheduler.selectPositions(
                              allPositions: positions,
                              mode: mode,
                              reviewByPositionId: reviews,
                              limit: prefs.sessionLength,
                              ignoreSchedule: prefs.ignoreScheduleForPractice,
                            );

                      return SizedBox(
                        width: cardWidth,
                        child: _TrainingModeCard(
                          mode: mode,
                          availableCount: mode == TrainingMode.customReview
                              ? positions.length
                              : totalModeMatches,
                          readyCount: scheduledQueue.length,
                          onStart: () => _handleStartMode(
                            context,
                            ref,
                            mode: mode,
                            positions: positions,
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              'Recurring Improvement Opportunities',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Patterns are shown only when supported by at least 2 verified positions across your analyzed games.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            if (metrics.opportunities.isEmpty)
              AppCard(
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        'Not enough recurring error patterns detected yet across ${metrics.analyzedGamesCount} analyzed game(s). Analyze more games to surface verified focus areas.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              )
            else
              Column(
                children: metrics.opportunities.map((opp) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: _OpportunityCard(
                      opportunity: opp,
                      onTrain: () {
                        ref
                            .read(trainingSessionControllerProvider.notifier)
                            .startSession(
                              mode: opp.recommendedMode,
                              ignoreSchedule: true,
                            );
                        context.go(AppRoutes.trainingSession);
                      },
                    ),
                  );
                }).toList(),
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _handleStartMode(
    BuildContext context,
    WidgetRef ref, {
    required TrainingMode mode,
    required List<TrainingPosition> positions,
  }) async {
    if (mode != TrainingMode.customReview) {
      ref
          .read(trainingSessionControllerProvider.notifier)
          .startSession(mode: mode);
      context.go(AppRoutes.trainingSession);
      return;
    }

    final filter = await _showCustomReviewDialog(context, ref, positions);
    if (filter == null || !context.mounted) return;
    ref
        .read(trainingSessionControllerProvider.notifier)
        .startSession(
          mode: TrainingMode.customReview,
          customFilter: filter,
          ignoreSchedule: true,
        );
    context.go(AppRoutes.trainingSession);
  }

  Future<MistakeFilterCriteria?> _showCustomReviewDialog(
    BuildContext context,
    WidgetRef ref,
    List<TrainingPosition> positions,
  ) {
    final library = ref.read(mistakeLibraryServiceProvider);
    final openings = library.extractAvailableOpenings(positions);
    var selectedClasses = <MoveClassification>{
      MoveClassification.blunder,
      MoveClassification.mistake,
      MoveClassification.missedWin,
    };
    GameResult? selectedResult;
    String? selectedOpening;
    var selectedPeriod = TimeFilterPeriod.all;

    return showDialog<MistakeFilterCriteria>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final previewCount = library
              .filterAndSort(
                positions,
                MistakeFilterCriteria(
                  classifications: selectedClasses,
                  result: selectedResult,
                  openingQuery: selectedOpening,
                  timePeriod: selectedPeriod,
                ),
              )
              .length;

          return AlertDialog(
            title: const Text('Custom Review Session'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Classifications',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children:
                        [
                          MoveClassification.blunder,
                          MoveClassification.mistake,
                          MoveClassification.inaccuracy,
                          MoveClassification.missedWin,
                        ].map((c) {
                          final active = selectedClasses.contains(c);
                          return FilterChip(
                            label: Text(c.displayName),
                            selected: active,
                            onSelected: (val) {
                              setState(() {
                                if (val) {
                                  selectedClasses = {...selectedClasses, c};
                                } else {
                                  selectedClasses = {...selectedClasses}
                                    ..remove(c);
                                }
                              });
                            },
                          );
                        }).toList(),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<GameResult?>(
                    initialValue: selectedResult,
                    decoration: const InputDecoration(labelText: 'Game Result'),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('Any Result')),
                      DropdownMenuItem(
                        value: GameResult.whiteWin,
                        child: Text('White Win (1-0)'),
                      ),
                      DropdownMenuItem(
                        value: GameResult.blackWin,
                        child: Text('Black Win (0-1)'),
                      ),
                      DropdownMenuItem(
                        value: GameResult.draw,
                        child: Text('Draw (1/2-1/2)'),
                      ),
                    ],
                    onChanged: (v) => setState(() => selectedResult = v),
                  ),
                  if (openings.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      initialValue: selectedOpening,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Opening'),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('All Openings'),
                        ),
                        ...openings.map(
                          (o) => DropdownMenuItem(
                            value: o,
                            child: Text(o, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ],
                      onChanged: (v) => setState(() => selectedOpening = v),
                    ),
                  ],
                  const SizedBox(height: 12),
                  DropdownButtonFormField<TimeFilterPeriod>(
                    initialValue: selectedPeriod,
                    decoration: const InputDecoration(labelText: 'Time Period'),
                    items: TimeFilterPeriod.values
                        .where((p) => p != TimeFilterPeriod.custom)
                        .map(
                          (p) => DropdownMenuItem(
                            value: p,
                            child: Text(p.displayName),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => selectedPeriod = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '$previewCount matching position(s) available',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: previewCount == 0
                    ? null
                    : () => Navigator.of(ctx).pop(
                        MistakeFilterCriteria(
                          classifications: selectedClasses,
                          result: selectedResult,
                          openingQuery: selectedOpening,
                          timePeriod: selectedPeriod,
                        ),
                      ),
                child: const Text('Start Session'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StatsOverviewSection extends StatelessWidget {
  const _StatsOverviewSection({required this.metrics});

  final TrainingDashboardMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final solvePct = metrics.practiceSolveRate != null
        ? '${(metrics.practiceSolveRate! * 100).round()}%'
        : '—';

    final items = [
      (
        label: 'Analyzed Games',
        value: '${metrics.analyzedGamesCount}',
        color: AppColors.accent,
      ),
      (
        label: 'Positions Reviewed',
        value: '${metrics.totalPositionsReviewed}',
        color: AppColors.info,
      ),
      (
        label: 'Blunders',
        value: '${metrics.blundersCount}',
        color: AppColors.error,
      ),
      (
        label: 'Mistakes',
        value: '${metrics.mistakesCount}',
        color: const Color(0xFFF97316),
      ),
      (
        label: 'Inaccuracies',
        value: '${metrics.inaccuraciesCount}',
        color: AppColors.warning,
      ),
      (
        label: 'Missed Wins',
        value: '${metrics.missedWinsCount}',
        color: AppColors.info,
      ),
      (
        label: 'Due / Eligible',
        value:
            '${metrics.duePositionsCount} / ${metrics.eligibleTrainingPositionsCount}',
        color: AppColors.accent,
      ),
      (
        label: 'Sessions Done',
        value: '${metrics.completedSessionsCount} ($solvePct)',
        color: AppColors.success,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 900
            ? 4
            : (constraints.maxWidth >= 560 ? 2 : 2);
        final cardWidth =
            (constraints.maxWidth - AppSpacing.md * (cols - 1)) / cols;
        return Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: items.map((stat) {
            return SizedBox(
              width: cardWidth,
              child: AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stat.label,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      stat.value,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: stat.color,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _PreferencesBar extends ConsumerWidget {
  const _PreferencesBar({required this.prefs});

  final dynamic prefs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(trainingSessionControllerProvider.notifier);
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.lg,
        runSpacing: AppSpacing.sm,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Session length:',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
              const SizedBox(width: AppSpacing.sm),
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 5, label: Text('5')),
                  ButtonSegment(value: 10, label: Text('10')),
                  ButtonSegment(value: 15, label: Text('15')),
                ],
                selected: {
                  [5, 10, 15].contains(prefs.sessionLength)
                      ? prefs.sessionLength as int
                      : 10,
                },
                onSelectionChanged: (val) => ctrl.updatePreferences(
                  prefs.copyWith(sessionLength: val.first),
                ),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Switch(
                value: prefs.ignoreScheduleForPractice as bool,
                onChanged: (val) => ctrl.updatePreferences(
                  prefs.copyWith(ignoreScheduleForPractice: val),
                ),
              ),
              const SizedBox(width: 4),
              const Flexible(
                child: Text('Practice Now (include scheduled positions)'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrainingModeCard extends StatelessWidget {
  const _TrainingModeCard({
    required this.mode,
    required this.availableCount,
    required this.readyCount,
    required this.onStart,
  });

  final TrainingMode mode;
  final int availableCount;
  final int readyCount;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = availableCount > 0;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_iconForMode(mode), color: AppColors.accent, size: 22),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  mode.displayName,
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(mode.description, style: theme.textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  enabled
                      ? (mode == TrainingMode.customReview
                            ? '$availableCount total available'
                            : '$readyCount queued · $availableCount total')
                      : 'No positions available yet',
                  style: theme.textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              FilledButton(
                onPressed: enabled ? onStart : null,
                child: Text(
                  mode == TrainingMode.customReview ? 'Configure' : 'Train',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static IconData _iconForMode(TrainingMode mode) => switch (mode) {
    TrainingMode.mistakeReview => Icons.error_outline_rounded,
    TrainingMode.missedOpportunities => Icons.flash_on_rounded,
    TrainingMode.mixedPractice => Icons.shuffle_rounded,
    TrainingMode.openingReview => Icons.flag_outlined,
    TrainingMode.customReview => Icons.tune_rounded,
  };
}

class _OpportunityCard extends StatelessWidget {
  const _OpportunityCard({required this.opportunity, required this.onTrain});

  final ImprovementOpportunity opportunity;
  final VoidCallback onTrain;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 520;
          final headerRow = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.accentSubtle,
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                ),
                child: const Icon(
                  Icons.trending_up_rounded,
                  color: AppColors.accent,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${opportunity.category.title} (${opportunity.occurrenceCount})',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      opportunity.summary,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              if (!isCompact) ...[
                const SizedBox(width: AppSpacing.md),
                OutlinedButton(
                  onPressed: onTrain,
                  child: Text(
                    'Practice ${opportunity.recommendedMode.displayName}',
                  ),
                ),
              ],
            ],
          );

          if (!isCompact) return headerRow;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              headerRow,
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                onPressed: onTrain,
                child: Text(
                  'Practice ${opportunity.recommendedMode.displayName}',
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
