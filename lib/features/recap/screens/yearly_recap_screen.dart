import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routing/app_router.dart';
import '../../../app/theme/app_tokens.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../data/models/chess_game.dart';
import '../../imports/import_controller.dart';
import '../controllers/yearly_recap_controller.dart';
import '../models/yearly_recap.dart';
import '../services/yearly_recap_service.dart';
import '../widgets/recap_share_cards.dart';
import '../widgets/yearly_contribution_heatmap.dart';

class YearlyRecapScreen extends ConsumerStatefulWidget {
  const YearlyRecapScreen({super.key});

  @override
  ConsumerState<YearlyRecapScreen> createState() => _YearlyRecapScreenState();
}

class _YearlyRecapScreenState extends ConsumerState<YearlyRecapScreen> {
  bool _storyMode = false;
  int _storyIndex = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedYear = ref.watch(selectedRecapYearProvider);
    final report = ref.watch(yearlyRecapReportProvider(selectedYear));
    final compareYear = ref.watch(recapComparisonYearProvider);
    final comparison = ref.watch(yearComparisonProvider);
    final allGames = ref.watch(gamesListProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (_storyMode) {
              setState(() => _storyMode = false);
            } else if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.overview);
            }
          },
        ),
        title: Text('${report.year} Chess Recap'),
        actions: [
          if (!report.isEmpty)
            TextButton.icon(
              onPressed: () => setState(() {
                _storyMode = !_storyMode;
                _storyIndex = 0;
              }),
              icon: Icon(
                _storyMode
                    ? Icons.grid_view_rounded
                    : Icons.auto_stories_rounded,
                size: 18,
              ),
              label: Text(_storyMode ? 'Full View' : 'Story Mode'),
            ),
        ],
      ),
      body: _storyMode && !report.isEmpty
          ? _StoryPresenter(
              report: report,
              index: _storyIndex,
              onIndexChanged: (i) => setState(() => _storyIndex = i),
              onExit: () => setState(() => _storyMode = false),
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.sm,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DropdownButton<int>(
                          value: report.availableYears.contains(selectedYear)
                              ? selectedYear
                              : report.availableYears.first,
                          dropdownColor: AppColors.bgElevated,
                          items: report.availableYears
                              .map(
                                (y) => DropdownMenuItem(
                                  value: y,
                                  child: Text('$y'),
                                ),
                              )
                              .toList(),
                          onChanged: (y) {
                            if (y != null) {
                              ref
                                      .read(selectedRecapYearProvider.notifier)
                                      .state =
                                  y;
                            }
                          },
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        if (report.isIncompleteYear)
                          const Chip(label: Text('In Progress')),
                      ],
                    ),
                    if (report.availableYears.length >= 2)
                      SizedBox(
                        width: 190,
                        child: DropdownButtonFormField<int?>(
                          initialValue: compareYear == selectedYear
                              ? null
                              : compareYear,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Compare With',
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text('No Comparison'),
                            ),
                            ...report.availableYears
                                .where((y) => y != selectedYear)
                                .map(
                                  (y) => DropdownMenuItem(
                                    value: y,
                                    child: Text('$y'),
                                  ),
                                ),
                          ],
                          onChanged: (y) =>
                              ref
                                      .read(
                                        recapComparisonYearProvider.notifier,
                                      )
                                      .state =
                                  y,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                if (report.isEmpty)
                  AppCard(
                    child: EmptyStateView(
                      icon: Icons.auto_awesome_outlined,
                      title: 'No Games in ${report.year}',
                      description:
                          'Import games played in ${report.year} from Chess.com or Lichess to generate your yearly recap.',
                      action: FilledButton(
                        onPressed: () => context.go(AppRoutes.games),
                        child: const Text('Go to Games'),
                      ),
                    ),
                  )
                else ...[
                  // Opening Overview Card
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          report.headline,
                          style: theme.textTheme.headlineMedium,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          '${report.totalGames} games (${report.chessComGames} Chess.com · ${report.lichessGames} Lichess) · '
                          '${report.totalPlayingDays} playing days',
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Wrap(
                          spacing: AppSpacing.lg,
                          runSpacing: AppSpacing.sm,
                          children: [
                            _StatPill(
                              'Wins',
                              '${report.wins}',
                              AppColors.success,
                            ),
                            _StatPill(
                              'Losses',
                              '${report.losses}',
                              AppColors.error,
                            ),
                            _StatPill(
                              'Draws',
                              '${report.draws}',
                              AppColors.textSecondary,
                            ),
                            _StatPill(
                              'Win Rate',
                              '${(report.winRate * 100).toStringAsFixed(1)}%',
                              AppColors.accent,
                            ),
                            _StatPill(
                              'Longest Streak',
                              '${report.longestActiveStreak}d',
                              AppColors.info,
                            ),
                            _StatPill(
                              'Best Win Streak',
                              '${report.bestWinStreak}',
                              AppColors.accent,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // Monthly Activity Chart
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Monthly Activity',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        SizedBox(
                          height: 170,
                          child: BarChart(
                            BarChartData(
                              borderData: FlBorderData(show: false),
                              gridData: const FlGridData(
                                show: true,
                                drawVerticalLine: false,
                              ),
                              titlesData: FlTitlesData(
                                topTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                rightTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    getTitlesWidget: (v, _) {
                                      final m = v.toInt();
                                      if (m < 1 || m > 12) {
                                        return const SizedBox.shrink();
                                      }
                                      return Text(
                                        YearlyRecapService.monthNames[m - 1]
                                            .substring(0, 1),
                                        style: const TextStyle(fontSize: 10),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              barGroups: [
                                for (final m in report.monthlyActivity)
                                  BarChartGroupData(
                                    x: m.month,
                                    barRods: [
                                      BarChartRodData(
                                        toY: m.games.toDouble(),
                                        width: 12,
                                        color: AppColors.accent,
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // GitHub-style Contribution Graph
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Daily Chess Contribution Graph',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tap any active day to inspect games played on that date.',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        YearlyContributionHeatmap(
                          year: report.year,
                          dailyCounts: report.dailyCounts,
                          onDayTap: (day) =>
                              _showDayGames(context, day, allGames),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // Highlights
                  if (report.highlights.isNotEmpty) ...[
                    Text(
                      'Personal Chess Highlights',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.md,
                      children: report.highlights.map((h) {
                        return SizedBox(
                          width: 260,
                          child: AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  h.title,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  h.value,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.accent,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  h.subtitle,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                  ],

                  // Analysis & Training Summary
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Analysis & Training (${report.analyzedGamesCount} of ${report.totalGames} games analyzed)',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Wrap(
                          spacing: AppSpacing.xl,
                          runSpacing: AppSpacing.sm,
                          children: [
                            _StatPill(
                              'Avg Accuracy',
                              report.avgAccuracy != null
                                  ? '${report.avgAccuracy!.toStringAsFixed(1)}%'
                                  : '—',
                              AppColors.accent,
                            ),
                            _StatPill(
                              'Best Moves',
                              '${report.bestMovesCount}',
                              AppColors.success,
                            ),
                            _StatPill(
                              'Mistakes',
                              '${report.mistakesCount}',
                              AppColors.warning,
                            ),
                            _StatPill(
                              'Blunders',
                              '${report.blundersCount}',
                              AppColors.error,
                            ),
                            _StatPill(
                              'Training Sessions',
                              '${report.trainingSessionsCount}',
                              AppColors.info,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  if (comparison != null) ...[
                    _YearComparisonCard(comparison: comparison),
                    const SizedBox(height: AppSpacing.xl),
                  ],

                  // Shareable Recap Cards
                  Text(
                    'Shareable Recap Cards',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Preview and export local PNG cards. No personal account IDs or emails are included.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: RecapCardKind.values.map((kind) {
                      return OutlinedButton.icon(
                        onPressed: () => showDialog<void>(
                          context: context,
                          builder: (_) => RecapShareCardPreviewDialog(
                            report: report,
                            kind: kind,
                          ),
                        ),
                        icon: const Icon(Icons.image_outlined, size: 17),
                        label: Text(kind.title),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
    );
  }

  void _showDayGames(
    BuildContext context,
    DateTime localDay,
    List<ChessGame> allGames,
  ) {
    final matched = allGames.where((g) {
      final d = g.playedAtUtc?.toLocal();
      if (d == null) return false;
      return d.year == localDay.year &&
          d.month == localDay.month &&
          d.day == localDay.day;
    }).toList();

    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(
            'Games on ${localDay.year}-${localDay.month.toString().padLeft(2, '0')}-${localDay.day.toString().padLeft(2, '0')}',
            style: Theme.of(ctx).textTheme.titleLarge,
          ),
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

class _StatPill extends StatelessWidget {
  const _StatPill(this.label, this.value, this.color);

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _YearComparisonCard extends StatelessWidget {
  const _YearComparisonCard({required this.comparison});

  final YearComparisonReport comparison;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final a = comparison.yearA;
    final b = comparison.yearB;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Year Comparison: ${a.year} vs ${b.year}',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Games: ${a.totalGames} vs ${b.totalGames} (${comparison.gamesDelta >= 0 ? '+' : ''}${comparison.gamesDelta})',
          ),
          Text(
            'Win Rate: ${(a.winRate * 100).toStringAsFixed(1)}% vs ${(b.winRate * 100).toStringAsFixed(1)}%',
          ),
          Text('Playing Days: ${a.totalPlayingDays} vs ${b.totalPlayingDays}'),
          Text(
            'Top Opening: ${comparison.topOpeningA ?? '—'} vs ${comparison.topOpeningB ?? '—'}',
          ),
          Text(
            'Analyzed Games: ${a.analyzedGamesCount} vs ${b.analyzedGamesCount}',
          ),
        ],
      ),
    );
  }
}

class _StoryPresenter extends StatelessWidget {
  const _StoryPresenter({
    required this.report,
    required this.index,
    required this.onIndexChanged,
    required this.onExit,
  });

  final YearlyRecapReport report;
  final int index;
  final ValueChanged<int> onIndexChanged;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final slides = <({String title, String bigValue, String subtitle})>[
      (
        title: 'Your ${report.year} in Chess',
        bigValue: '${report.totalGames} Games',
        subtitle: report.headline,
      ),
      (
        title: 'Results Breakdown',
        bigValue: '${(report.winRate * 100).toStringAsFixed(1)}% Win Rate',
        subtitle: '${report.wins}W · ${report.losses}L · ${report.draws}D',
      ),
      (
        title: 'Monthly Activity',
        bigValue: report.mostActiveMonth != null
            ? YearlyRecapService.monthNames[report.mostActiveMonth! - 1]
            : '—',
        subtitle:
            'Most active month · ${report.totalPlayingDays} total playing days',
      ),
      (
        title: 'Rating Journey',
        bigValue:
            'CC: ${report.chessComRating.highestRating ?? '—'} · LI: ${report.lichessRating.highestRating ?? '—'}',
        subtitle: 'Peak recorded ratings (platforms kept separate)',
      ),
      (
        title: 'Favorite Opening',
        bigValue: report.mostPlayedOpening?.normalizedName ?? '—',
        subtitle: report.mostPlayedOpening != null
            ? '${report.mostPlayedOpening!.gamesCount} games played'
            : 'No opening metadata available',
      ),
      (
        title: 'Playing Style & Time Control',
        bigValue: report.mostPlayedTimeControl?.displayName ?? '—',
        subtitle:
            'White: ${report.whiteStats.totalGames} games · Black: ${report.blackStats.totalGames} games',
      ),
      (
        title: 'Biggest Achievements',
        bigValue: '${report.bestWinStreak} Win Streak',
        subtitle: 'Longest active streak: ${report.longestActiveStreak} days',
      ),
      (
        title: 'Improvement Focus',
        bigValue: report.topImprovementOpportunity ?? 'Keep Analyzing',
        subtitle:
            '${report.analyzedGamesCount} analyzed games · ${report.trainingSessionsCount} training sessions',
      ),
      (
        title: '${report.year} Summary',
        bigValue: 'Ready to Share',
        subtitle: 'Exit story mode to preview and export PNG recap cards.',
      ),
    ];

    final current = slides[index.clamp(0, slides.length - 1)];

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          LinearProgressIndicator(
            value: (index + 1) / slides.length,
            backgroundColor: AppColors.bgElevated,
            color: AppColors.accent,
          ),
          const Spacer(),
          AppCard(
            child: Column(
              children: [
                Text(
                  current.title,
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  current.bigValue,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: AppColors.accent,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  current.subtitle,
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              OutlinedButton(
                onPressed: index > 0 ? () => onIndexChanged(index - 1) : null,
                child: const Text('Back'),
              ),
              TextButton(onPressed: onExit, child: const Text('Exit Story')),
              FilledButton(
                onPressed: index + 1 < slides.length
                    ? () => onIndexChanged(index + 1)
                    : onExit,
                child: Text(index + 1 < slides.length ? 'Next' : 'Done'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
