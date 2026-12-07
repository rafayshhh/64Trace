import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_tokens.dart';
import '../../../data/models/game_result.dart';
import '../models/game_analysis.dart';
import '../models/game_position.dart';
import '../models/game_position_sequence.dart';
import '../models/move_analysis.dart';
import '../models/move_classification.dart';
import 'move_classification_badge.dart';

/// Interactive two-column algebraic move list synchronized with the chessboard.
class MoveListPanel extends StatefulWidget {
  const MoveListPanel({
    super.key,
    required this.sequence,
    required this.selectedPositionIndex,
    required this.onSelectPosition,
    this.analysis,
  });

  final GamePositionSequence? sequence;
  final GameAnalysis? analysis;
  final int selectedPositionIndex;
  final ValueChanged<int> onSelectPosition;

  @override
  State<MoveListPanel> createState() => _MoveListPanelState();
}

class _MoveListPanelState extends State<MoveListPanel> {
  final ScrollController _scrollController = ScrollController();

  @override
  void didUpdateWidget(covariant MoveListPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedPositionIndex != widget.selectedPositionIndex) {
      _scrollToSelected();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToSelected() {
    if (!_scrollController.hasClients) return;
    final rows = _pairRows();
    final idx = widget.selectedPositionIndex;
    final rowIndex = rows.indexWhere(
      (r) =>
          r.whiteMove?.positionIndex == idx ||
          r.blackMove?.positionIndex == idx,
    );
    if (rowIndex < 0) return;
    const estimatedRowHeight = 38.0;
    final targetOffset = (rowIndex * estimatedRowHeight) - 76.0;
    final maxExtent = _scrollController.position.maxScrollExtent;
    final clamped = targetOffset.clamp(0.0, maxExtent);
    _scrollController.animateTo(
      clamped,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  List<_MovePairRow> _pairRows() {
    final seq = widget.sequence;
    if (seq == null || seq.positions.length <= 1) return const [];

    final rows = <_MovePairRow>[];
    _MovePairRow? currentRow;

    for (var i = 1; i < seq.positions.length; i++) {
      final pos = seq.positions[i];
      if (pos.playedBy == PlayerColor.white) {
        if (currentRow != null) {
          rows.add(currentRow);
        }
        currentRow = _MovePairRow(moveNumber: pos.moveNumber, whiteMove: pos);
      } else {
        if (currentRow != null && currentRow.moveNumber == pos.moveNumber) {
          rows.add(
            _MovePairRow(
              moveNumber: currentRow.moveNumber,
              whiteMove: currentRow.whiteMove,
              blackMove: pos,
            ),
          );
          currentRow = null;
        } else {
          if (currentRow != null) {
            rows.add(currentRow);
            currentRow = null;
          }
          rows.add(_MovePairRow(moveNumber: pos.moveNumber, blackMove: pos));
        }
      }
    }
    if (currentRow != null) {
      rows.add(currentRow);
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final rows = _pairRows();
    final moveAnalyses = widget.analysis?.moves ?? const <MoveAnalysis>[];
    final theme = Theme.of(context);

    if (rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Text(
            'No moves available to display.',
            style: theme.textTheme.bodySmall,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Row(
            children: [
              Text('Moves', style: theme.textTheme.titleSmall),
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(AppRadii.sm),
                onTap: () => widget.onSelectPosition(0),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 3,
                  ),
                  child: Text(
                    'Start',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: widget.selectedPositionIndex == 0
                          ? AppColors.accent
                          : AppColors.textSecondary,
                      fontWeight: widget.selectedPositionIndex == 0
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(),
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            itemCount: rows.length,
            itemBuilder: (context, index) {
              final row = rows[index];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    SizedBox(
                      width: 24,
                      child: Text(
                        '${row.moveNumber}.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(
                      child: row.whiteMove != null
                          ? _MoveCell(
                              position: row.whiteMove!,
                              moveAnalysis: _analysisForPly(
                                moveAnalyses,
                                row.whiteMove!.positionIndex,
                              ),
                              isSelected:
                                  widget.selectedPositionIndex ==
                                  row.whiteMove!.positionIndex,
                              onTap: () => widget.onSelectPosition(
                                row.whiteMove!.positionIndex,
                              ),
                            )
                          : const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 8),
                              child: Text(
                                '...',
                                style: TextStyle(color: AppColors.textMuted),
                              ),
                            ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: row.blackMove != null
                          ? _MoveCell(
                              position: row.blackMove!,
                              moveAnalysis: _analysisForPly(
                                moveAnalyses,
                                row.blackMove!.positionIndex,
                              ),
                              isSelected:
                                  widget.selectedPositionIndex ==
                                  row.blackMove!.positionIndex,
                              onTap: () => widget.onSelectPosition(
                                row.blackMove!.positionIndex,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  MoveAnalysis? _analysisForPly(List<MoveAnalysis> moves, int ply) {
    final idx = ply - 1;
    if (idx < 0 || idx >= moves.length) return null;
    return moves[idx];
  }
}

class _MovePairRow {
  const _MovePairRow({
    required this.moveNumber,
    this.whiteMove,
    this.blackMove,
  });

  final int moveNumber;
  final GamePosition? whiteMove;
  final GamePosition? blackMove;
}

class _MoveCell extends StatelessWidget {
  const _MoveCell({
    required this.position,
    required this.isSelected,
    required this.onTap,
    this.moveAnalysis,
  });

  final GamePosition position;
  final MoveAnalysis? moveAnalysis;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final classification = moveAnalysis?.classification;
    final showBadge =
        classification != null &&
        classification != MoveClassification.unknown &&
        classification != MoveClassification.good;

    return Semantics(
      button: true,
      selected: isSelected,
      label:
          '${position.moveLabel}'
          '${classification != null ? ', ${classification.displayName}' : ''}',
      child: Material(
        color: isSelected ? AppColors.accentSubtle : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: isSelected ? AppColors.accent : Colors.transparent,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        position.sanNotation ?? '',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isSelected
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
                if (showBadge) ...[
                  const SizedBox(width: 3),
                  MoveClassificationBadge(
                    classification: classification,
                    compact: true,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
