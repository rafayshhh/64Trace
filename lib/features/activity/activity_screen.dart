import 'package:flutter/material.dart';

import '../../app/theme/app_tokens.dart';
import '../../core/widgets/app_card.dart';

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  int _selectedYear = DateTime.now().year;

  // Clearly marked sample data for UI development only.
  static const List<int> _sampleWeeks = [
    0,
    1,
    2,
    0,
    3,
    4,
    1,
    1,
    0,
    2,
    2,
    1,
    0,
    3,
    2,
    3,
    1,
    0,
    1,
    4,
    2,
    0,
    1,
    1,
    2,
    3,
    2,
    1,
    1,
    2,
    0,
    1,
    2,
    3,
    0,
    3,
    4,
    2,
    1,
    0,
    2,
    1,
    2,
    1,
    3,
    2,
    1,
    0,
    2,
    0,
    1,
    2,
    4,
    3,
    1,
    0,
    1,
    2,
    1,
    0,
    2,
    3,
    2,
    2,
    0,
    1,
    2,
    1,
    4,
    3,
    1,
    2,
    3,
    1,
    0,
    2,
    1,
    0,
    1,
    2,
    2,
    3,
    1,
    2,
  ];

  @override
  Widget build(BuildContext context) {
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
                      'Daily chess contribution graph across all linked platforms.',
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

          // Explicit Sample Data Banner
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadii.sm),
              border: Border.all(
                color: AppColors.warning.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: AppColors.warning,
                  size: 18,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    'Sample Data — Demo Preview. This heatmap displays placeholder activity for UI development and does not represent imported user games.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Contribution Graph Card
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$_selectedYear Activity (Sample)',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: List.generate(12, (weekIndex) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Column(
                          children: List.generate(7, (dayIndex) {
                            final level =
                                _sampleWeeks[(weekIndex * 7 + dayIndex) %
                                    _sampleWeeks.length];
                            return Container(
                              width: 14,
                              height: 14,
                              margin: const EdgeInsets.only(bottom: 4),
                              decoration: BoxDecoration(
                                color: _colorForLevel(level),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            );
                          }),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('Less', style: theme.textTheme.bodySmall),
                    const SizedBox(width: AppSpacing.xs),
                    for (var i = 0; i <= 4; i++)
                      Container(
                        width: 12,
                        height: 12,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: _colorForLevel(i),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    const SizedBox(width: AppSpacing.xs),
                    Text('More', style: theme.textTheme.bodySmall),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Activity Summary Placeholders
          Row(
            children: const [
              Expanded(
                child: _SummaryStatCard(
                  label: 'Active Days (Sample)',
                  value: '48',
                ),
              ),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: _SummaryStatCard(
                  label: 'Longest Streak (Sample)',
                  value: '9 days',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _colorForLevel(int level) => switch (level) {
    0 => AppColors.bgElevated,
    1 => AppColors.accent.withValues(alpha: 0.25),
    2 => AppColors.accent.withValues(alpha: 0.5),
    3 => AppColors.accent.withValues(alpha: 0.75),
    _ => AppColors.accent,
  };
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
