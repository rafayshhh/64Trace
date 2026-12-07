import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_tokens.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state_view.dart';
import '../../data/models/linked_account.dart';
import '../accounts/account_controller.dart';
import '../accounts/connect_account_dialog.dart';

class RatingsScreen extends ConsumerWidget {
  const RatingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsControllerProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          Text('Ratings', style: theme.textTheme.headlineMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Platform ratings are kept strictly separate — Chess.com and Lichess use different rating pools.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xl),

          // Chess.com Section
          _PlatformRatingsSection(
            platform: ChessPlatform.chessCom,
            account: accounts.chessCom,
            categories: const ['Bullet', 'Blitz', 'Rapid'],
            onConnect: () => showConnectAccountDialog(
              context,
              platform: ChessPlatform.chessCom,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // Lichess Section
          _PlatformRatingsSection(
            platform: ChessPlatform.lichess,
            account: accounts.lichess,
            categories: const ['Bullet', 'Blitz', 'Rapid', 'Classical'],
            onConnect: () => showConnectAccountDialog(
              context,
              platform: ChessPlatform.lichess,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlatformRatingsSection extends StatelessWidget {
  const _PlatformRatingsSection({
    required this.platform,
    required this.account,
    required this.categories,
    required this.onConnect,
  });

  final ChessPlatform platform;
  final LinkedAccount? account;
  final List<String> categories;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(platform.displayName, style: theme.textTheme.titleLarge),
              const Spacer(),
              if (account != null)
                Text(
                  '@${account!.username}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.accent,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (account == null)
            EmptyStateView(
              icon: Icons.show_chart_rounded,
              title: '${platform.displayName} not connected',
              description:
                  'Connect your public ${platform.displayName} username to view current ratings.',
              action: OutlinedButton(
                onPressed: onConnect,
                child: Text('Connect ${platform.displayName}'),
              ),
            )
          else ...[
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.md,
              children: categories.map((cat) {
                final rating = switch (cat) {
                  'Bullet' => account!.ratings.bullet,
                  'Blitz' => account!.ratings.blitz,
                  'Rapid' => account!.ratings.rapid,
                  'Classical' => account!.ratings.classical,
                  _ => null,
                };
                return Container(
                  width: 120,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.bgElevated,
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(cat, style: theme.textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Text(
                        rating?.toString() ?? '—',
                        style: theme.textTheme.titleLarge,
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Rating Progression (Placeholder)',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 160,
              child: LineChart(
                LineChartData(
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => const FlLine(
                      color: AppColors.borderSubtle,
                      strokeWidth: 1,
                    ),
                  ),
                  titlesData: const FlTitlesData(show: false),
                  borderData: FlBorderData(
                    show: true,
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: const [
                        FlSpot(0, 1200),
                        FlSpot(1, 1215),
                        FlSpot(2, 1205),
                        FlSpot(3, 1230),
                      ],
                      isCurved: true,
                      color: AppColors.accent.withValues(alpha: 0.4),
                      barWidth: 2,
                      dotData: const FlDotData(show: false),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
