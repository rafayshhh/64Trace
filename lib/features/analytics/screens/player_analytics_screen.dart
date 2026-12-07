import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routing/app_router.dart';
import '../../../app/theme/app_tokens.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../data/models/chess_game.dart';
import '../../../data/models/game_result.dart';
import '../../imports/import_controller.dart';
import '../controllers/player_analytics_controller.dart';
import '../models/analytics_filter.dart';
import '../models/analytics_report.dart';

class PlayerAnalyticsScreen extends ConsumerWidget {
  const PlayerAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final filter = ref.watch(analyticsFilterProvider);
    final report = ref.watch(playerAnalyticsReportProvider);
    final allGames = ref.watch(gamesListProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.overview),
        ),
        title: const Text('Player Analytics'),
        actions: [
          if (filter.hasActiveFilters)
            TextButton(
              onPressed: () =>
                  ref.read(analyticsFilterProvider.notifier).state =
                      const AnalyticsFilter(),
              child: const Text('Reset Filters'),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          _SourceHeader(sourceLabel: report.sourceLabel, filter: filter),
          const SizedBox(height: AppSpacing.md),
          _FilterBar(
            filter: filter,
            onChanged: (next) =>
                ref.read(analyticsFilterProvider.notifier).state = next,
          ),
          const SizedBox(height: AppSpacing.xl),
          if (report.isEmpty)
            AppCard(
              child: EmptyStateView(
                icon: Icons.analytics_outlined,
                title: 'No Matching Games',
                description: allGames.isEmpty
                    ? 'Import games from Chess.com or Lichess to unlock player analytics, opening breakdowns, and rating trends.'
                    : 'No games match the current analytics filters. Try broadening the platform, date range, or opening filter.',
                action: allGames.isEmpty
                    ? FilledButton(
                        onPressed: () => context.go(AppRoutes.games),
                        child: const Text('Go to Games'),
                      )
                    : OutlinedButton(
                        onPressed: () =>
                            ref.read(analyticsFilterProvider.notifier).state =
                                const AnalyticsFilter(),
                        child: const Text('Reset Filters'),
                      ),
              ),
            )
          else ...[
            _OverallSection(overall: report.overall),
            const SizedBox(height: AppSpacing.xl),
            _HabitsSection(habits: report.habits),
            const SizedBox(height: AppSpacing.xl),
            Text(
              'Rating Intelligence (Strictly Separated)',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'Chess.com and Lichess use independent rating pools and are never merged.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 860;
                final cc = _RatingPlatformCard(intel: report.chessComRating);
                final li = _RatingPlatformCard(intel: report.lichessRating);
                if (wide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: cc),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(child: li),
                    ],
                  );
                }
                return Column(
                  children: [
                    cc,
                    const SizedBox(height: AppSpacing.md),
                    li,
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Color Performance', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 760;
                final wCard = _ColorStatsCard(stats: report.whiteStats);
                final bCard = _ColorStatsCard(stats: report.blackStats);
                if (wide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: wCard),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(child: bCard),
                    ],
                  );
                }
                return Column(
                  children: [
                    wCard,
                    const SizedBox(height: AppSpacing.md),
                    bCard,
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.xl),
            _TimeControlsSection(items: report.timeControlStats),
            const SizedBox(height: AppSpacing.xl),
            _OpeningsSection(openings: report.openings, allGames: allGames),
            const SizedBox(height: AppSpacing.xl),
            _GameQualitySection(quality: report.gameQuality),
            const SizedBox(height: AppSpacing.xl),
            _WeaknessesSection(weaknesses: report.weaknesses),
          ],
        ],
      ),
    );
  }
}

class _SourceHeader extends StatelessWidget {
  const _SourceHeader({required this.sourceLabel, required this.filter});

