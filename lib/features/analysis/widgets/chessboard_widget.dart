import 'dart:math' as math;

import 'package:dartchess_webok/dartchess_webok.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_motion.dart';
import '../../../app/theme/app_tokens.dart';
import '../../themes/board_theme.dart';
import 'chess_piece_painter.dart';

/// Read-only interactive chessboard synchronized with analyzed positions and PV lines.
///
/// Tapping a piece highlights its legal target squares via `dartchess_webok` for
/// visual inspection without mutating [fen] or the underlying game.
class ChessboardWidget extends StatelessWidget {
  const ChessboardWidget({
    super.key,
    required this.fen,
    this.flipped = false,
    this.lastMoveUci,
    this.bestMoveArrowUci,
    this.isVariationMode = false,
    this.selectedSquare,
    this.onSquareTap,
    this.allowSideToMoveInteraction = false,
    this.onLegalMoveSelected,
    this.boardTheme = BoardThemePreset.traceSignature,
    this.pieceTheme = PieceThemePreset.classicStaunton,
    this.showCoordinates = true,
    this.showLegalMoves = true,
    this.highlightLastMove = true,
    this.highlightSelectedSquare = true,
    this.animatePieces = true,
  });

  final String fen;
  final bool flipped;
  final String? lastMoveUci;
  final String? bestMoveArrowUci;
  final bool isVariationMode;
  final Square? selectedSquare;
  final ValueChanged<Square>? onSquareTap;
  final BoardThemePreset boardTheme;
  final PieceThemePreset pieceTheme;
  final bool showCoordinates;
  final bool showLegalMoves;
  final bool highlightLastMove;
  final bool highlightSelectedSquare;
  final bool animatePieces;

  /// When true alongside [onLegalMoveSelected], restricts piece selection and
  /// move submission strictly to legal moves for the side to move in [fen].
  final bool allowSideToMoveInteraction;
  final ValueChanged<NormalMove>? onLegalMoveSelected;

