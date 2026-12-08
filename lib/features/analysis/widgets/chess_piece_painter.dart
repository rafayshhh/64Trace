import 'package:dartchess_webok/dartchess_webok.dart';
import 'package:material_ui/material_ui.dart';

import '../../themes/board_theme.dart';

/// Vector Staunton-inspired chess piece widget rendered natively via [CustomPainter]
/// for crisp scaling across mobile, desktop, Web CanvasKit, and Wasm targets.
class ChessPieceWidget extends StatelessWidget {
  const ChessPieceWidget({
    super.key,
    required this.piece,
    this.size = 44,
    this.pieceTheme = PieceThemePreset.classicStaunton,
  });

  final Piece piece;
  final double size;
  final PieceThemePreset pieceTheme;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ChessPiecePainter(piece: piece, pieceTheme: pieceTheme),
      ),
    );
  }
}

class _ChessPiecePainter extends CustomPainter {
  const _ChessPiecePainter({required this.piece, required this.pieceTheme});

  final Piece piece;
  final PieceThemePreset pieceTheme;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.save();
    canvas.scale(s / 100.0, s / 100.0);

    final isWhite = piece.color == Side.white;
    final (
      fillColor,
      strokeColor,
      accentStroke,
      strokeWidth,
    ) = switch (pieceTheme) {
      PieceThemePreset.classicStaunton => (
        isWhite ? const Color(0xFFF8FAFC) : const Color(0xFF131720),
        isWhite ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
        isWhite ? const Color(0xFF334155) : const Color(0xFF94A3B8),
        3.6,
      ),
      PieceThemePreset.modern => (
        isWhite ? const Color(0xFFFFFFFF) : const Color(0xFF1F2937),
        isWhite ? const Color(0xFF374151) : const Color(0xFFD1D5DB),
        isWhite ? const Color(0xFF6B7280) : const Color(0xFF9CA3AF),
        2.8,
      ),
      PieceThemePreset.minimal => (
        isWhite ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A),
        isWhite ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
        isWhite ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
        2.2,
      ),
      PieceThemePreset.neo => (
        isWhite ? const Color(0xFFF8FAFC) : const Color(0xFF111827),
        isWhite ? const Color(0xFF0F172A) : const Color(0xFFF9FAFB),
        isWhite ? const Color(0xFF1E293B) : const Color(0xFFE5E7EB),
        5.0,
      ),
      PieceThemePreset.tournament => (
        isWhite ? const Color(0xFFFFFBEB) : const Color(0xFF292524),
        isWhite ? const Color(0xFF44403C) : const Color(0xFFE7E5E4),
        isWhite ? const Color(0xFF78716C) : const Color(0xFFA8A29E),
        3.8,
      ),
      PieceThemePreset.glass => (
        isWhite ? const Color(0xCCF8FAFC) : const Color(0xCC1E293B),
        isWhite ? const Color(0xFF38BDF8) : const Color(0xFF7DD3FC),
        isWhite ? const Color(0xFF0284C7) : const Color(0xFFBAE6FD),
        3.0,
      ),
      PieceThemePreset.traceSignature => (
        isWhite ? const Color(0xFFF0FDF4) : const Color(0xFF052E16),
        isWhite ? const Color(0xFF14532D) : const Color(0xFF4ADE80),
        isWhite ? const Color(0xFF16A34A) : const Color(0xFF22C55E),
        3.8,
      ),
    };

    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final strokePaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    final detailPaint = Paint()
      ..color = pieceTheme == PieceThemePreset.minimal
          ? Colors.transparent
          : accentStroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = pieceTheme == PieceThemePreset.minimal ? 0.0 : 2.2
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    switch (piece.role) {
      case Role.pawn:
        _drawPawn(canvas, fillPaint, strokePaint, detailPaint);
      case Role.rook:
        _drawRook(canvas, fillPaint, strokePaint, detailPaint);
      case Role.knight:
        _drawKnight(canvas, fillPaint, strokePaint, detailPaint);
      case Role.bishop:
        _drawBishop(canvas, fillPaint, strokePaint, detailPaint);
      case Role.queen:
        _drawQueen(canvas, fillPaint, strokePaint, detailPaint);
      case Role.king:
        _drawKing(canvas, fillPaint, strokePaint, detailPaint);
    }

    if (pieceTheme == PieceThemePreset.glass) {
      final sheen = Paint()
        ..color = Colors.white.withValues(alpha: isWhite ? 0.35 : 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        const Rect.fromLTWH(32, 24, 36, 36),
        3.4,
        1.4,
        false,
        sheen,
      );
    } else if (pieceTheme == PieceThemePreset.tournament) {
      canvas.drawLine(
        const Offset(24, 83),
        const Offset(76, 83),
        detailPaint..strokeWidth = 2.6,
      );
    } else if (pieceTheme == PieceThemePreset.traceSignature) {
      final dot = Paint()
        ..color = const Color(0xFF22C55E)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(const Offset(50, 79), 2.8, dot);
    }

    canvas.restore();
  }

  void _drawPawn(Canvas canvas, Paint fill, Paint stroke, Paint detail) {
    final body = Path()
      ..moveTo(26, 86)
      ..lineTo(74, 86)
      ..lineTo(70, 76)
      ..quadraticBezierTo(62, 71, 60, 62)
      ..quadraticBezierTo(56, 48, 57, 42)
      ..lineTo(63, 39)
      ..lineTo(37, 39)
      ..lineTo(43, 42)
      ..quadraticBezierTo(44, 48, 40, 62)
      ..quadraticBezierTo(38, 71, 30, 76)
      ..close();

    canvas.drawPath(body, fill);
    canvas.drawPath(body, stroke);

    canvas.drawCircle(const Offset(50, 27), 12, fill);
    canvas.drawCircle(const Offset(50, 27), 12, stroke);

    canvas.drawLine(const Offset(34, 76), const Offset(66, 76), detail);
  }

  void _drawRook(Canvas canvas, Paint fill, Paint stroke, Paint detail) {
    final path = Path()
      ..moveTo(23, 86)
      ..lineTo(77, 86)
      ..lineTo(73, 76)
      ..lineTo(66, 70)
      ..lineTo(65, 36)
      ..lineTo(73, 30)
      ..lineTo(73, 16)
      ..lineTo(63, 16)
      ..lineTo(63, 24)
      ..lineTo(55, 24)
      ..lineTo(55, 16)
      ..lineTo(45, 16)
      ..lineTo(45, 24)
      ..lineTo(37, 24)
      ..lineTo(37, 16)
      ..lineTo(27, 16)
      ..lineTo(27, 30)
      ..lineTo(35, 36)
      ..lineTo(34, 70)
      ..lineTo(27, 76)
      ..close();

    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);
    canvas.drawLine(const Offset(35, 36), const Offset(65, 36), detail);
    canvas.drawLine(const Offset(34, 70), const Offset(66, 70), detail);
  }

  void _drawKnight(Canvas canvas, Paint fill, Paint stroke, Paint detail) {
    final path = Path()
      ..moveTo(24, 86)
      ..lineTo(76, 86)
      ..lineTo(73, 75)
      ..quadraticBezierTo(69, 48, 63, 30)
      ..quadraticBezierTo(59, 17, 46, 15)
      ..lineTo(42, 10)
      ..lineTo(38, 17)
      ..quadraticBezierTo(28, 22, 22, 34)
      ..lineTo(25, 43)
      ..quadraticBezierTo(34, 44, 42, 38)
      ..quadraticBezierTo(46, 48, 34, 62)
      ..quadraticBezierTo(28, 70, 27, 75)
      ..close();

    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);
    canvas.drawCircle(const Offset(35, 28), 2.3, stroke);
    canvas.drawLine(const Offset(29, 76), const Offset(71, 76), detail);
  }

  void _drawBishop(Canvas canvas, Paint fill, Paint stroke, Paint detail) {
    final body = Path()
      ..moveTo(24, 86)
      ..lineTo(76, 86)
      ..lineTo(72, 76)
      ..quadraticBezierTo(64, 71, 61, 62)
      ..quadraticBezierTo(70, 44, 58, 28)
      ..quadraticBezierTo(53, 22, 50, 20)
      ..quadraticBezierTo(47, 22, 42, 28)
      ..quadraticBezierTo(30, 44, 39, 62)
      ..quadraticBezierTo(36, 71, 28, 76)
      ..close();

    canvas.drawPath(body, fill);
    canvas.drawPath(body, stroke);

    canvas.drawCircle(const Offset(50, 14), 5.5, fill);
    canvas.drawCircle(const Offset(50, 14), 5.5, stroke);

    canvas.drawLine(const Offset(43, 43), const Offset(57, 43), detail);
    canvas.drawLine(const Offset(50, 36), const Offset(50, 50), detail);
    canvas.drawLine(const Offset(36, 65), const Offset(64, 65), detail);
  }

  void _drawQueen(Canvas canvas, Paint fill, Paint stroke, Paint detail) {
    final body = Path()
      ..moveTo(23, 86)
      ..lineTo(77, 86)
      ..lineTo(72, 75)
      ..lineTo(66, 65)
      ..lineTo(80, 30)
      ..lineTo(62, 46)
      ..lineTo(64, 22)
      ..lineTo(50, 44)
      ..lineTo(36, 22)
      ..lineTo(38, 46)
      ..lineTo(20, 30)
      ..lineTo(34, 65)
      ..lineTo(28, 75)
      ..close();

    canvas.drawPath(body, fill);
    canvas.drawPath(body, stroke);

    for (final tip in const [
      Offset(20, 28),
      Offset(36, 20),
      Offset(50, 17),
      Offset(64, 20),
      Offset(80, 28),
    ]) {
      canvas.drawCircle(tip, 4.2, fill);
      canvas.drawCircle(tip, 4.2, stroke);
    }
    canvas.drawLine(const Offset(33, 66), const Offset(67, 66), detail);
    canvas.drawLine(const Offset(29, 76), const Offset(71, 76), detail);
  }

  void _drawKing(Canvas canvas, Paint fill, Paint stroke, Paint detail) {
    canvas.drawLine(const Offset(50, 8), const Offset(50, 24), stroke);
    canvas.drawLine(const Offset(43, 14), const Offset(57, 14), stroke);

    final body = Path()
      ..moveTo(23, 86)
      ..lineTo(77, 86)
      ..lineTo(73, 75)
      ..lineTo(66, 65)
      ..quadraticBezierTo(82, 48, 73, 33)
      ..quadraticBezierTo(64, 25, 55, 34)
      ..lineTo(50, 24)
      ..lineTo(45, 34)
      ..quadraticBezierTo(36, 25, 27, 33)
      ..quadraticBezierTo(18, 48, 34, 65)
      ..lineTo(27, 75)
      ..close();

    canvas.drawPath(body, fill);
    canvas.drawPath(body, stroke);
    canvas.drawLine(const Offset(34, 65), const Offset(66, 65), detail);
    canvas.drawLine(const Offset(29, 76), const Offset(71, 76), detail);
  }

  @override
  bool shouldRepaint(covariant _ChessPiecePainter oldDelegate) {
    return oldDelegate.piece != piece || oldDelegate.pieceTheme != pieceTheme;
  }
}
