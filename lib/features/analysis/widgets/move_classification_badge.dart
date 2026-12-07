import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_tokens.dart';
import '../models/move_classification.dart';

/// Shared color, symbol glyph, and accessible semantics for every [MoveClassification].
class MoveClassificationBadge extends StatelessWidget {
  const MoveClassificationBadge({
    super.key,
    required this.classification,
    this.compact = true,
  });

  final MoveClassification classification;
  final bool compact;

  static ({Color color, String symbol, String label}) styleFor(
    MoveClassification classification,
  ) => switch (classification) {
    MoveClassification.brilliant => (
      color: const Color(0xFF06B6D4),
      symbol: '!!',
      label: 'Brilliant',
    ),
    MoveClassification.great => (
      color: AppColors.info,
      symbol: '!',
      label: 'Great',
    ),
    MoveClassification.best => (
      color: AppColors.success,
      symbol: '★',
      label: 'Best',
    ),
    MoveClassification.excellent => (
      color: const Color(0xFF4ADE80),
      symbol: '+',
      label: 'Excellent',
    ),
    MoveClassification.good => (
      color: AppColors.textSecondary,
      symbol: '•',
      label: 'Good',
    ),
    MoveClassification.inaccuracy => (
      color: AppColors.warning,
      symbol: '?!',
      label: 'Inaccuracy',
    ),
    MoveClassification.mistake => (
      color: const Color(0xFFF97316),
      symbol: '?',
      label: 'Mistake',
    ),
    MoveClassification.blunder => (
      color: AppColors.error,
      symbol: '??',
      label: 'Blunder',
    ),
    MoveClassification.missedWin => (
      color: const Color(0xFFFB7185),
      symbol: '✕',
      label: 'Missed Win',
    ),
    MoveClassification.forced => (
      color: const Color(0xFFA78BFA),
      symbol: '→',
      label: 'Forced',
    ),
    MoveClassification.unknown => (
      color: AppColors.textMuted,
      symbol: '—',
      label: 'Unknown',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final style = styleFor(classification);

    return Semantics(
      label: '${style.label} move (${style.symbol})',
      child: Tooltip(
        message: '${style.label} (${style.symbol})',
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 4 : 8,
            vertical: compact ? 2 : 4,
          ),
          decoration: BoxDecoration(
            color: style.color.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(AppRadii.sm),
            border: Border.all(color: style.color.withValues(alpha: 0.45)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                style.symbol,
                style: TextStyle(
                  fontSize: compact ? 11 : 12,
                  fontWeight: FontWeight.w800,
                  color: style.color,
                  height: 1.1,
                ),
              ),
              if (!compact) ...[
                const SizedBox(width: 5),
                Text(
                  style.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: style.color,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
