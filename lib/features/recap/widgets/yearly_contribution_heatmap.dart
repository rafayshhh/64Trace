import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_tokens.dart';

/// GitHub-style yearly chess contribution heatmap with leap-year & year-boundary
/// support, weekday/month labels, intensity legend, tooltips, and day tap.
class YearlyContributionHeatmap extends StatelessWidget {
  const YearlyContributionHeatmap({
    super.key,
    required this.year,
    required this.dailyCounts,
    this.onDayTap,
  });

  final int year;
  final Map<DateTime, int> dailyCounts;
  final ValueChanged<DateTime>? onDayTap;

  static int intensityLevel(int count) {
    if (count <= 0) return 0;
    if (count == 1) return 1;
    if (count <= 3) return 2;
    if (count <= 6) return 3;
    return 4;
  }

  static Color colorForLevel(int level) => switch (level) {
    0 => AppColors.bgElevated,
    1 => const Color(0xFF14532D),
    2 => const Color(0xFF15803D),
    3 => const Color(0xFF22C55E),
    _ => const Color(0xFF86EFAC),
  };

  @override
  Widget build(BuildContext context) {
    final jan1 = DateTime(year, 1, 1);
    final dec31 = DateTime(year, 12, 31);
    final startOffset = jan1.weekday % 7; // Sunday = 0 .. Saturday = 6
    final totalDays = dec31.difference(jan1).inDays + 1;
    final totalWeeks = ((startOffset + totalDays) / 7).ceil();

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Month labels row
              Padding(
                padding: const EdgeInsets.only(left: 28, bottom: 4),
                child: Row(
                  children: [
                    for (var w = 0; w < totalWeeks; w++)
                      SizedBox(
                        width: 14,
                        child: _monthLabelForWeek(w, jan1, startOffset, months),
                      ),
                  ],
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Weekday labels
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      SizedBox(height: 14),
                      SizedBox(
                        height: 14,
                        child: Text(
                          'Mon',
                          style: TextStyle(
                            fontSize: 10,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      SizedBox(height: 14),
                      SizedBox(
                        height: 14,
                        child: Text(
                          'Wed',
                          style: TextStyle(
                            fontSize: 10,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      SizedBox(height: 14),
                      SizedBox(
                        height: 14,
                        child: Text(
                          'Fri',
                          style: TextStyle(
                            fontSize: 10,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      SizedBox(height: 14),
                    ],
                  ),
                  const SizedBox(width: 6),
                  Row(
                    children: [
                      for (var w = 0; w < totalWeeks; w++)
                        Column(
                          children: [
                            for (var d = 0; d < 7; d++)
                              _buildCell(
                                context: context,
                                cellIndex: w * 7 + d,
                                startOffset: startOffset,
                                totalDays: totalDays,
                                jan1: jan1,
                              ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            const Text(
              'Less',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
            const SizedBox(width: 6),
            for (var level = 0; level <= 4; level++)
              Container(
                width: 11,
                height: 11,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: colorForLevel(level),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            const SizedBox(width: 6),
            const Text(
              'More',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
        ),
      ],
    );
  }

  Widget _monthLabelForWeek(
    int week,
    DateTime jan1,
    int startOffset,
    List<String> months,
  ) {
    final dayIdx = week * 7 - startOffset;
    if (dayIdx < 0) return const SizedBox.shrink();
    final date = jan1.add(Duration(days: dayIdx));
    if (date.year != year) return const SizedBox.shrink();
    if (date.day <= 7) {
      return Text(
        months[date.month - 1],
        style: const TextStyle(fontSize: 9, color: AppColors.textMuted),
        overflow: TextOverflow.visible,
        softWrap: false,
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildCell({
    required BuildContext context,
    required int cellIndex,
    required int startOffset,
    required int totalDays,
    required DateTime jan1,
  }) {
    final dayOffset = cellIndex - startOffset;
    if (dayOffset < 0 || dayOffset >= totalDays) {
      return const SizedBox(width: 14, height: 14);
    }
    final date = jan1.add(Duration(days: dayOffset));
    final key = DateTime(date.year, date.month, date.day);
    final count = dailyCounts[key] ?? 0;
    final level = intensityLevel(count);
    final dateStr =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

    return Tooltip(
      message: '$dateStr: $count game${count == 1 ? '' : 's'}',
      child: GestureDetector(
        onTap: onDayTap != null && count > 0 ? () => onDayTap!(key) : null,
        child: Container(
          width: 11,
          height: 11,
          margin: const EdgeInsets.all(1.5),
          decoration: BoxDecoration(
            color: colorForLevel(level),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}