  final String sourceLabel;
  final AnalyticsFilter filter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.sm,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Performance Overview', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 4),
            Text(
              'Source: $sourceLabel · Period: ${filter.dateRange.displayName}',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        Chip(
          avatar: const Icon(Icons.storage_rounded, size: 16),
          label: Text(sourceLabel),
        ),
      ],
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.filter, required this.onChanged});

  final AnalyticsFilter filter;
  final ValueChanged<AnalyticsFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: AnalyticsPlatformScope.values.map((scope) {
              return ChoiceChip(
                label: Text(scope.displayName),
                selected: filter.platformScope == scope,
                onSelected: (_) =>
                    onChanged(filter.copyWith(platformScope: scope)),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: [
              SizedBox(
                width: 175,
                child: DropdownButtonFormField<AnalyticsDateRange>(
                  initialValue: filter.dateRange,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Date Range'),
                  items: AnalyticsDateRange.values
                      .map(
                        (d) => DropdownMenuItem(
                          value: d,
                          child: Text(d.displayName),
                        ),
                      )
                      .toList(),
                  onChanged: (d) {
                    if (d != null) onChanged(filter.copyWith(dateRange: d));
                  },
                ),
              ),
              SizedBox(
                width: 175,
                child: DropdownButtonFormField<TimeControlCategory?>(
                  initialValue: filter.timeControl,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Time Control'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All')),
                    ...TimeControlCategory.values.map(
                      (t) => DropdownMenuItem(
                        value: t,
                        child: Text(t.displayName),
                      ),
                    ),
                  ],
                  onChanged: (t) => onChanged(
                    t == null
                        ? filter.copyWith(clearTimeControl: true)
                        : filter.copyWith(timeControl: t),
                  ),
                ),
              ),
              SizedBox(
                width: 150,
                child: DropdownButtonFormField<PlayerColor?>(
                  initialValue: filter.color,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Color'),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('Both')),
                    DropdownMenuItem(
                      value: PlayerColor.white,
                      child: Text('White'),
                    ),
                    DropdownMenuItem(
                      value: PlayerColor.black,
                      child: Text('Black'),
                    ),
                  ],
                  onChanged: (c) => onChanged(
                    c == null
                        ? filter.copyWith(clearColor: true)
                        : filter.copyWith(color: c),
                  ),
                ),
              ),
              SizedBox(
                width: 160,
                child: DropdownButtonFormField<AnalyticsRatedFilter>(
                  initialValue: filter.ratedFilter,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: AnalyticsRatedFilter.values
                      .map(
                        (r) => DropdownMenuItem(
                          value: r,
                          child: Text(r.displayName),
                        ),
                      )
                      .toList(),
                  onChanged: (r) {
                    if (r != null) onChanged(filter.copyWith(ratedFilter: r));
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OverallSection extends StatelessWidget {
  const _OverallSection({required this.overall});

  final OverallPerformanceStats overall;

  @override
  Widget build(BuildContext context) {
    final winPct = '${(overall.winRate * 100).toStringAsFixed(1)}%';
    final items = [
      ('Total Games', '${overall.totalGames}', AppColors.info),
      ('Wins', '${overall.wins}', AppColors.success),
      ('Losses', '${overall.losses}', AppColors.error),
      ('Draws', '${overall.draws}', AppColors.textSecondary),
      ('Win Rate', winPct, AppColors.accent),
      (
        'Games / Week',
        overall.avgGamesPerWeek.toStringAsFixed(1),
        AppColors.info,
      ),
      ('Current Streak', '${overall.currentStreakDays}d', AppColors.accent),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: items.map((e) {
            return SizedBox(
              width: 160,
              child: AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.$1,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      e.$2,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: e.$3,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _HabitsSection extends StatelessWidget {
  const _HabitsSection({required this.habits});

  final PlayingHabitsStats habits;

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weekdayStr = habits.mostActiveWeekday != null
        ? _weekdays[habits.mostActiveWeekday! - 1]
        : '—';
    final hourStr = habits.mostActiveHourLocal != null
        ? '${habits.mostActiveHourLocal!.toString().padLeft(2, '0')}:00'
        : '—';
    final avgMovesStr = habits.avgMoveCount != null
        ? '${habits.avgMoveCount!.toStringAsFixed(1)} moves'
        : 'Requires analysis';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Playing Habits', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xl,
            runSpacing: AppSpacing.sm,
            children: [
              _HabitKV(
                'Most Played',
                habits.mostPlayedTimeControl?.displayName ?? '—',
              ),
              _HabitKV('Most Active Day', weekdayStr),
              _HabitKV('Most Active Hour', hourStr),
              _HabitKV('Avg Game Length', avgMovesStr),
              _HabitKV(
                'Rated vs Casual',
                '${habits.ratedCount} rated · ${habits.casualCount} casual',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HabitKV extends StatelessWidget {
  const _HabitKV(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _RatingPlatformCard extends StatelessWidget {
  const _RatingPlatformCard({required this.intel});

  final PlatformRatingIntelligence intel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final snap = intel.snapshotRatings;
    final trendLabel = switch (intel.trendDirection) {
      RatingTrendDirection.up => 'Trending Up',
      RatingTrendDirection.down => 'Trending Down',
      RatingTrendDirection.stable => 'Stable',
      RatingTrendDirection.insufficientData => 'Insufficient History',
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                intel.platform.displayName,
                style: theme.textTheme.titleLarge,
              ),
              const Spacer(),
              if (intel.accountUsername != null)
                Text(
                  '@${intel.accountUsername}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.accent,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (snap != null && snap.hasAny)
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: 4,
              children: [
                if (snap.bullet != null) Text('Bullet: ${snap.bullet}'),
                if (snap.blitz != null) Text('Blitz: ${snap.blitz}'),
                if (snap.rapid != null) Text('Rapid: ${snap.rapid}'),
                if (snap.classical != null)
                  Text('Classical: ${snap.classical}'),
              ],
            )
          else
            Text(
              'No account snapshot saved.',
              style: theme.textTheme.bodySmall,
            ),
          const SizedBox(height: AppSpacing.md),
          if (!intel.hasGameHistory)
            Text(
              'No game-by-game rating history in this filter range.',
              style: theme.textTheme.bodySmall,
            )
          else ...[
            Wrap(
              spacing: AppSpacing.lg,
              runSpacing: 4,
              children: [
                _HabitKV('Peak', '${intel.highestRating}'),
                _HabitKV('Lowest', '${intel.lowestRating}'),
                _HabitKV(
                  'Change',
                  intel.periodDelta != null
                      ? '${intel.periodDelta! >= 0 ? '+' : ''}${intel.periodDelta}'
                      : '—',
                ),
                _HabitKV(
                  'Volatility',
                  intel.volatilityStdDev != null
                      ? '±${intel.volatilityStdDev!.toStringAsFixed(1)}'
                      : '—',
                ),
                _HabitKV('Trend', trendLabel),
              ],
            ),
            if (intel.points.length >= 2) ...[
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                height: 140,
                child: LineChart(
                  LineChartData(
                    gridData: const FlGridData(
                      show: true,
                      drawVerticalLine: false,
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: const FlTitlesData(
                      topTitles: AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        isCurved: false,
                        color: AppColors.accent,
                        barWidth: 2,
                        dotData: FlDotData(show: intel.points.length <= 25),
                        spots: [
                          for (var i = 0; i < intel.points.length; i++)
                            FlSpot(
                              i.toDouble(),
                              intel.points[i].rating.toDouble(),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _ColorStatsCard extends StatelessWidget {
  const _ColorStatsCard({required this.stats});

  final ColorPerformanceStats stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = stats.color == PlayerColor.white ? 'As White' : 'As Black';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label (${stats.totalGames} games)',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Win: ${(stats.winRate * 100).toStringAsFixed(1)}% · '
            'Loss: ${(stats.lossRate * 100).toStringAsFixed(1)}% · '
            'Draw: ${(stats.drawRate * 100).toStringAsFixed(1)}%',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: 4,
            children: [
              _HabitKV(
                'Avg Opp Rating',
                stats.avgOpponentRating?.round().toString() ?? '—',
              ),
              _HabitKV(
                'Accuracy (${stats.analyzedGamesCount} analyzed)',
                stats.avgAccuracy != null
                    ? '${stats.avgAccuracy!.toStringAsFixed(1)}%'
                    : '—',
              ),
            ],
          ),
          if (stats.topOpenings.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Top openings: ${stats.topOpenings.join(', ')}',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _TimeControlsSection extends StatelessWidget {
  const _TimeControlsSection({required this.items});

  final List<TimeControlStats> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Time-Control Breakdown', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.md),
        ...items.map((tc) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.lg,
                runSpacing: AppSpacing.xs,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${tc.category.displayName} (${tc.gamesCount})',
                        style: theme.textTheme.titleMedium,
                      ),
                      if (tc.isLowSample) ...[
                        const SizedBox(width: 8),
                        const Text(
                          'Low sample',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.warning,
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text('Win ${(tc.winRate * 100).toStringAsFixed(1)}%'),
                  if (tc.avgOpponentRating != null)
                    Text('Avg Opp ${tc.avgOpponentRating!.round()}'),
                  if (tc.avgAccuracy != null)
                    Text(
                      'Acc ${tc.avgAccuracy!.toStringAsFixed(1)}% (${tc.analyzedCount})',
                    ),
                  if (tc.blundersPerGame != null)
                    Text(
                      'Blunders/g ${tc.blundersPerGame!.toStringAsFixed(2)}',
                    ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _OpeningsSection extends StatelessWidget {
  const _OpeningsSection({required this.openings, required this.allGames});

  final List<OpeningStats> openings;
  final List<ChessGame> allGames;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final top = openings.take(10).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Opening Performance (${openings.length})',
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          'Tap any opening to inspect its games.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.md),
        ...top.map((op) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              onTap: () => _showOpeningGames(context, op),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          op.eco != null
                              ? '${op.eco} · ${op.normalizedName}'
                              : op.normalizedName,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${op.gamesCount} games · ${op.wins}W / ${op.losses}L / ${op.draws}D'
                          '${op.isLowSample ? ' · Low sample' : ''}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${(op.winRate * 100).round()}%',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.accent,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  void _showOpeningGames(BuildContext context, OpeningStats op) {
    final matched = allGames
        .where((g) => op.gameIds.contains(g.id))
        .take(25)
        .toList();
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(op.normalizedName, style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          ...matched.map(
            (g) => ListTile(
              title: Text('${g.white.username} vs ${g.black.username}'),
              subtitle: Text(
                '${g.platform.displayName} · ${g.result.pgnNotation}',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.of(ctx).pop();
                context.push(AppRoutes.analyzerFor(g.id), extra: g);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _GameQualitySection extends StatelessWidget {
  const _GameQualitySection({required this.quality});

  final GameQualityStats quality;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Game Quality (${quality.analyzedGamesCount} analyzed)',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'Local proprietary Stockfish-derived accuracy; not comparable to official Chess.com or Lichess ratings.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          if (quality.analyzedGamesCount == 0)
            Text(
              'No analyzed games match the current filter.',
              style: theme.textTheme.bodyMedium,
            )
          else
            Wrap(
              spacing: AppSpacing.xl,
              runSpacing: AppSpacing.sm,
              children: [
                _HabitKV(
                  'Avg White Acc',
                  quality.avgWhiteAccuracy != null
                      ? '${quality.avgWhiteAccuracy!.toStringAsFixed(1)}%'
                      : '—',
                ),
                _HabitKV(
                  'Avg Black Acc',
                  quality.avgBlackAccuracy != null
                      ? '${quality.avgBlackAccuracy!.toStringAsFixed(1)}%'
                      : '—',
                ),
                _HabitKV(
                  'Avg CPL',
                  quality.avgCpLoss != null
                      ? quality.avgCpLoss!.toStringAsFixed(1)
                      : '—',
                ),
                _HabitKV(
                  'Mistakes / Game',
                  quality.mistakePerGame?.toStringAsFixed(2) ?? '—',
                ),
                _HabitKV(
                  'Blunders / Game',
                  quality.blunderPerGame?.toStringAsFixed(2) ?? '—',
                ),
                _HabitKV(
                  'Missed Wins / Game',
                  quality.missedWinPerGame?.toStringAsFixed(2) ?? '—',
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _WeaknessesSection extends StatelessWidget {
  const _WeaknessesSection({required this.weaknesses});

  final List<WeaknessInsight> weaknesses;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Detected Weaknesses', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.md),
        if (weaknesses.isEmpty)
          AppCard(
            child: Text(
              'No recurring weaknesses met minimum sample thresholds yet.',
              style: theme.textTheme.bodyMedium,
            ),
          )
        else
          ...weaknesses.map((w) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            w.title,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        Chip(label: Text('${w.confidenceLabel} confidence')),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(w.summary, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 4),
                    Text(
                      '${w.supportingStats} · Suggested: ${w.suggestedPracticeArea}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
