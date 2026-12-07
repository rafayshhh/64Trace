import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routing/app_router.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state_view.dart';
import '../../data/models/linked_account.dart';
import 'player_explorer_controller.dart';

class PlayerExplorerScreen extends ConsumerStatefulWidget {
  const PlayerExplorerScreen({super.key});

  @override
  ConsumerState<PlayerExplorerScreen> createState() =>
      _PlayerExplorerScreenState();
}

class _PlayerExplorerScreenState extends ConsumerState<PlayerExplorerScreen> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(playerExplorerControllerProvider);
    final ctrl = ref.read(playerExplorerControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.overview),
        ),
        title: const Text('Player Explorer'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          Text('Search Public Players', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 4),
          Text(
            'Looks up public Chess.com and Lichess profiles separately. Matching usernames are never merged.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    hintText:
                        'Enter public username (e.g. Hikaru, DrNykterstein)',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                  onSubmitted: ctrl.searchUsername,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              FilledButton(
                onPressed: state.isSearching
                    ? null
                    : () => ctrl.searchUsername(_controller.text),
                child: const Text('Search'),
              ),
            ],
          ),
          if (state.searchHistory.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: state.searchHistory.map((u) {
                return ActionChip(
                  label: Text(u),
                  onPressed: () {
                    _controller.text = u;
                    ctrl.searchUsername(u);
                  },
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          if (state.isSearching)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.xl),
                child: CircularProgressIndicator(),
              ),
            )
          else if (!state.hasSearched)
            const AppCard(
              child: EmptyStateView(
                icon: Icons.person_search_outlined,
                title: 'Explore Any Public Chess Player',
                description: 'Search a username above to view public ratings, recent games, and analyze any game locally with Stockfish.',
              ),
            )
          else ...[
            _PlatformExplorerCard(
              platform: ChessPlatform.chessCom,
              result: state.chessComResult,
              errorMessage: state.chessComError,
            ),
            const SizedBox(height: AppSpacing.lg),
            _PlatformExplorerCard(
              platform: ChessPlatform.lichess,
              result: state.lichessResult,
              errorMessage: state.lichessError,
            ),
          ],
        ],
      ),
    );
  }
}

class _PlatformExplorerCard extends StatelessWidget {
  const _PlatformExplorerCard({
    required this.platform,
    required this.result,
    required this.errorMessage,
  });

  final ChessPlatform platform;
  final PlayerExplorerResult? result;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                platform == ChessPlatform.chessCom
                    ? Icons.shield_outlined
                    : Icons.bolt_rounded,
                color: AppColors.accent,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(platform.displayName, style: theme.textTheme.titleLarge),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (result == null)
            Text(
              errorMessage ?? 'No matching public profile found.',
              style: theme.textTheme.bodyMedium,
            )
          else ...[
            Text(
              '@${result!.account.username}'
              '${result!.account.title != null ? ' · ${result!.account.title}' : ''}',
              style: theme.textTheme.titleMedium?.copyWith(
                color: AppColors.accent,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: 4,
              children: [
                if (result!.account.ratings.bullet != null)
                  Text('Bullet: ${result!.account.ratings.bullet}'),
                if (result!.account.ratings.blitz != null)
                  Text('Blitz: ${result!.account.ratings.blitz}'),
                if (result!.account.ratings.rapid != null)
                  Text('Rapid: ${result!.account.ratings.rapid}'),
                if (result!.account.ratings.classical != null)
                  Text('Classical: ${result!.account.ratings.classical}'),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Recent Public Games (${result!.recentGames.length})',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            ...result!.recentGames.take(10).map((g) {
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${g.white.username} vs ${g.black.username}'),
                subtitle: Text(
                  '${g.timeControlCategory.displayName} · ${g.result.pgnNotation}'
                  '${g.opening != null ? ' · ${g.opening}' : ''}',
                ),
                trailing: const Icon(Icons.analytics_outlined, size: 18),
                onTap: () =>
                    context.push(AppRoutes.analyzerFor(g.id), extra: g),
              );
            }),
          ],
        ],
      ),
    );
  }
}
