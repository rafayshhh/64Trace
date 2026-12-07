import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trace64/app/theme/app_theme.dart';
import 'package:trace64/features/player_explorer/player_explorer_screen.dart';

void main() {
  testWidgets('PlayerExplorerScreen renders empty state and search bar', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const PlayerExplorerScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Player Explorer'), findsOneWidget);
    expect(find.text('Explore Any Public Chess Player'), findsOneWidget);
    expect(find.text('Search'), findsOneWidget);
  });
}
