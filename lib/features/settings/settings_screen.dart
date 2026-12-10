import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/routing/app_router.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/constants/app_constants.dart';
import '../../core/widgets/app_card.dart';
import '../../data/models/linked_account.dart';
import '../../data/services/backup_service.dart';
import '../themes/app_theme_controller.dart';
import '../analysis/controllers/analysis_controller.dart';
import '../accounts/account_controller.dart';
import '../accounts/connect_account_dialog.dart';
import '../imports/import_controller.dart';

final backupServiceProvider = Provider<BackupService>(
  (ref) => BackupService(
    storage: ref.watch(localStorageProvider),
    gameRepository: ref.watch(gameRepositoryProvider),
  ),
);

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsControllerProvider);
    final dataBusy =
        ref.watch(localDataMutationProvider) ||
        ref.watch(importControllerProvider).isRunning ||
        ref.watch(analysisControllerProvider).isRunning;
    final themeMode = ref.watch(
      appThemePreferencesProvider.select((p) => p.themeMode),
    );
    final theme = Theme.of(context);

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          Text('Settings', style: theme.textTheme.headlineMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Manage linked public profiles, local data, and preferences.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xl),

          // Linked Accounts
          Text('Linked Accounts', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _AccountTile(
                  platform: ChessPlatform.chessCom,
                  account: accounts.chessCom,
                  onConnect: () => showConnectAccountDialog(
                    context,
                    platform: ChessPlatform.chessCom,
                    initialUsername: accounts.chessCom?.username,
                  ),
                  onDisconnect: () => ref
                      .read(accountsControllerProvider.notifier)
                      .disconnect(ChessPlatform.chessCom),
                ),
                const Divider(),
                _AccountTile(
                  platform: ChessPlatform.lichess,
                  account: accounts.lichess,
                  onConnect: () => showConnectAccountDialog(
                    context,
                    platform: ChessPlatform.lichess,
                    initialUsername: accounts.lichess?.username,
                  ),
                  onDisconnect: () => ref
                      .read(accountsControllerProvider.notifier)
                      .disconnect(ChessPlatform.lichess),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // Local Data Management
          Text('Local Data', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.upload_file_outlined),
                  title: const Text('Export Local Data (JSON)'),
                  subtitle: const Text(
                    'Copy portable JSON backup to clipboard',
                  ),
                  onTap: () async {
                    final service = ref.read(backupServiceProvider);
                    final json = service.exportJsonBackup();
                    await Clipboard.setData(ClipboardData(text: json));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('JSON backup copied to clipboard.'),
                        ),
                      );
                    }
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.text_snippet_outlined),
                  title: const Text('Export Games (PGN)'),
                  subtitle: const Text('Copy all imported games as PGN'),
                  onTap: () async {
                    final games = ref.read(gamesListProvider);
                    if (games.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('No games to export.')),
                      );
                      return;
                    }
                    final pgn = games.map((g) => g.pgn.trim()).join('\n\n');
                    await Clipboard.setData(ClipboardData(text: pgn));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Copied ${games.length} games as PGN.'),
                        ),
                      );
                    }
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.download_outlined),
                  title: const Text('Import Local Backup'),
                  subtitle: const Text('Restore & merge or replace from JSON'),
                  onTap: dataBusy
                      ? null
                      : () => _showRestoreDialog(context, ref),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.error,
                  ),
                  title: const Text('Clear All Local Data'),
                  subtitle: Text(
                    dataBusy ? 'Wait for the current operation to finish.' : 'Removes linked usernames and cached data from this device',
                  ),
                  onTap: dataBusy
                      ? null
                      : () async {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Clear All Local Data?'),
                              content: const Text(
                                'This will permanently remove your linked usernames, imported games, and sync metadata from this device.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(ctx).pop(false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.of(ctx).pop(true),
                                  child: const Text('Clear Data'),
                                ),
                              ],
                            ),
                          );
                          if (confirmed != true) return;
                          if (!context.mounted) return;
                          if (ref.read(importControllerProvider).isRunning ||
                              ref.read(analysisControllerProvider).isRunning ||
                              ref.read(localDataMutationProvider)) {
                            return;
                          }
                          final lock = ref.read(
                            localDataMutationProvider.notifier,
                          );
                          final revision = ref.read(
                            localDataRevisionProvider.notifier,
                          );
                          lock.state = true;
                          try {
                            await ref
                                .read(accountsControllerProvider.notifier)
                                .clearAllLocalData();
                            revision.state++;
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Local data cleared.'),
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Could not clear data: $e'),
                                ),
                              );
                            }
                          } finally {
                            lock.state = false;
                          }
                        },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // Preferences
          Text('Preferences', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: const Text('Dark Theme'),
                  subtitle: const Text('Recommended for 64Trace'),
                  value: themeMode == ThemeMode.dark,
                  onChanged: (isDark) {
                    final next = isDark ? ThemeMode.dark : ThemeMode.light;
                    ref
                        .read(appThemePreferencesProvider.notifier)
                        .setThemeMode(next);
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: const Text('Themes & Customization'),
                  subtitle: const Text(
                    'App themes, appearance mode, board colors, and piece styles',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.themes),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.explore_outlined),
                  title: const Text('Replay Product Guide'),
                  subtitle: const Text(
                    'Revisit the 64Trace welcome and onboarding tour',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () =>
                      context.push('${AppRoutes.onboarding}?replay=true'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // About & Licenses
          Text('About', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                    child: Image.asset(
                      'assets/branding/64trace-logo.png',
                      width: 32,
                      height: 32,
                      fit: BoxFit.contain,
                    ),
                  ),
                  title: const Text(
                    '${AppConstants.appName} by ${AppConstants.brandName}',
                  ),
                  subtitle: const Text(
                    'v${AppConstants.appVersion} • ${AppConstants.tagline}',
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.article_outlined),
                  title: const Text('Open-Source Licenses'),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: AppConstants.appName,
                    applicationVersion: AppConstants.appVersion,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showRestoreDialog(BuildContext context, WidgetRef ref) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RestoreBackupDialog(
        onRestored: (res) {
          ref.read(localDataRevisionProvider.notifier).state++;
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Restored ${res.restoredGames} games '
                  '(${res.skippedDuplicates} duplicates skipped).',
                ),
              ),
            );
          }
        },
        onError: (error) {
          if (context.mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('Invalid backup: $error')));
          }
        },
      ),
    );
  }
}

