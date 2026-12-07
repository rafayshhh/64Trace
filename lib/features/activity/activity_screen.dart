import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_tokens.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state_view.dart';
import '../../data/services/contribution_aggregator.dart';
import '../imports/import_controller.dart';
import '../imports/import_games_sheet.dart';

class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key});

  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen> {
  int _selectedYear = DateTime.now().year;
  static const _aggregator = ContributionAggregator();

  @override
  Widget build(BuildContext context) {
    final games = ref.watch(gamesListProvider);
    final summary = _aggregator.aggregate(games, year: _selectedYear);
    final theme = Theme.of(context);

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Activity', style: theme.textTheme.headlineMedium),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Daily chess contribution graph from your imported local games.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              DropdownButton<int>(
                value: _selectedYear,
                dropdownColor: AppColors.bgElevated,
                items:
                    [
                          DateTime.now().year,
                          DateTime.now().year - 1,
                          DateTime.now().year - 2,
                        ]
                        .map(
                          (y) => DropdownMenuItem(value: y, child: Text('$y')),
                        )
                        .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _selectedYear = value);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          if (games.isEmpty)
            AppCard(
              child: EmptyStateView(
                icon: Icons.grid_on_rounded,
                title: 'No activity recorded yet',
                description:
                    'Import your Chess.com or Lichess games to populate your $_selectedYear contribution graph.',
                action: FilledButton.icon(
                  onPressed: () => showImportGamesSheet(context),
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: const Text('Import Games'),
                ),
              ),
            )
          else ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$_selectedYear Activity (${summary.totalGames} games)',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _HeatmapGrid(
                    year: _selectedYear,
                    dailyCounts: summary.dailyCounts,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: _SummaryStatCard(
                    label: 'Active Days',
                    value: '${summary.activeDays}',
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: _SummaryStatCard(
                    label: 'W / L / D',
                    value:
                        '${summary.wins} / ${summary.losses} / ${summary.draws}',
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _HeatmapGrid extends StatelessWidget {
  const _HeatmapGrid({required this.year, required this.dailyCounts});

  final int year;
  final Map<DateTime, int> dailyCounts;

  @override
  Widget build(BuildContext context) {
    final start = DateTime(year, 1, 1);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List.generate(53, (weekIndex) {
          return Padding(
            padding: const EdgeInsets.only(right: 3),
            child: Column(
              children: List.generate(7, (dayIndex) {
                final date = start.add(
                  Duration(days: weekIndex * 7 + dayIndex),
                );
                if (date.year != year) {
                  return const SizedBox(width: 12, height: 15);
                }
                final count = dailyCounts[date] ?? 0;
                return Tooltip(
                  message:
                      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}: $count games',
                  child: Container(
                    width: 12,
                    height: 12,
                    margin: const EdgeInsets.only(bottom: 3),
                    decoration: BoxDecoration(
                      color: _colorForCount(count),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                );
              }),
            ),
          );
        }),
      ),
    );
  }

  Color _colorForCount(int count) {
    if (count <= 0) return AppColors.bgElevated;
    if (count == 1) return AppColors.accent.withValues(alpha: 0.25);
    if (count <= 3) return AppColors.accent.withValues(alpha: 0.5);
    if (count <= 6) return AppColors.accent.withValues(alpha: 0.75);
    return AppColors.accent;
  }
}

class _SummaryStatCard extends StatelessWidget {
  const _SummaryStatCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: AppSpacing.xs),
          Text(value, style: Theme.of(context).textTheme.titleLarge),
        ],
      ),
    );
  }
}
