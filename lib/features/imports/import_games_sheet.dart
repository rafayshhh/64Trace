import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_tokens.dart';
import '../../data/models/linked_account.dart';
import '../accounts/account_controller.dart';
import 'import_controller.dart';

Future<void> showImportGamesSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.bgSurface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.lg)),
      side: BorderSide(color: AppColors.borderSubtle),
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
  String _scope = 'recent';

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsControllerProvider);
    final importState = ref.watch(importControllerProvider);
    final controller = ref.read(importControllerProvider.notifier);
    final theme = Theme.of(context);

    final maxArchives = switch (_scope) {
      'year' => 12,
      'full' => 999,
      _ => 2,
    };
    final maxLichess = switch (_scope) {
      'year' => 300,
      'full' => 1000,
      _ => 50,
    };

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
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
              onPressed: controller.cancelImport,
              child: const Text('Cancel Import'),
            ),
          ] else ...[
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'recent', label: Text('Recent')),
                ButtonSegment(value: 'year', label: Text('Last Year')),
                ButtonSegment(value: 'full', label: Text('Full Archive')),
              ],
              selected: {_scope},
              onSelectionChanged: (v) => setState(() => _scope = v.first),
            ),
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
                          maxArchives: maxArchives,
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
                          maxLichessGames: maxLichess,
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
                color: AppColors.error,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