class _RestoreBackupDialog extends ConsumerStatefulWidget {
  const _RestoreBackupDialog({required this.onRestored, required this.onError});

  final void Function(BackupRestoreResult res) onRestored;
  final void Function(Object error) onError;

  @override
  ConsumerState<_RestoreBackupDialog> createState() =>
      _RestoreBackupDialogState();
}

class _RestoreBackupDialogState extends ConsumerState<_RestoreBackupDialog> {
  final _controller = TextEditingController();
  bool _replaceExisting = false;
  bool _submitting = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_submitting,
      child: AlertDialog(
        title: const Text('Restore JSON Backup'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _controller,
                  enabled: !_submitting,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    hintText: 'Paste exported 64Trace JSON backup...',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _replaceExisting,
                  onChanged: _submitting
                      ? null
                      : (v) => setState(() => _replaceExisting = v ?? false),
                  title: const Text('Replace existing local data'),
                  subtitle: const Text(
                    'Unchecked merges and deduplicates safely.',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _submitting ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _submitting ? null : _submit,
            child: Text(
              _submitting
                  ? 'Restoring…'
                  : _replaceExisting
                  ? 'Replace & Restore'
                  : 'Merge & Restore',
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (ref.read(importControllerProvider).isRunning ||
        ref.read(analysisControllerProvider).isRunning ||
        ref.read(localDataMutationProvider)) {
      widget.onError(StateError('Wait for the current operation to finish.'));
      return;
    }
    final lock = ref.read(localDataMutationProvider.notifier);
    setState(() => _submitting = true);
    lock.state = true;
    try {
      final service = ref.read(backupServiceProvider);
      final res = await service.restoreJsonBackup(
        _controller.text,
        mode: _replaceExisting
            ? BackupRestoreMode.replace
            : BackupRestoreMode.merge,
      );
      if (mounted) {
        setState(() => _submitting = false);
        Navigator.of(context).pop();
        widget.onRestored(res);
      }
    } catch (e) {
      if (mounted) widget.onError(e);
    } finally {
      lock.state = false;
      if (mounted) setState(() => _submitting = false);
    }
  }
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({
    required this.platform,
    required this.account,
    required this.onConnect,
    required this.onDisconnect,
  });

  final ChessPlatform platform;
  final LinkedAccount? account;
  final VoidCallback onConnect;
  final VoidCallback onDisconnect;

  @override
  Widget build(BuildContext context) {
    final isConnected = account != null;
    return ListTile(
      leading: Icon(
        platform == ChessPlatform.chessCom
            ? Icons.shield_outlined
            : Icons.bolt_rounded,
        color: isConnected ? AppColors.accent : AppColors.textSecondary,
      ),
      title: Text(platform.displayName),
      subtitle: Text(
        isConnected ? 'Linked as @${account!.username}' : 'Not linked',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isConnected)
            TextButton(
              onPressed: onDisconnect,
              child: const Text('Disconnect'),
            ),
          FilledButton.tonal(
            onPressed: onConnect,
            child: Text(isConnected ? 'Edit' : 'Connect'),
          ),
        ],
      ),
    );
  }
}
