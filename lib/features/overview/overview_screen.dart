import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/routing/app_router.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/constants/app_constants.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state_view.dart';
import '../../core/widgets/status_badge.dart';
import '../../data/models/chess_game.dart';
import '../../data/models/linked_account.dart';
import '../../data/services/contribution_aggregator.dart';
import '../accounts/account_controller.dart';
import '../accounts/connect_account_dialog.dart';
import '../games/game_detail_screen.dart';
import '../imports/import_controller.dart';
import '../imports/import_games_sheet.dart';

class OverviewScreen extends ConsumerWidget {
  const OverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsControllerProvider);
    final games = ref.watch(gamesListProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Welcome Header
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadii.sm),
                      child: Image.asset(
                        'assets/branding/64trace-logo.png',
                        width: 40,
                        height: 40,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Welcome to ${AppConstants.appName}',
                            style: theme.textTheme.headlineMedium,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Local-first chess activity and analytics by ${AppConstants.brandName}.',
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () =>
                                    context.push(AppRoutes.analytics),
                                icon: const Icon(
                                  Icons.analytics_outlined,
                                  size: 18,
                                ),
                                label: const Text('Analytics'),
                              ),
                              FilledButton.icon(
                                onPressed: () => context.push(AppRoutes.recap),
                                icon: const Icon(
                                  Icons.auto_awesome_outlined,
                                  size: 18,
                                ),
                                label: const Text('Yearly Recap'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    context.push(AppRoutes.explorer),
                                icon: const Icon(
                                  Icons.person_search_outlined,
                                  size: 18,
                                ),
                                label: const Text('Player Explorer'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),

                // Platform Connection Status Cards
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 680;
                    final chessComCard = _PlatformStatusCard(
                      platform: ChessPlatform.chessCom,
                      account: accounts.chessCom,
                      onConnect: () => showConnectAccountDialog(
                        context,
                        platform: ChessPlatform.chessCom,
                        initialUsername: accounts.chessCom?.username,
                      ),
                    );
                    final lichessCard = _PlatformStatusCard(
                      platform: ChessPlatform.lichess,
                      account: accounts.lichess,
                      onConnect: () => showConnectAccountDialog(
                        context,
                        platform: ChessPlatform.lichess,
                        initialUsername: accounts.lichess?.username,
                      ),
                    );

                    if (isWide) {
                      return Row(
                        children: [
                          Expanded(child: chessComCard),
                          const SizedBox(width: AppSpacing.lg),
                          Expanded(child: lichessCard),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        chessComCard,
                        const SizedBox(height: AppSpacing.md),
                        lichessCard,
                      ],
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.lg),

                // Summary Metrics Row
                _TotalGamesCard(
                  hasAccounts: accounts.hasAnyConnected,
                  totalGames: games.length,
                ),
                const SizedBox(height: AppSpacing.xl),

                // Current Ratings (Separated by Platform)
                if (accounts.hasAnyConnected) ...[
                  Text('Current Ratings', style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.md),
                  if (accounts.chessCom != null) ...[
                    _PlatformRatingsRow(account: accounts.chessCom!),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (accounts.lichess != null) ...[
                    _PlatformRatingsRow(account: accounts.lichess!),
                    const SizedBox(height: AppSpacing.xl),
                  ],
                ],

                // Activity Summary
                Text('Chess Activity', style: theme.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.md),
                _ActivitySummaryCard(games: games),
                const SizedBox(height: AppSpacing.xl),

                // Recent Games
                Text('Recent Games', style: theme.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.md),
                if (games.isEmpty)
                  AppCard(
                    child: EmptyStateView(
                      icon: Icons.history_rounded,
                      title: accounts.hasAnyConnected
                          ? 'No games imported yet'
                          : 'Connect an account to get started',
                      description: accounts.hasAnyConnected
                          ? 'Import your recent games to populate your local chess archive.'
                          : 'Link your public Chess.com or Lichess username to prepare your local chess archive.',
                      action: FilledButton.icon(
                        onPressed: () => accounts.hasAnyConnected
                            ? showImportGamesSheet(context)
                            : showConnectAccountDialog(
                                context,
                                platform: ChessPlatform.chessCom,
                              ),
                        icon: Icon(
                          accounts.hasAnyConnected
                              ? Icons.download_rounded
                              : Icons.link_rounded,
                          size: 18,
                        ),
                        label: Text(
                          accounts.hasAnyConnected
                              ? 'Import Games'
                              : 'Connect Chess.com',
                        ),
                      ),
                    ),
                  )
                else
                  Column(
                    children: games
                        .take(5)
                        .map(
                          (g) => Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            child: AppCard(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => GameDetailScreen(game: g),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    g.platform == ChessPlatform.chessCom
                                        ? Icons.shield_outlined
                                        : Icons.bolt_rounded,
                                    color: AppColors.accent,
                                    size: 18,
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: Text(
                                      '${g.white.username} vs ${g.black.username}',
                                      style: theme.textTheme.titleMedium,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    g.result.pgnNotation,
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivitySummaryCard extends StatelessWidget {
  const _ActivitySummaryCard({required this.games});

  final List<ChessGame> games;

  @override
  Widget build(BuildContext context) {
    if (games.isEmpty) {
      return const AppCard(
        child: EmptyStateView(
          icon: Icons.grid_on_rounded,
          title: 'No activity recorded yet',
          description: 'Import your Chess.com or Lichess games to see your daily, weekly, and yearly activity.',
        ),
      );
    }

    final now = DateTime.now();
    final summary = const ContributionAggregator().aggregate(
      games,
      year: now.year,
    );
    final decided = summary.wins + summary.losses + summary.draws;
    final winPct = decided > 0 ? ((summary.wins / decided) * 100).round() : 0;

    return AppCard(
      child: Wrap(
        spacing: AppSpacing.xl,
        runSpacing: AppSpacing.md,
        children: [
          _MetricItem(
            label: '${now.year} Games',
            value: '${summary.totalGames}',
          ),
          _MetricItem(label: 'Active Days', value: '${summary.activeDays}'),
          _MetricItem(
            label: 'W / L / D',
            value: '${summary.wins} / ${summary.losses} / ${summary.draws}',
          ),
          _MetricItem(label: 'Win Rate', value: '$winPct%'),
        ],
      ),
    );
  }
}

class _MetricItem extends StatelessWidget {
  const _MetricItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 2),
        Text(value, style: Theme.of(context).textTheme.titleLarge),
      ],
    );
  }
}

class _PlatformStatusCard extends StatelessWidget {
  const _PlatformStatusCard({
    required this.platform,
    required this.account,
    required this.onConnect,
  });

  final ChessPlatform platform;
  final LinkedAccount? account;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final isConnected = account != null;
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.bgElevated,
              borderRadius: BorderRadius.circular(AppRadii.sm),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Icon(
              platform == ChessPlatform.chessCom
                  ? Icons.shield_outlined
                  : Icons.bolt_rounded,
              color: isConnected ? AppColors.accent : AppColors.textSecondary,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  platform.displayName,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  isConnected ? '@${account!.username}' : 'Not connected',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          StatusBadge(
            label: isConnected ? 'Connected' : 'Unlinked',
            isActive: isConnected,
          ),
          const SizedBox(width: AppSpacing.sm),
          IconButton(
            tooltip: isConnected ? 'Edit username' : 'Connect',
            onPressed: onConnect,
            icon: Icon(
              isConnected ? Icons.edit_outlined : Icons.add_link_rounded,
              size: 20,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _TotalGamesCard extends StatelessWidget {
  const _TotalGamesCard({required this.hasAccounts, required this.totalGames});

  final bool hasAccounts;
  final int totalGames;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          const Icon(Icons.storage_rounded, color: AppColors.accent, size: 22),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total Games Imported',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  hasAccounts
                      ? 'Stored locally on your device'
                      : 'Connect a Chess.com or Lichess username to begin',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Text(
            '$totalGames',
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(color: AppColors.accent),
          ),
        ],
      ),
    );
  }
}

class _PlatformRatingsRow extends StatelessWidget {
  const _PlatformRatingsRow({required this.account});

  final LinkedAccount account;

  @override
  Widget build(BuildContext context) {
    final ratings = account.ratings;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${account.platform.displayName} (@${account.username})',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: [
              _RatingChip(label: 'Bullet', value: ratings.bullet),
              _RatingChip(label: 'Blitz', value: ratings.blitz),
              _RatingChip(label: 'Rapid', value: ratings.rapid),
              if (account.platform == ChessPlatform.lichess)
                _RatingChip(label: 'Classical', value: ratings.classical),
            ],
          ),
        ],
      ),
    );
  }
}

class _RatingChip extends StatelessWidget {
  const _RatingChip({required this.label, required this.value});

  final String label;
  final int? value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.bgElevated,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 2),
          Text(
            value?.toString() ?? '—',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
    );
  }
}
