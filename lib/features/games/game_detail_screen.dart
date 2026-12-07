import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_tokens.dart';
import '../../core/widgets/app_card.dart';
import '../../data/models/chess_game.dart';
import '../analysis/controllers/analysis_controller.dart';
import '../analysis/widgets/analysis_controls_card.dart';
import '../analysis/widgets/analysis_results_card.dart';
import '../imports/import_controller.dart';

class GameDetailScreen extends ConsumerWidget {
  const GameDetailScreen({super.key, required this.game});

  final ChessGame game;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final savedAnalysis = ref.watch(savedGameAnalysisProvider(game.id));
    final date = game.playedAtUtc?.toLocal();
    final dateLabel = date != null
        ? '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} '
              '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}'
        : 'Unknown date';

    return Scaffold(
      appBar: AppBar(
        title: Text('${game.white.username} vs ${game.black.username}'),
        actions: [
          IconButton(
            tooltip: 'Copy PGN',
            icon: const Icon(Icons.copy_rounded),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: game.pgn));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('PGN copied to clipboard.')),
                );
              }
            },
          ),
          IconButton(
            tooltip: 'Delete game',
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: AppColors.error,
            ),
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Delete Game?'),
                  content: const Text(
                    'This removes the game from your local archive on this device.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              );
              if (confirmed != true) return;
              await ref.read(gameRepositoryProvider).deleteGame(game.id);
              await ref
                  .read(analysisRepositoryProvider)
                  .deleteAnalysis(game.id);
              ref.invalidate(gamesListProvider);
              ref.invalidate(analysisControllerProvider);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${game.white.username} (${game.white.rating ?? '—'}) vs '
                  '${game.black.username} (${game.black.rating ?? '—'})',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Result: ${game.result.pgnNotation} • ${game.platform.displayName} • $dateLabel',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Time Control: ${game.timeControl ?? '—'} (${game.timeControlCategory.displayName})'
                  '${game.rated != null ? (game.rated! ? ' • Rated' : ' • Casual') : ''}',
                  style: theme.textTheme.bodySmall,
                ),
                if (game.opening != null || game.eco != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Opening: ${game.eco ?? ''} ${game.opening ?? ''}'.trim(),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
                if (game.metadata.sourceUrl != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Source: ${game.metadata.sourceUrl}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AnalysisControlsCard(game: game, savedAnalysis: savedAnalysis),
          if (savedAnalysis != null) ...[
            const SizedBox(height: AppSpacing.lg),
            AnalysisResultsCard(analysis: savedAnalysis),
          ],
          const SizedBox(height: AppSpacing.lg),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('PGN', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                SelectableText(
                  game.pgn,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
