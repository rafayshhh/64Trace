import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_tokens.dart';
import '../models/yearly_recap.dart';
import '../services/recap_card_export_service.dart';
import 'yearly_contribution_heatmap.dart';

enum RecapCardKind {
  overallStats,
  ratingJourney,
  contributionGraph,
  favoriteOpening,
  highlights,
  trainingAchievements;

  String get title => switch (this) {
    RecapCardKind.overallStats => 'Overall Yearly Stats',
    RecapCardKind.ratingJourney => 'Rating Journey',
    RecapCardKind.contributionGraph => 'Contribution Graph',
    RecapCardKind.favoriteOpening => 'Favorite Opening',
    RecapCardKind.highlights => 'Chess Highlights',
    RecapCardKind.trainingAchievements => 'Training Achievements',
  };
}

class RecapShareCardPreviewDialog extends StatefulWidget {
  const RecapShareCardPreviewDialog({
    super.key,
    required this.report,
    required this.kind,
  });

  final YearlyRecapReport report;
  final RecapCardKind kind;

  @override
  State<RecapShareCardPreviewDialog> createState() =>
      _RecapShareCardPreviewDialogState();
}

class _RecapShareCardPreviewDialogState
    extends State<RecapShareCardPreviewDialog> {
  final GlobalKey _boundaryKey = GlobalKey();
  bool _exporting = false;
  String? _statusMessage;

  Future<void> _exportPng() async {
    setState(() {
      _exporting = true;
      _statusMessage = null;
    });
    try {
      final result = await RecapCardExportService.exportBoundaryToPng(
        boundaryKey: _boundaryKey,
        filename: '64trace-recap-${widget.report.year}-${widget.kind.name}.png',
      );
      if (mounted) {
        setState(() {
          _exporting = false;
          _statusMessage = result;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _exporting = false;
          _statusMessage = 'Export failed: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${widget.kind.title} (${widget.report.year})'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RepaintBoundary(
              key: _boundaryKey,
              child: RecapShareCardView(
                report: widget.report,
                kind: widget.kind,
              ),
            ),
            if (_statusMessage != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                _statusMessage!,
                style: const TextStyle(fontSize: 12, color: AppColors.accent),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        FilledButton.icon(
          onPressed: _exporting ? null : _exportPng,
          icon: const Icon(Icons.download_rounded, size: 18),
          label: Text(_exporting ? 'Exporting...' : 'Export PNG'),
        ),
      ],
    );
  }
}

/// Branded, privacy-safe shareable recap card (excludes account IDs, emails,
/// and private details).
class RecapShareCardView extends StatelessWidget {
  const RecapShareCardView({
    super.key,
    required this.report,
    required this.kind,
  });

  final YearlyRecapReport report;
  final RecapCardKind kind;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 340,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F172A), Color(0xFF111827)],
        ),
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '64Trace',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.accent,
                  letterSpacing: 0.5,
                ),
              ),
              Text(
                '${report.year} RECAP',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            kind.title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _buildBody(),
          const SizedBox(height: AppSpacing.lg),
          const Text(
            'Generated locally by 64Trace',
            style: TextStyle(fontSize: 10, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    switch (kind) {
      case RecapCardKind.overallStats:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _CardStatRow('Games Played', '${report.totalGames}'),
            _CardStatRow(
              'Record',
              '${report.wins}W · ${report.losses}L · ${report.draws}D',
            ),
            _CardStatRow(
              'Win Rate',
              '${(report.winRate * 100).toStringAsFixed(1)}%',
            ),
            _CardStatRow('Playing Days', '${report.totalPlayingDays}'),
          ],
        );

      case RecapCardKind.ratingJourney:
        final cc = report.chessComRating;
        final li = report.lichessRating;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _CardStatRow(
              'Chess.com Peak',
              cc.highestRating?.toString() ?? 'No data',
            ),
            _CardStatRow(
              'Chess.com Delta',
              cc.periodDelta != null
                  ? '${cc.periodDelta! >= 0 ? '+' : ''}${cc.periodDelta}'
                  : '—',
            ),
            _CardStatRow(
              'Lichess Peak',
              li.highestRating?.toString() ?? 'No data',
            ),
            _CardStatRow(
              'Lichess Delta',
              li.periodDelta != null
                  ? '${li.periodDelta! >= 0 ? '+' : ''}${li.periodDelta}'
                  : '—',
            ),
          ],
        );

      case RecapCardKind.contributionGraph:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            YearlyContributionHeatmap(
              year: report.year,
              dailyCounts: report.dailyCounts,
            ),
            const SizedBox(height: AppSpacing.sm),
            _CardStatRow('Active Days', '${report.totalPlayingDays}'),
            _CardStatRow('Longest Streak', '${report.longestActiveStreak}d'),
          ],
        );

      case RecapCardKind.favoriteOpening:
        final op = report.mostPlayedOpening;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              op?.normalizedName ?? 'No opening data',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(height: 8),
            if (op != null) ...[
              _CardStatRow('Games', '${op.gamesCount}'),
              _CardStatRow('Win Rate', '${(op.winRate * 100).round()}%'),
            ],
          ],
        );

      case RecapCardKind.highlights:
        if (report.highlights.isEmpty) {
          return const Text(
            'Play and analyze more games to unlock highlights.',
            style: TextStyle(color: AppColors.textSecondary),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: report.highlights
              .take(4)
              .map((h) => _CardStatRow(h.title, h.value))
              .toList(),
        );

      case RecapCardKind.trainingAchievements:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _CardStatRow(
              'Training Sessions',
              '${report.trainingSessionsCount}',
            ),
            _CardStatRow(
              'Positions Practiced',
              '${report.trainingAttemptsCount}',
            ),
            _CardStatRow('Solved Correctly', '${report.trainingSolvedCount}'),
            _CardStatRow('Games Analyzed', '${report.analyzedGamesCount}'),
          ],
        );
    }
  }
}

class _CardStatRow extends StatelessWidget {
  const _CardStatRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
