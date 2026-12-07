import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routing/app_router.dart';
import '../../../app/theme/app_tokens.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../data/models/game_result.dart';
import '../../analysis/models/move_classification.dart';
import '../../analysis/services/evaluation_normalizer.dart';
import '../../analysis/widgets/move_classification_badge.dart';
import '../controllers/training_controllers.dart';
import '../models/training_enums.dart';
import '../models/training_position.dart';
import '../services/mistake_library_service.dart';

class MistakeLibraryScreen extends ConsumerStatefulWidget {
  const MistakeLibraryScreen({super.key});

  @override
  ConsumerState<MistakeLibraryScreen> createState() =>
      _MistakeLibraryScreenState();
}

class _MistakeLibraryScreenState extends ConsumerState<MistakeLibraryScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final allPositions = ref.watch(trainingPositionsProvider);
    final filtered = ref.watch(filteredMistakesProvider);
    final filter = ref.watch(mistakeFilterProvider);
    final openings = ref
        .watch(mistakeLibraryServiceProvider)
        .extractAvailableOpenings(allPositions);

    if (_searchController.text != filter.searchQuery) {
      _searchController.text = filter.searchQuery;
      _searchController.selection = TextSelection.collapsed(
        offset: filter.searchQuery.length,
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to Training Center',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go(AppRoutes.training),
        ),
        title: Text('Mistake Library (${filtered.length})'),
        actions: [
          if (filtered.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.md),
              child: FilledButton.icon(
                onPressed: () {
                  ref
                      .read(trainingSessionControllerProvider.notifier)
                      .startSession(
                        mode: TrainingMode.customReview,
                        explicitPositions: filtered.take(15).toList(),
                      );
                  context.go(AppRoutes.trainingSession);
                },
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: const Text('Train Filtered'),
              ),
            ),
        ],
      ),
      body: allPositions.isEmpty
          ? EmptyStateView(
              icon: Icons.menu_book_outlined,
              title: 'No Recorded Mistakes Yet',
              description: 'Analyze imported games in the Game Analyzer to populate your searchable mistake & missed-opportunity library.',
              action: FilledButton(
                onPressed: () => context.go(AppRoutes.games),
                child: const Text('Go to Games'),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              children: [
                _FilterControlsCard(
                  searchController: _searchController,
                  filter: filter,
                  openings: openings,
                  onChanged: (next) =>
                      ref.read(mistakeFilterProvider.notifier).state = next,
                  onReset: () {
                    _searchController.clear();
                    ref.read(mistakeFilterProvider.notifier).state =
                        const MistakeFilterCriteria();
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
                if (filtered.isEmpty)
                  AppCard(
                    child: EmptyStateView(
                      icon: Icons.filter_alt_off_outlined,
                      title: 'No Matching Positions',
                      description: 'Try clearing one or more filters or changing the search query.',
                      action: OutlinedButton(
                        onPressed: () {
                          _searchController.clear();
                          ref.read(mistakeFilterProvider.notifier).state =
                              const MistakeFilterCriteria();
                        },
                        child: const Text('Reset Filters'),
                      ),
                    ),
                  )
                else
                  ...filtered.map(
                    (pos) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: _MistakeEntryCard(
                        position: pos,
                        onOpenAnalyzer: () => context.push(
                          AppRoutes.analyzerFor(
                            pos.gameId,
                            ply: pos.positionIndex,
                          ),
                          extra: pos.game,
                        ),
                        onPracticeSingle: () {
                          ref
                              .read(trainingSessionControllerProvider.notifier)
                              .startSession(
                                mode: TrainingMode.customReview,
                                explicitPositions: [pos],
                              );
                          context.go(AppRoutes.trainingSession);
                        },
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'All positions reflect original Stockfish analysis (${filtered.length} shown of ${allPositions.length}).',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
    );
  }
}

class _FilterControlsCard extends StatelessWidget {
  const _FilterControlsCard({
    required this.searchController,
    required this.filter,
    required this.openings,
    required this.onChanged,
    required this.onReset,
  });

  final TextEditingController searchController;
  final MistakeFilterCriteria filter;
  final List<String> openings;
  final ValueChanged<MistakeFilterCriteria> onChanged;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    const classOptions = [
      MoveClassification.blunder,
      MoveClassification.mistake,
      MoveClassification.inaccuracy,
      MoveClassification.missedWin,
    ];

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: searchController,
                  decoration: const InputDecoration(
                    hintText:
                        'Search player, opening, move (e.g. Qxe4), or note',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                  onChanged: (q) => onChanged(filter.copyWith(searchQuery: q)),
                ),
              ),
              if (filter.hasActiveFilters) ...[
                const SizedBox(width: AppSpacing.sm),
                TextButton(onPressed: onReset, child: const Text('Reset')),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: classOptions.map((c) {
              final selected = filter.classifications.contains(c);
              return FilterChip(
                label: Text(c.displayName),
                selected: selected,
                onSelected: (val) {
                  final next = {...filter.classifications};
                  if (val) {
                    next.add(c);
                  } else {
                    next.remove(c);
                  }
                  onChanged(filter.copyWith(classifications: next));
                },
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: [
              SizedBox(
                width: 185,
                child: DropdownButtonFormField<GameResult?>(
                  initialValue: filter.result,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Result'),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('All Results')),
                    DropdownMenuItem(
                      value: GameResult.whiteWin,
                      child: Text('White Win (1-0)'),
                    ),
                    DropdownMenuItem(
                      value: GameResult.blackWin,
                      child: Text('Black Win (0-1)'),
                    ),
                    DropdownMenuItem(
                      value: GameResult.draw,
                      child: Text('Draw (1/2-1/2)'),
                    ),
                  ],
                  onChanged: (r) => onChanged(
                    r == null
                        ? filter.copyWith(clearResult: true)
                        : filter.copyWith(result: r),
                  ),
                ),
              ),
              SizedBox(
                width: 185,
                child: DropdownButtonFormField<TimeFilterPeriod>(
                  initialValue: filter.timePeriod,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Time Period'),
                  items: TimeFilterPeriod.values
                      .where((p) => p != TimeFilterPeriod.custom)
                      .map(
                        (p) => DropdownMenuItem(
                          value: p,
                          child: Text(p.displayName),
                        ),
                      )
                      .toList(),
                  onChanged: (p) {
                    if (p != null) onChanged(filter.copyWith(timePeriod: p));
                  },
                ),
              ),
              if (openings.isNotEmpty)
                SizedBox(
                  width: 220,
                  child: DropdownButtonFormField<String?>(
                    initialValue: openings.contains(filter.openingQuery)
                        ? filter.openingQuery
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Opening'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('All Openings'),
                      ),
                      ...openings.map(
                        (o) => DropdownMenuItem(
                          value: o,
                          child: Text(o, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (o) => onChanged(
                      o == null
                          ? filter.copyWith(clearOpeningQuery: true)
                          : filter.copyWith(openingQuery: o),
                    ),
                  ),
                ),
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<MistakeSortOrder>(
                  initialValue: filter.sortOrder,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Sort By'),
                  items: MistakeSortOrder.values
                      .map(
                        (s) => DropdownMenuItem(
                          value: s,
                          child: Text(s.displayName),
                        ),
                      )
                      .toList(),
                  onChanged: (s) {
                    if (s != null) onChanged(filter.copyWith(sortOrder: s));
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MistakeEntryCard extends StatelessWidget {
  const _MistakeEntryCard({
    required this.position,
    required this.onOpenAnalyzer,
    required this.onPracticeSingle,
  });

  final TrainingPosition position;
  final VoidCallback onOpenAnalyzer;
  final VoidCallback onPracticeSingle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final moveLabel = position.playerColor == PlayerColor.white
        ? '${position.moveNumber}. ${position.playedMoveSan}'
        : '${position.moveNumber}... ${position.playedMoveSan}';
    final date = position.gameTimestampUtc.toLocal();
    final dateLabel =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

    final evalBeforeStr = _formatWhiteEval(position.evalBefore);
    final evalAfterStr = _formatWhiteEval(position.evalAfter);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runSpacing: AppSpacing.xs,
            spacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MoveClassificationBadge(
                    classification: position.classification,
                    compact: false,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(moveLabel, style: theme.textTheme.titleMedium),
                ],
              ),
              Text(
                '${position.whiteVsBlackTitle} · ${position.game.result.pgnNotation} · $dateLabel',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: 4,
            children: [
              Text(
                'Eval: $evalBeforeStr -> $evalAfterStr',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (position.centipawnLoss != null)
                Text(
                  'Loss: ${(position.centipawnLoss! / 100.0).toStringAsFixed(2)} (${position.centipawnLoss} cp)',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              Text(
                'Best: ${position.bestMoveSan ?? position.bestMoveUci}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.accent,
                ),
              ),
              if (position.game.opening != null)
                Text(
                  position.game.opening!,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
          if (position.explanation != null &&
              position.explanation!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(position.explanation!, style: theme.textTheme.bodyMedium),
          ],
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: onOpenAnalyzer,
                icon: const Icon(Icons.analytics_outlined, size: 17),
                label: const Text('Open in Analyzer'),
              ),
              FilledButton.icon(
                onPressed: onPracticeSingle,
                icon: const Icon(Icons.play_arrow_rounded, size: 17),
                label: const Text('Practice Position'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _formatWhiteEval(dynamic eval) {
    if (eval.whiteMateIn != null) {
      final m = eval.whiteMateIn as int;
      return m > 0 ? '#+$m' : '#$m';
    }
    final cp = EvaluationNormalizer.toAnchoredScoreCp(eval, PlayerColor.white);
    if (cp == null) return '—';
    final pawns = (cp / 100.0).toStringAsFixed(2);
    return cp >= 0 ? '+$pawns' : pawns;
  }
}
