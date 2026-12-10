import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_tokens.dart';
import '../../data/models/linked_account.dart';
import '../accounts/account_controller.dart';
import 'import_controller.dart';

Future<void> showImportGamesSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.lg)),
    ),
    builder: (context) => const _ImportGamesSheet(),
  );
}

class _ImportGamesSheet extends ConsumerStatefulWidget {
  const _ImportGamesSheet();

  @override
  ConsumerState<_ImportGamesSheet> createState() => _ImportGamesSheetState();
}

class _ImportGamesSheetState extends ConsumerState<_ImportGamesSheet> {
  ImportScope _scope = ImportScope.recent;

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsControllerProvider);
    final importState = ref.watch(importControllerProvider);
    final controller = ref.read(importControllerProvider.notifier);
    final theme = Theme.of(context);

    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Import Public Games', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Imports recent games first and deduplicates automatically.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.lg),

            if (importState.isRunning) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: AppSpacing.md),
              Text(
                importState.statusMessage ?? 'Importing...',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                onPressed: importState.status == ImportStatus.cancelling
                    ? null
                    : controller.cancelImport,
                child: const Text('Cancel Import'),
              ),
            ] else ...[
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: ImportScope.values
                    .map(
                      (scope) => ChoiceChip(
                        label: Text(switch (scope) {
                          ImportScope.recent => 'Recent',
                          ImportScope.lastYear => 'Last 12 Months',
                          ImportScope.full => 'Full Archive',
                        }),
                        selected: _scope == scope,
                        onSelected: (_) => setState(() => _scope = scope),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(switch (_scope) {
                ImportScope.recent =>
                  'Latest 2 Chess.com archives or 50 Lichess games.',
                ImportScope.lastYear =>
                  'All games played in the last 12 months.',
                ImportScope.full => 'Your complete public history. Large archives can take several minutes.',
              }, style: theme.textTheme.bodySmall),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.sm,
                children: [
                  FilledButton.icon(
                    onPressed: accounts.chessCom == null
                        ? null
                        : () => controller.importRecentGames(
                            ChessPlatform.chessCom,
                            scope: _scope,
                          ),
                    icon: const Icon(Icons.shield_outlined, size: 18),
                    label: Text(
                      accounts.chessCom == null
                          ? 'Chess.com (Unlinked)'
                          : 'Import Chess.com',
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: accounts.lichess == null
                        ? null
                        : () => controller.importRecentGames(
                            ChessPlatform.lichess,
                            scope: _scope,
                          ),
                    icon: const Icon(Icons.bolt_rounded, size: 18),
                    label: Text(
                      accounts.lichess == null
                          ? 'Lichess (Unlinked)'
                          : 'Import Lichess',
                    ),
                  ),
                ],
              ),
            ],

            if (!importState.isRunning &&
                importState.statusMessage != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                importState.statusMessage!,
                style: theme.textTheme.bodyMedium,
              ),
            ],
            if (importState.status != ImportStatus.idle) ...[
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Discovered: ${importState.discoveredCount} • '
                'Imported: ${importState.importedCount} • '
                'Skipped: ${importState.skippedDuplicates} • '
                'Failed: ${importState.failedParseCount}',
                style: theme.textTheme.bodySmall,
              ),
            ],

            if (importState.errorMessage != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                importState.errorMessage!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
