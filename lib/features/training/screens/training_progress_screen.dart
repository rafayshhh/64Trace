import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routing/app_router.dart';
import '../../../app/theme/app_tokens.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../analysis/models/move_classification.dart';
import '../controllers/training_controllers.dart';
import '../models/training_records.dart';

class TrainingProgressScreen extends ConsumerWidget {
  const TrainingProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final sessions = ref.watch(trainingSessionsProvider);
    final attempts = ref.watch(trainingAttemptsProvider);
    final reviews = ref.watch(trainingReviewMapProvider);
    final positions = ref.watch(trainingPositionsProvider);

    final nowUtc = DateTime.now().toUtc();
    final solvedCount = attempts.where((a) => a.outcome.isPass).length;
    final solvePct = attempts.isEmpty
        ? null
        : (solvedCount / attempts.length * 100).round();
    final dueNowCount = positions.where((p) {
      final r = reviews[p.positionId];
      return r == null || r.isDueAt(nowUtc);
    }).length;
    final scheduledCount = positions.length - dueNowCount;

    final categoryStats = _aggregateByClassification(attempts);
    final dailyBuckets = _buildDailyBuckets(attempts);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to Training Center',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go(AppRoutes.training),
        ),
        title: const Text('Training Progress'),
      ),
      body: sessions.isEmpty && attempts.isEmpty
          ? EmptyStateView(
              icon: Icons.insights_outlined,
              title: 'No Training History Yet',
              description: 'Complete at least one puzzle or training session to track solved attempts, spaced review status, and session history.',
              action: FilledButton(
                onPressed: () => context.go(AppRoutes.training),
                child: const Text('Back to Training Center'),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              children: [
                Text(
                  'Activity & Accuracy Across Saved Positions',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Reflects locally recorded training attempts and spaced-review schedules; it does not claim changes in live game ratings.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.lg),
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.md,
                  children: [
                    _ProgressStatCard(
                      label: 'Completed Sessions',
                      value: '${sessions.length}',
                      color: AppColors.accent,
                    ),
                    _ProgressStatCard(
                      label: 'Positions Attempted',
                      value: '${attempts.length}',
                      color: AppColors.info,
                    ),
                    _ProgressStatCard(
                      label: 'Solved Rate',
                      value: solvePct == null ? '—' : '$solvePct%',
                      color: AppColors.success,
                    ),
                    _ProgressStatCard(
                      label: 'Due / Mastered',
                      value: '$dueNowCount / $scheduledCount',
                      color: AppColors.warning,
                    ),
                  ],
                ),
                if (dailyBuckets.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xl),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Recent Training Activity',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Solved (green) vs missed (amber) first attempts per day',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        SizedBox(
                          height: 190,
                          child: BarChart(
                            BarChartData(
                              gridData: const FlGridData(
                                show: true,
                                drawVerticalLine: false,
                              ),
                              borderData: FlBorderData(show: false),
                              titlesData: FlTitlesData(
                                topTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                rightTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                leftTitles: const AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 28,
                                  ),
                                ),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    getTitlesWidget: (val, _) {
                                      final idx = val.toInt();
                                      if (idx < 0 ||
                                          idx >= dailyBuckets.length) {
                                        return const SizedBox.shrink();
                                      }
                                      return Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          dailyBuckets[idx].label,
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              barGroups: [
                                for (var i = 0; i < dailyBuckets.length; i++)
                                  BarChartGroupData(
                                    x: i,
                                    barRods: [
                                      BarChartRodData(
                                        toY: dailyBuckets[i].solved.toDouble(),
                                        width: 12,
                                        color: AppColors.accent,
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                      BarChartRodData(
                                        toY: dailyBuckets[i].missed.toDouble(),
                                        width: 12,
                                        color: AppColors.warning,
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
                ],
                if (categoryStats.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xl),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Accuracy by Mistake Category',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        ...categoryStats.entries.map((entry) {
                          final total = entry.value.total;
                          final solved = entry.value.solved;
                          final ratio = total == 0 ? 0.0 : solved / total;
                          return Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.md,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(entry.key.displayName),
                                    Text(
                                      '$solved / $total solved (${(ratio * 100).round()}%)',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                LinearProgressIndicator(
                                  value: ratio,
                                  backgroundColor: AppColors.bgElevated,
                                  color: AppColors.accent,
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
                if (sessions.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xl),
                  Text('Session History', style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.md),
                  ...sessions.map((s) {
                    final local = s.completedAtUtc.toLocal();
                    final dateStr =
                        '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
                        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: AppCard(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.mode.displayName,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  Text(
                                    dateStr,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${s.solvedCount}/${s.positionsAttempted} solved',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ],
            ),
    );
  }

  static Map<MoveClassification, ({int solved, int total})>
  _aggregateByClassification(List<TrainingAttempt> attempts) {
    final map = <MoveClassification, ({int solved, int total})>{};
    for (final a in attempts) {
      final prev = map[a.classification] ?? (solved: 0, total: 0);
      map[a.classification] = (
        solved: prev.solved + (a.outcome.isPass ? 1 : 0),
        total: prev.total + 1,
      );
    }
    return map;
  }

  static List<({String label, int solved, int missed})> _buildDailyBuckets(
    List<TrainingAttempt> attempts,
  ) {
    final byDay = <DateTime, ({int solved, int missed})>{};
    for (final a in attempts) {
      final d = a.attemptedAtUtc.toLocal();
      final dayKey = DateTime(d.year, d.month, d.day);
      final prev = byDay[dayKey] ?? (solved: 0, missed: 0);
      byDay[dayKey] = (
        solved: prev.solved + (a.outcome.isPass ? 1 : 0),
        missed: prev.missed + (a.outcome.isPass ? 0 : 1),
      );
    }
    final sortedDays = byDay.keys.toList()..sort();
    final recent = sortedDays.length > 7
        ? sortedDays.sublist(sortedDays.length - 7)
        : sortedDays;
    return recent
        .map(
          (d) => (
            label: '${d.month}/${d.day}',
            solved: byDay[d]!.solved,
            missed: byDay[d]!.missed,
          ),
        )
        .toList();
  }
}

class _ProgressStatCard extends StatelessWidget {
  const _ProgressStatCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
