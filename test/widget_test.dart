import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/app/routing/app_router.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/features/accounts/account_controller.dart';
import 'package:trace64/features/imports/import_controller.dart';
import 'package:trace64/main.dart';

void main() {
  testWidgets('Trace64App renders Overview and navigates across destinations', (
    WidgetTester tester,
  ) async {
    appRouter.go(AppRoutes.overview);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          themeModeProvider.overrideWith((ref) => ThemeMode.dark),
          accountsControllerProvider.overrideWith(
            (ref) => _FakeAccountsController(),
          ),
          gamesListProvider.overrideWithValue(const []),
        ],
        child: const Trace64App(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Every game leaves a trace.'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome to 64Trace'), findsOneWidget);
    expect(find.text('Not connected'), findsNWidgets(2));

    await tester.tap(find.text('Games').first);
    await tester.pumpAndSettle();
    expect(find.text('No games imported yet'), findsOneWidget);

    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();
    expect(find.text('Linked Accounts'), findsOneWidget);
  });
}

class _FakeAccountsController extends StateNotifier<AccountsState>
    implements AccountsController {
  _FakeAccountsController() : super(const AccountsState());

  @override
  Future<void> clearAllLocalData() async {
    state = const AccountsState();
  }

  @override
  Future<bool> connect(ChessPlatform platform, String username) async => true;

  @override
  Future<void> disconnect(ChessPlatform platform) async {}
}
