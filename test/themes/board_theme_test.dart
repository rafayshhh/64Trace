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
      boardTheme: BoardThemePreset.blue,
      pieceTheme: PieceThemePreset.neo,
      showCoordinates: false,
    );
    final decoded = BoardCustomization.fromJsonString(custom.toJsonString());
    expect(decoded.boardTheme, BoardThemePreset.blue);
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

    await tester.scrollUntilVisible(
      find.byType(ChessboardWidget),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(ChessboardWidget), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Walnut'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Walnut'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byType(ChessboardWidget),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(ChessboardWidget), findsOneWidget);
  });
}
