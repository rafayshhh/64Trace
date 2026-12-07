import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_tokens.dart';
import '../../../core/widgets/app_card.dart';
import '../../../data/models/chess_game.dart';
import '../controllers/analysis_controller.dart';
import '../controllers/analyzer_session_controller.dart';
import '../models/game_analysis.dart';
import '../models/move_analysis.dart';
import '../models/position_evaluation.dart';
import '../widgets/analyzer_controls_bar.dart';
import '../widgets/chessboard_widget.dart';
import '../widgets/evaluation_bar.dart';
import '../widgets/evaluation_graph.dart';
import '../widgets/game_summary_header.dart';
import '../widgets/move_details_panel.dart';
import '../widgets/move_list_panel.dart';

/// Complete responsive desktop/web & mobile chess game analyzer workspace.
class GameAnalyzerScreen extends ConsumerStatefulWidget {
  const GameAnalyzerScreen({
    super.key,
    required this.game,
    this.initialPositionIndex = 0,
  });

  final ChessGame game;
  final int initialPositionIndex;

  @override
  ConsumerState<GameAnalyzerScreen> createState() => _GameAnalyzerScreenState();
}

enum _MobileSectionTab { moves, details, graph }

class _GameAnalyzerScreenState extends ConsumerState<GameAnalyzerScreen> {
  _MobileSectionTab _mobileTab = _MobileSectionTab.moves;
  final FocusNode _keyboardFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    if (widget.initialPositionIndex > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref
            .read(analyzerSessionProvider(widget.game).notifier)
            .selectPosition(widget.initialPositionIndex);
      });
    }
  }

  @override
  void dispose() {
    _keyboardFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(analyzerSessionProvider(widget.game));
    final sessionCtrl = ref.read(analyzerSessionProvider(widget.game).notifier);
    final savedAnalysis = ref.watch(savedGameAnalysisProvider(widget.game.id));
    final hasCheckpoint = ref.watch(gameHasCheckpointProvider(widget.game.id));

    final selectedMove = _selectedMoveFor(session, savedAnalysis);
    final currentEval = _evaluationFor(session, savedAnalysis);
    final bestMoveArrow = session.isExploringVariation
        ? session.variationNextArrowUci
        : selectedMove?.bestMoveUci;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft):
            sessionCtrl.goToPrevious,
        const SingleActivator(LogicalKeyboardKey.arrowRight):
            sessionCtrl.goToNext,
        const SingleActivator(LogicalKeyboardKey.home): sessionCtrl.goToFirst,
        const SingleActivator(LogicalKeyboardKey.end): sessionCtrl.goToLast,
        const SingleActivator(LogicalKeyboardKey.keyF): sessionCtrl.toggleFlip,
        const SingleActivator(LogicalKeyboardKey.escape):
            sessionCtrl.exitVariation,
      },
      child: Focus(
        focusNode: _keyboardFocusNode,
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              '${widget.game.white.username} vs ${widget.game.black.username}',
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                tooltip: 'Flip board (F)',
                icon: const Icon(Icons.swap_vert_rounded),
                onPressed: sessionCtrl.toggleFlip,
              ),
            ],
          ),
          body: session.replayError != null
              ? _ReplayErrorState(message: session.replayError!)
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final isDesktop = constraints.maxWidth >= 960;
                    if (isDesktop) {
                      return _buildDesktopLayout(
                        context: context,
                        constraints: constraints,
                        session: session,
                        sessionCtrl: sessionCtrl,
                        savedAnalysis: savedAnalysis,
                        hasCheckpoint: hasCheckpoint,
                        selectedMove: selectedMove,
                        currentEval: currentEval,
                        bestMoveArrow: bestMoveArrow,
                      );
                    }
                    return _buildMobileLayout(
                      context: context,
                      constraints: constraints,
                      session: session,
                      sessionCtrl: sessionCtrl,
                      savedAnalysis: savedAnalysis,
                      hasCheckpoint: hasCheckpoint,
                      selectedMove: selectedMove,
                      currentEval: currentEval,
                      bestMoveArrow: bestMoveArrow,
                    );
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildDesktopLayout({
    required BuildContext context,
    required BoxConstraints constraints,
    required AnalyzerSessionState session,
    required AnalyzerSessionController sessionCtrl,
    required GameAnalysis? savedAnalysis,
    required bool hasCheckpoint,
    required MoveAnalysis? selectedMove,
    required PositionEvaluation? currentEval,
    required String? bestMoveArrow,
  }) {
    final leftPanelWidth = (constraints.maxWidth * 0.43).clamp(320.0, 520.0);

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GameSummaryHeader(
                  game: widget.game,
                  analysis: savedAnalysis,
                  totalHalfMoves: session.totalHalfMoves,
                  onSelectCriticalMoment: sessionCtrl.selectPosition,
                ),
                const SizedBox(height: AppSpacing.sm),
                const Divider(),
                const SizedBox(height: AppSpacing.sm),
                AnalyzerControlsBar(
                  game: widget.game,
                  savedAnalysis: savedAnalysis,
                  hasCheckpoint: hasCheckpoint,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Left Panel: Vertical Eval Bar + Chessboard + Nav Toolbar
                SizedBox(
                  width: leftPanelWidth,
                  child: Column(
                    children: [
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, boardBox) {
                            final boardSide =
                                (boardBox.maxHeight < boardBox.maxWidth - 44
                                        ? boardBox.maxHeight
                                        : boardBox.maxWidth - 44)
                                    .clamp(220.0, 520.0);
                            return Center(
                              child: SizedBox(
                                width: boardSide + 42,
                                height: boardSide,
                                child: Row(
                                  children: [
                                    SizedBox(
                                      height: boardSide,
                                      child: EvaluationBar(
                                        evaluation: currentEval,
                                        flipped: session.flipped,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    SizedBox(
                                      width: boardSide,
                                      height: boardSide,
                                      child: ChessboardWidget(
                                        fen: session.displayedFen,
                                        flipped: session.flipped,
                                        lastMoveUci:
                                            session.displayedLastMoveUci,
                                        bestMoveArrowUci: bestMoveArrow,
                                        isVariationMode:
                                            session.isExploringVariation,
                                        selectedSquare: session.selectedSquare,
                                        onSquareTap: sessionCtrl.selectSquare,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _BoardNavControls(
                        session: session,
                        sessionCtrl: sessionCtrl,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),

                // Right Panel: Move List + Move Details + Evaluation Graph
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 6,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              flex: 6,
                              child: AppCard(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                child: MoveListPanel(
                                  sequence: session.sequence,
                                  analysis: savedAnalysis,
                                  selectedPositionIndex:
                                      session.selectedPositionIndex,
                                  onSelectPosition: sessionCtrl.selectPosition,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              flex: 5,
                              child: AppCard(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                child: SingleChildScrollView(
                                  child: MoveDetailsPanel(
                                    session: session,
                                    selectedMoveAnalysis: selectedMove,
                                    selectedPosition:
                                        session.currentMainlinePosition,
                                    onExploreVariation: () =>
                                        _triggerExploreVariation(
                                          session,
                                          sessionCtrl,
                                          selectedMove,
                                        ),
                                    onStepVariationBackward:
                                        sessionCtrl.stepVariationBackward,
                                    onStepVariationForward:
                                        sessionCtrl.stepVariationForward,
                                    onExitVariation: sessionCtrl.exitVariation,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppCard(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: EvaluationGraph(
                          analysis: savedAnalysis,
                          selectedPositionIndex: session.selectedPositionIndex,
                          onSelectPosition: sessionCtrl.selectPosition,
                          height: 140,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileLayout({
    required BuildContext context,
    required BoxConstraints constraints,
    required AnalyzerSessionState session,
    required AnalyzerSessionController sessionCtrl,
    required GameAnalysis? savedAnalysis,
    required bool hasCheckpoint,
    required MoveAnalysis? selectedMove,
    required PositionEvaluation? currentEval,
    required String? bestMoveArrow,
  }) {
    final boardSide = (constraints.maxWidth - AppSpacing.lg * 2 - 42).clamp(
      200.0,
      constraints.maxHeight * 0.44,
    );

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        // Compact Horizontal Eval Indicator + Board centered at top
        Center(
          child: SizedBox(
            width: boardSide + 42,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  height: boardSide,
                  child: EvaluationBar(
                    evaluation: currentEval,
                    flipped: session.flipped,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                SizedBox(
                  width: boardSide,
                  height: boardSide,
                  child: ChessboardWidget(
                    fen: session.displayedFen,
                    flipped: session.flipped,
                    lastMoveUci: session.displayedLastMoveUci,
                    bestMoveArrowUci: bestMoveArrow,
                    isVariationMode: session.isExploringVariation,
                    selectedSquare: session.selectedSquare,
                    onSquareTap: sessionCtrl.selectSquare,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _BoardNavControls(session: session, sessionCtrl: sessionCtrl),
        const SizedBox(height: AppSpacing.sm),

        // Compact Status & Controls Strip
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: AnalyzerControlsBar(
            game: widget.game,
            savedAnalysis: savedAnalysis,
            hasCheckpoint: hasCheckpoint,
            compact: true,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        SegmentedButton<_MobileSectionTab>(
          segments: const [
            ButtonSegment(
              value: _MobileSectionTab.moves,
              label: Text('Moves'),
              icon: Icon(Icons.format_list_numbered_rounded, size: 16),
            ),
            ButtonSegment(
              value: _MobileSectionTab.details,
              label: Text('Details'),
              icon: Icon(Icons.insights_rounded, size: 16),
            ),
            ButtonSegment(
              value: _MobileSectionTab.graph,
              label: Text('Graph'),
              icon: Icon(Icons.show_chart_rounded, size: 16),
            ),
          ],
          selected: {_mobileTab},
          onSelectionChanged: (next) => setState(() => _mobileTab = next.first),
        ),
        const SizedBox(height: AppSpacing.sm),

        if (_mobileTab == _MobileSectionTab.moves) ...[
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: SizedBox(
              height: 240,
              child: MoveListPanel(
                sequence: session.sequence,
                analysis: savedAnalysis,
                selectedPositionIndex: session.selectedPositionIndex,
                onSelectPosition: sessionCtrl.selectPosition,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: MoveDetailsPanel(
              session: session,
              selectedMoveAnalysis: selectedMove,
              selectedPosition: session.currentMainlinePosition,
              onExploreVariation: () =>
                  _triggerExploreVariation(session, sessionCtrl, selectedMove),
              onStepVariationBackward: sessionCtrl.stepVariationBackward,
              onStepVariationForward: sessionCtrl.stepVariationForward,
              onExitVariation: sessionCtrl.exitVariation,
            ),
          ),
        ] else if (_mobileTab == _MobileSectionTab.details) ...[
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: MoveDetailsPanel(
              session: session,
              selectedMoveAnalysis: selectedMove,
              selectedPosition: session.currentMainlinePosition,
              onExploreVariation: () =>
                  _triggerExploreVariation(session, sessionCtrl, selectedMove),
              onStepVariationBackward: sessionCtrl.stepVariationBackward,
              onStepVariationForward: sessionCtrl.stepVariationForward,
              onExitVariation: sessionCtrl.exitVariation,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: GameSummaryHeader(
              game: widget.game,
              analysis: savedAnalysis,
              totalHalfMoves: session.totalHalfMoves,
              onSelectCriticalMoment: sessionCtrl.selectPosition,
              compact: true,
            ),
          ),
        ] else ...[
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: EvaluationGraph(
              analysis: savedAnalysis,
              selectedPositionIndex: session.selectedPositionIndex,
              onSelectPosition: sessionCtrl.selectPosition,
              height: 170,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: GameSummaryHeader(
              game: widget.game,
              analysis: savedAnalysis,
              totalHalfMoves: session.totalHalfMoves,
              onSelectCriticalMoment: sessionCtrl.selectPosition,
              compact: true,
            ),
          ),
        ],
      ],
    );
  }

  MoveAnalysis? _selectedMoveFor(
    AnalyzerSessionState session,
    GameAnalysis? analysis,
  ) {
    if (analysis == null || session.selectedPositionIndex <= 0) return null;
    final idx = session.selectedPositionIndex - 1;
    if (idx < 0 || idx >= analysis.moves.length) return null;
    return analysis.moves[idx];
  }

  PositionEvaluation? _evaluationFor(
    AnalyzerSessionState session,
    GameAnalysis? analysis,
  ) {
    if (analysis == null || analysis.moves.isEmpty) return null;
    final posIdx = session.isExploringVariation
        ? (session.variationSourcePositionIndex ??
              session.selectedPositionIndex)
        : session.selectedPositionIndex;
    if (posIdx == 0) return analysis.moves.first.evalBefore;
    final idx = posIdx - 1;
    if (idx >= 0 && idx < analysis.moves.length) {
      return analysis.moves[idx].evalAfter;
    }
    return null;
  }

  void _triggerExploreVariation(
    AnalyzerSessionState session,
    AnalyzerSessionController sessionCtrl,
    MoveAnalysis? selectedMove,
  ) {
    if (selectedMove == null || session.selectedPositionIndex <= 0) return;
    final pv = selectedMove.principalVariation.isNotEmpty
        ? selectedMove.principalVariation
        : (selectedMove.bestMoveUci != null
              ? [selectedMove.bestMoveUci!]
              : const <String>[]);
    if (pv.isEmpty) return;
    sessionCtrl.enterVariation(
      branchFromPositionIndex: session.selectedPositionIndex - 1,
      pvUci: pv,
    );
  }
}

class _BoardNavControls extends StatelessWidget {
  const _BoardNavControls({required this.session, required this.sessionCtrl});

  final AnalyzerSessionState session;
  final AnalyzerSessionController sessionCtrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton(
            tooltip: 'First position (Home)',
            icon: const Icon(Icons.first_page_rounded),
            onPressed: session.canGoBack ? sessionCtrl.goToFirst : null,
          ),
          IconButton(
            tooltip: 'Previous move (Left Arrow)',
            icon: const Icon(Icons.chevron_left_rounded),
            onPressed: session.canGoBack ? sessionCtrl.goToPrevious : null,
          ),
          Text(
            session.isExploringVariation
                ? 'Var ${session.variationPlyIndex}/${session.variationMovesUci.length}'
                : '${session.selectedPositionIndex}/${session.totalHalfMoves}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          IconButton(
            tooltip: 'Next move (Right Arrow)',
            icon: const Icon(Icons.chevron_right_rounded),
            onPressed: session.canGoForward ? sessionCtrl.goToNext : null,
          ),
          IconButton(
            tooltip: 'Last position (End)',
            icon: const Icon(Icons.last_page_rounded),
            onPressed: session.canGoForward ? sessionCtrl.goToLast : null,
          ),
        ],
      ),
    );
  }
}

class _ReplayErrorState extends StatelessWidget {
  const _ReplayErrorState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: AppCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 40,
                color: AppColors.error,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Unable to Replay PGN',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(message, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}