  @override
  Widget build(BuildContext context) {
    final Position? position = _tryParsePosition(fen);
    final Board board = position?.board ?? _tryParseBoard(fen) ?? Board.empty;

    final lastMove = lastMoveUci != null ? Move.fromUci(lastMoveUci!) : null;
    final lastFrom = lastMove is NormalMove ? lastMove.from : null;
    final lastTo = lastMove?.to;

    final selectedPiece = selectedSquare != null
        ? board.pieceAt(selectedSquare!)
        : null;
    final canMoveFromSelected =
        position != null &&
        selectedSquare != null &&
        (!allowSideToMoveInteraction ||
            (selectedPiece != null && selectedPiece.color == position.turn));
    final legalTargets = canMoveFromSelected
        ? position.legalMovesOf(selectedSquare!)
        : SquareSet.empty;

    Square? checkKingSquare;
    if (position != null && position.isCheck) {
      checkKingSquare = position.board.kingOf(position.turn);
    }

    final arrowMove = bestMoveArrowUci != null
        ? Move.fromUci(bestMoveArrowUci!)
        : null;

    return RepaintBoundary(
      child: Semantics(
        label:
            'Chessboard${flipped ? ' oriented from Black perspective' : ' oriented from White perspective'}'
            '${isVariationMode ? ', showing engine variation' : ''}',
        child: AspectRatio(
          aspectRatio: 1,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.sm),
              border: Border.all(
                color: isVariationMode
                    ? AppColors.info
                    : AppColors.borderStrong,
                width: isVariationMode ? 2 : 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final boardSize = constraints.biggest.shortestSide;
                final squareSize = boardSize / 8.0;

                return Stack(
                  children: [
                    GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      padding: EdgeInsets.zero,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 8,
                          ),
                      itemCount: 64,
                      itemBuilder: (context, gridIdx) {
                        final row = gridIdx ~/ 8;
                        final col = gridIdx % 8;
                        final rank = flipped ? row : 7 - row;
                        final file = flipped ? 7 - col : col;
                        final Square sq = rank * 8 + file;

                        final isLightSquare = (rank + file).isOdd;
                        final piece = board.pieceAt(sq);
                        final isLastSquare =
                            highlightLastMove &&
                            (sq == lastFrom || sq == lastTo);
                        final isSelected =
                            highlightSelectedSquare && sq == selectedSquare;
                        final isLegalDot =
                            showLegalMoves && legalTargets.has(sq);
                        final isInCheck = sq == checkKingSquare;

                        final baseColor = isLightSquare
                            ? boardTheme.lightSquare
                            : boardTheme.darkSquare;
                        final coordColor = isLightSquare
                            ? boardTheme.lightCoord
                            : boardTheme.darkCoord;

                        Color? highlightOverlay;
                        if (isSelected) {
                          highlightOverlay = boardTheme.selectedSquareHighlight;
                        } else if (isLastSquare) {
                          highlightOverlay = isVariationMode
                              ? const Color(0x5538BDF8)
                              : boardTheme.lastMoveHighlight;
                        }

                        final showRankCoord = showCoordinates && col == 0;
                        final showFileCoord = showCoordinates && row == 7;
                        final rankLabel = '${rank + 1}';
                        final fileLabel = String.fromCharCode(
                          'a'.codeUnitAt(0) + file,
                        );

                        final canAcceptTap =
                            onSquareTap != null || onLegalMoveSelected != null;

                        return GestureDetector(
                          key: ValueKey('square_$sq'),
                          behavior: HitTestBehavior.opaque,
                          onTap: canAcceptTap
                              ? () => _handleSquareTap(
                                  context: context,
                                  sq: sq,
                                  position: position,
                                  legalTargets: legalTargets,
                                )
                              : null,
                          child: Container(
                            color: baseColor,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (highlightOverlay != null)
                                  ColoredBox(color: highlightOverlay),
                                if (isInCheck)
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: RadialGradient(
                                        colors: [
                                          AppColors.error.withValues(
                                            alpha: 0.78,
                                          ),
                                          AppColors.error.withValues(
                                            alpha: 0.0,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                if (showRankCoord)
                                  Positioned(
                                    top: 2,
                                    left: 3,
                                    child: Text(
                                      rankLabel,
                                      style: TextStyle(
                                        fontSize: (squareSize * 0.21).clamp(
                                          8,
                                          11,
                                        ),
                                        fontWeight: FontWeight.w700,
                                        color: coordColor,
                                        height: 1.0,
                                      ),
                                    ),
                                  ),
                                if (showFileCoord)
                                  Positioned(
                                    bottom: 2,
                                    right: 3,
                                    child: Text(
                                      fileLabel,
                                      style: TextStyle(
                                        fontSize: (squareSize * 0.21).clamp(
                                          8,
                                          11,
                                        ),
                                        fontWeight: FontWeight.w700,
                                        color: coordColor,
                                        height: 1.0,
                                      ),
                                    ),
                                  ),
                                if (piece != null)
                                  Center(
                                    child:
                                        animatePieces &&
                                            lastFrom != null &&
                                            sq == lastTo
                                        ? TweenAnimationBuilder<Offset>(
                                            key: ValueKey('${fen}_$sq'),
                                            tween: Tween<Offset>(
                                              begin: Offset(
                                                ((flipped
                                                            ? 7 - (lastFrom & 7)
                                                            : (lastFrom & 7)) -
                                                        col)
                                                    .toDouble(),
                                                ((flipped
                                                            ? (lastFrom >> 3)
                                                            : 7 -
                                                                  (lastFrom >>
                                                                      3)) -
                                                        row)
                                                    .toDouble(),
                                              ),
                                              end: Offset.zero,
                                            ),
                                            duration: AppMotion.short,
                                            curve: AppMotion.standardCurve,
                                            builder: (context, offset, child) {
                                              return Transform.translate(
                                                offset: Offset(
                                                  offset.dx * squareSize,
                                                  offset.dy * squareSize,
                                                ),
                                                child: child,
                                              );
                                            },
                                            child: ChessPieceWidget(
                                              piece: piece,
                                              size: squareSize * 0.84,
                                              pieceTheme: pieceTheme,
                                            ),
                                          )
                                        : ChessPieceWidget(
                                            piece: piece,
                                            size: squareSize * 0.84,
                                            pieceTheme: pieceTheme,
                                          ),
                                  ),
                                if (isLegalDot)
                                  Center(
                                    child: piece == null
                                        ? Container(
                                            width: squareSize * 0.28,
                                            height: squareSize * 0.28,
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(
                                                alpha: 0.28,
                                              ),
                                              shape: BoxShape.circle,
                                            ),
                                          )
                                        : Container(
                                            width: squareSize * 0.88,
                                            height: squareSize * 0.88,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: Colors.black.withValues(
                                                  alpha: 0.34,
                                                ),
                                                width: math.max(
                                                  2.0,
                                                  squareSize * 0.08,
                                                ),
                                              ),
                                            ),
                                          ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    if (arrowMove is NormalMove)
                      IgnorePointer(
                        child: CustomPaint(
                          size: Size(boardSize, boardSize),
                          painter: _BoardArrowPainter(
                            from: arrowMove.from,
                            to: arrowMove.to,
                            flipped: flipped,
                            color: isVariationMode
                                ? const Color(0xCC38BDF8)
                                : const Color(0xCC22C55E),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleSquareTap({
    required BuildContext context,
    required Square sq,
    required Position? position,
    required SquareSet legalTargets,
  }) async {
    if (allowSideToMoveInteraction &&
        onLegalMoveSelected != null &&
        position != null &&
        selectedSquare != null &&
        legalTargets.has(sq)) {
      final fromSq = selectedSquare!;
      final promoProbe = NormalMove(
        from: fromSq,
        to: sq,
        promotion: Role.queen,
      );
      if (position.isLegal(promoProbe)) {
        final chosenRole = await _showPromotionPicker(context, position.turn);
        if (chosenRole != null) {
          onLegalMoveSelected!(
            NormalMove(from: fromSq, to: sq, promotion: chosenRole),
          );
        }
        return;
      }

      final normalMove = NormalMove(from: fromSq, to: sq);
      if (position.isLegal(normalMove)) {
        onLegalMoveSelected!(normalMove);
        return;
      }
    }

    onSquareTap?.call(sq);
  }

  Future<Role?> _showPromotionPicker(BuildContext context, Side side) {
    const roles = [
      (Role.queen, 'Queen'),
      (Role.rook, 'Rook'),
      (Role.bishop, 'Bishop'),
      (Role.knight, 'Knight'),
    ];
    return showDialog<Role>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Choose Promotion Piece'),
        content: Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: roles.map((entry) {
            final (role, label) = entry;
            return InkWell(
              key: ValueKey('promote_${role.name}'),
              borderRadius: BorderRadius.circular(AppRadii.sm),
              onTap: () => Navigator.of(ctx).pop(role),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ChessPieceWidget(
                      piece: Piece(color: side, role: role),
                      size: 36,
                    ),
                    const SizedBox(height: 4),
                    Text(label, style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Position? _tryParsePosition(String rawFen) {
    try {
      return Position.setupPosition(Rule.chess, Setup.parseFen(rawFen));
    } catch (_) {
      return null;
    }
  }

  Board? _tryParseBoard(String rawFen) {
    try {
      return Board.parseFen(rawFen.trim().split(' ').first);
    } catch (_) {
      return null;
    }
  }
}

class _BoardArrowPainter extends CustomPainter {
  const _BoardArrowPainter({
    required this.from,
    required this.to,
    required this.flipped,
    required this.color,
  });

  final Square from;
  final Square to;
  final bool flipped;
  final Color color;

  Offset _centerOf(Square sq, double squareSize) {
    final rank = sq ~/ 8;
    final file = sq % 8;
    final col = flipped ? 7 - file : file;
    final row = flipped ? rank : 7 - rank;
    return Offset((col + 0.5) * squareSize, (row + 0.5) * squareSize);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final sqSize = size.shortestSide / 8.0;
    final start = _centerOf(from, sqSize);
    final end = _centerOf(to, sqSize);
    final delta = end - start;
    final dist = delta.distance;
    if (dist < 1) return;

    final dir = delta / dist;
    final headLen = sqSize * 0.34;
    final headHalfWidth = sqSize * 0.22;
    final shaftEnd = end - dir * (headLen * 0.72);

    final shaftPaint = Paint()
      ..color = color
      ..strokeWidth = sqSize * 0.16
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    canvas.drawLine(start, shaftEnd, shaftPaint);

    final perp = Offset(-dir.dy, dir.dx);
    final tip = end;
    final baseCenter = end - dir * headLen;
    final headPath = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(
        baseCenter.dx + perp.dx * headHalfWidth,
        baseCenter.dy + perp.dy * headHalfWidth,
      )
      ..lineTo(
        baseCenter.dx - perp.dx * headHalfWidth,
        baseCenter.dy - perp.dy * headHalfWidth,
      )
      ..close();

    canvas.drawPath(
      headPath,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _BoardArrowPainter oldDelegate) {
    return oldDelegate.from != from ||
        oldDelegate.to != to ||
        oldDelegate.flipped != flipped ||
        oldDelegate.color != color;
  }
}
