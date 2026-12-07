import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routing/app_router.dart';
import '../../../app/theme/app_tokens.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../data/models/game_result.dart';
import '../../analysis/widgets/chessboard_widget.dart';
import '../controllers/training_controllers.dart';
import '../models/training_enums.dart';
import '../models/training_position.dart';
import '../models/training_records.dart';

class TrainingSessionScreen extends ConsumerStatefulWidget {
  const TrainingSessionScreen({super.key});

  @override
  ConsumerState<TrainingSessionScreen> createState() =>
      _TrainingSessionScreenState();
}

class _TrainingSessionScreenState extends ConsumerState<TrainingSessionScreen> {
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(trainingSessionControllerProvider);
    final ctrl = ref.read(trainingSessionControllerProvider.notifier);

    if (!session.hasQueue) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Back to Training Center',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => context.go(AppRoutes.training),
          ),
          title: const Text('Training Session'),
        ),
        body: EmptyStateView(
          icon: Icons.school_outlined,
          title: 'No Active Training Queue',
          description: session.statusMessage ?? 'Choose a training mode in the Training Center or select a position from the Mistake Library.',
          action: FilledButton(
            onPressed: () => context.go(AppRoutes.training),
            child: const Text('Back to Training Center'),
          ),
        ),
      );
    }

    if (session.isCompleted && session.completedRecord != null) {
      return _SessionSummaryView(
        record: session.completedRecord!,
        queue: session.queue,
        onTrainAgain: () {
          ctrl.startSession(mode: session.mode, ignoreSchedule: true);
        },
        onViewProgress: () => context.go(AppRoutes.trainingProgress),
        onBackHome: () => context.go(AppRoutes.training),
      );
    }

    final current = session.currentPosition!;
    final isInteractive =
        !session.isEvaluating &&
        !session.revealedSolution &&
        (session.feedback == null || !session.feedback!.outcome.isPass);

    return CallbackShortcuts(
      bindings: {
        if (session.feedback != null || session.revealedSolution)
          const SingleActivator(LogicalKeyboardKey.keyN): ctrl.nextPosition,
      },
      child: Focus(
        focusNode: _focusNode,
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Back to Training Center',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => context.go(AppRoutes.training),
            ),
            title: Text(
              '${session.mode.displayName} · ${session.currentIndex + 1}/${session.queue.length}',
            ),
            actions: [
              TextButton(
                onPressed: ctrl.finishSession,
                child: const Text('Finish'),
              ),
            ],
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isDesktop = constraints.maxWidth >= 960;
              final boardSection = ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ChessboardWidget(
                  fen: session.displayedFen,
                  flipped: current.playerColor == PlayerColor.black,
                  selectedSquare: session.selectedSquare,
                  allowSideToMoveInteraction: isInteractive,
                  onSquareTap: ctrl.selectSquare,
                  onLegalMoveSelected: ctrl.submitCandidateMove,
                  bestMoveArrowUci: session.revealedSolution
                      ? current.bestMoveUci
                      : null,
                ),
              );

              final infoPanel = _TrainingFeedbackPanel(
                session: session,
                position: current,
                onReveal: ctrl.revealSolution,
                onRetry: ctrl.retryCurrentPosition,
                onNext: ctrl.nextPosition,
                onOpenAnalyzer: () => context.push(
                  AppRoutes.analyzerFor(
                    current.gameId,
                    ply: current.positionIndex,
                  ),
                  extra: current.game,
                ),
              );

              if (isDesktop) {
                return Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Center(child: boardSection)),
                      const SizedBox(width: AppSpacing.xl),
                      SizedBox(
                        width: 420,
                        child: SingleChildScrollView(child: infoPanel),
                      ),
                    ],
                  ),
                );
              }

              return ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  Center(child: boardSection),
                  const SizedBox(height: AppSpacing.lg),
                  infoPanel,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TrainingFeedbackPanel extends StatelessWidget {
  const _TrainingFeedbackPanel({
    required this.session,
    required this.position,
    required this.onReveal,
    required this.onRetry,
    required this.onNext,
    required this.onOpenAnalyzer,
  });

  final TrainingSessionState session;
  final TrainingPosition position;
  final VoidCallback onReveal;
  final VoidCallback onRetry;
  final VoidCallback onNext;
  final VoidCallback onOpenAnalyzer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sideLabel = position.playerColor == PlayerColor.white
        ? 'White'
        : 'Black';
    final feedback = session.feedback;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LinearProgressIndicator(
            value: (session.currentIndex + 1) / session.queue.length,
            backgroundColor: AppColors.bgElevated,
            color: AppColors.accent,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Find a stronger move for $sideLabel',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            '${position.whiteVsBlackTitle} · Move ${position.moveNumber}'
            '${position.game.opening != null ? ' · ${position.game.opening}' : ''}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          if (session.isEvaluating)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: AppSpacing.sm),
                  Text('Checking candidate move with engine...'),
                ],
              ),
            )
          else if (feedback == null) ...[
            Text(
              'Tap one of $sideLabel\'s pieces on the board to inspect legal squares, then tap a destination square to play your move.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              onPressed: onReveal,
              icon: const Icon(Icons.visibility_outlined, size: 18),
              label: const Text('Reveal Answer'),
            ),
          ] else ...[
            _OutcomeBanner(feedback: feedback),
            const SizedBox(height: AppSpacing.md),
            Text(feedback.message, style: theme.textTheme.bodyMedium),
            if (session.revealedSolution) ...[
              const SizedBox(height: AppSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.bgElevated,
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Engine Best: ${feedback.expectedBestSan}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.accent,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Played in Game: ${feedback.userOriginalMoveSan} (${position.classification.displayName})',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (feedback.recommendedLineSan.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Recommended Line: ${feedback.recommendedLineSan.join(' ')}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                    if (position.explanation != null &&
                        position.explanation!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        position.explanation!,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                if (!feedback.outcome.isPass && !session.revealedSolution)
                  OutlinedButton(
                    onPressed: onRetry,
                    child: const Text('Try Again'),
                  ),
                if (!session.revealedSolution)
                  OutlinedButton.icon(
                    onPressed: onReveal,
                    icon: const Icon(Icons.visibility_outlined, size: 17),
                    label: const Text('Reveal Answer'),
                  ),
                FilledButton.icon(
                  onPressed: onNext,
                  icon: Icon(
                    session.currentIndex + 1 < session.queue.length
                        ? Icons.arrow_forward_rounded
                        : Icons.check_rounded,
                    size: 18,
                  ),
                  label: Text(
                    session.currentIndex + 1 < session.queue.length
                        ? 'Next Position'
                        : 'Complete Session',
                  ),
                ),
              ],
            ),
            if (session.revealedSolution) ...[
              const SizedBox(height: AppSpacing.sm),
              TextButton.icon(
                onPressed: onOpenAnalyzer,
                icon: const Icon(Icons.analytics_outlined, size: 17),
                label: const Text('Inspect Position in Analyzer'),
              ),
            ],
          ],
          if (session.statusMessage != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              session.statusMessage!,
              style: const TextStyle(color: AppColors.warning, fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }
}

