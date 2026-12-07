import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trace64/app/theme/app_theme.dart';
import 'package:trace64/features/analysis/widgets/chessboard_widget.dart';
import 'package:trace64/features/themes/board_theme.dart';
import 'package:trace64/features/themes/board_theme_screen.dart';

void main() {
  test('BoardCustomization serializes and deserializes cleanly', () {
    const custom = BoardCustomization(
      boardTheme: BoardThemePreset.ocean,
      pieceTheme: PieceThemePreset.neo,
      showCoordinates: false,
    );
    final decoded = BoardCustomization.fromJsonString(custom.toJsonString());
    expect(decoded.boardTheme, BoardThemePreset.ocean);
    expect(decoded.pieceTheme, PieceThemePreset.neo);
    expect(decoded.showCoordinates, isFalse);
  });

  testWidgets('BoardThemeScreen renders live preview and switches theme', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const BoardThemeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ChessboardWidget), findsOneWidget);
    expect(find.text('Tournament Walnut'), findsOneWidget);

    await tester.tap(find.text('Tournament Walnut'));
    await tester.pumpAndSettle();
    expect(find.byType(ChessboardWidget), findsOneWidget);
  });
}
