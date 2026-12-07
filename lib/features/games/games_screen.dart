import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_tokens.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state_view.dart';
import '../../data/models/chess_game.dart';
import '../../data/models/game_result.dart';
import '../../data/models/linked_account.dart';
import '../imports/import_controller.dart';
import '../imports/import_games_sheet.dart';
import 'game_detail_screen.dart';

class GamesScreen extends ConsumerStatefulWidget {
  const GamesScreen({super.key});

  @override
  ConsumerState<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends ConsumerState<GamesScreen> {
  String _searchQuery = '';
  String _selectedPlatform = 'All';
  String _selectedTimeControl = 'All';
  String _selectedResult = 'All';
  bool _newestFirst = true;

  @override
  Widget build(BuildContext context) {
    final allGames = ref.watch(gamesListProvider);
    final filtered = _applyFilters(allGames);
    final theme = Theme.of(context);

    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Games', style: theme.textTheme.headlineMedium),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '${allGames.length} games stored locally on your device.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => showImportGamesSheet(context),
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: const Text('Import Games'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),

            // Search & Filter Bar
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 240,
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'Search opponent or opening...',
                        prefixIcon: Icon(Icons.search_rounded, size: 20),
                        isDense: true,
                      ),
                      onChanged: (v) => setState(() => _searchQuery = v.trim()),
                    ),
                  ),
                  DropdownButton<String>(
                    value: _selectedPlatform,
                    dropdownColor: AppColors.bgElevated,
                    items: ['All', 'Chess.com', 'Lichess']
                        .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedPlatform = v);
                    },
                  ),
                  DropdownButton<String>(
                    value: _selectedTimeControl,
                    dropdownColor: AppColors.bgElevated,
                    items: ['All', 'Bullet', 'Blitz', 'Rapid', 'Classical']
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedTimeControl = v);
                    },
                  ),
                  DropdownButton<String>(
                    value: _selectedResult,
                    dropdownColor: AppColors.bgElevated,
                    items: ['All', '1-0', '0-1', '1/2-1/2']
                        .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedResult = v);
                    },
                  ),
                  IconButton(
                    tooltip: _newestFirst ? 'Newest first' : 'Oldest first',
                    onPressed: () =>
                        setState(() => _newestFirst = !_newestFirst),
                    icon: Icon(
                      _newestFirst
                          ? Icons.arrow_downward_rounded
                          : Icons.arrow_upward_rounded,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            Expanded(
              child: filtered.isEmpty
                  ? AppCard(
                      child: EmptyStateView(
                        icon: Icons.history_rounded,
                        title: allGames.isEmpty
                            ? 'No games imported yet'
                            : 'No matching games',
                        description: allGames.isEmpty
                            ? 'Use "Import Games" above to fetch your recent public games from Chess.com or Lichess.'
                            : 'Try adjusting your search or filter criteria.',
                        action: allGames.isEmpty
                            ? FilledButton.icon(
                                onPressed: () => showImportGamesSheet(context),
                                icon: const Icon(
                                  Icons.download_rounded,
                                  size: 18,
                                ),
                                label: const Text('Import Games'),
                              )
                            : null,
                      ),
                    )
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        return _GameCard(game: filtered[index]);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<ChessGame> _applyFilters(List<ChessGame> games) {
    final query = _searchQuery.toLowerCase();
    final result = games.where((g) {
      if (_selectedPlatform == 'Chess.com' &&
          g.platform != ChessPlatform.chessCom) {
        return false;
      }
      if (_selectedPlatform == 'Lichess' &&
          g.platform != ChessPlatform.lichess) {
        return false;
      }
      if (_selectedTimeControl != 'All' &&
          g.timeControlCategory.displayName != _selectedTimeControl) {
        return false;
      }
      if (_selectedResult != 'All' && g.result.pgnNotation != _selectedResult) {
        return false;
      }
      if (query.isNotEmpty) {
        final matchesWhite = g.white.username.toLowerCase().contains(query);
        final matchesBlack = g.black.username.toLowerCase().contains(query);
        final matchesOpening =
            (g.opening ?? '').toLowerCase().contains(query) ||
            (g.eco ?? '').toLowerCase().contains(query);
        if (!matchesWhite && !matchesBlack && !matchesOpening) return false;
      }
      return true;
    }).toList();

    if (!_newestFirst) {
      return result.reversed.toList();
    }
    return result;
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.game});

  final ChessGame game;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = game.playedAtUtc?.toLocal();
    final dateLabel = date != null
        ? '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}'
        : 'Unknown date';

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => GameDetailScreen(game: game)),
      ),
      child: Row(
        children: [
          Icon(
            game.platform == ChessPlatform.chessCom
                ? Icons.shield_outlined
                : Icons.bolt_rounded,
            color: AppColors.accent,
            size: 20,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${game.white.username} (${game.white.rating ?? '—'}) vs '
                  '${game.black.username} (${game.black.rating ?? '—'})',
                  style: theme.textTheme.titleMedium,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${game.timeControlCategory.displayName} • '
                  '${game.opening ?? game.eco ?? 'Standard'} • $dateLabel',
                  style: theme.textTheme.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: AppColors.bgElevated,
              borderRadius: BorderRadius.circular(AppRadii.sm),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Text(
              game.result.pgnNotation,
              style: theme.textTheme.titleMedium,
            ),
          ),
        ],
      ),
    );
  }
}