class _OutcomeBanner extends StatelessWidget {
  const _OutcomeBanner({required this.feedback});

  final TrainingFeedback feedback;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (feedback.outcome) {
      TrainingOutcome.correct => (
        AppColors.success,
        Icons.check_circle_rounded,
      ),
      TrainingOutcome.acceptableAlternative => (
        AppColors.info,
        Icons.thumb_up_alt_rounded,
      ),
      TrainingOutcome.incorrect => (AppColors.warning, Icons.refresh_rounded),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              '${feedback.outcome.displayName} · ${feedback.attemptedMoveSan}',
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionSummaryView extends StatelessWidget {
  const _SessionSummaryView({
    required this.record,
    required this.queue,
    required this.onTrainAgain,
    required this.onViewProgress,
    required this.onBackHome,
  });

  final TrainingSessionRecord record;
  final List<TrainingPosition> queue;
  final VoidCallback onTrainAgain;
  final VoidCallback onViewProgress;
  final VoidCallback onBackHome;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final durationSec = (record.totalTimeSpentMs / 1000).round();

    return Scaffold(
      appBar: AppBar(title: const Text('Session Summary')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${record.mode.displayName} Complete',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Positions attempted: ${record.positionsAttempted} of ${queue.length} · Time: ${durationSec}s',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.lg),
                Wrap(
                  spacing: AppSpacing.lg,
                  runSpacing: AppSpacing.md,
                  children: [
                    _SummaryMetric(
                      label: 'Best Moves',
                      value: '${record.correctAttempts}',
                      color: AppColors.success,
                    ),
                    _SummaryMetric(
                      label: 'Playable Alternatives',
                      value: '${record.alternativeAttempts}',
                      color: AppColors.info,
                    ),
                    _SummaryMetric(
                      label: 'Scheduled for Re-Review',
                      value: '${record.incorrectAttempts}',
                      color: AppColors.warning,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    FilledButton(
                      onPressed: onTrainAgain,
                      child: const Text('Train Another Set'),
                    ),
                    OutlinedButton(
                      onPressed: onViewProgress,
                      child: const Text('View Progress'),
                    ),
                    OutlinedButton(
                      onPressed: onBackHome,
                      child: const Text('Back to Training Center'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Reviewed Positions', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          ...queue.map((pos) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Move ${pos.moveNumber}: ${pos.playedMoveSan} -> Best: ${pos.bestMoveSan ?? pos.bestMoveUci}',
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(
                            pos.whiteVsBlackTitle,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.push(
                        AppRoutes.analyzerFor(
                          pos.gameId,
                          ply: pos.positionIndex,
                        ),
                        extra: pos.game,
                      ),
                      child: const Text('Analyze'),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
