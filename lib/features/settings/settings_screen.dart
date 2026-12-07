import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_tokens.dart';
import '../../core/constants/app_constants.dart';
import '../../core/widgets/app_card.dart';
import '../../data/models/linked_account.dart';
import '../accounts/account_controller.dart';
import '../accounts/connect_account_dialog.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsControllerProvider);
    final themeMode = ref.watch(themeModeProvider);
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
                  title: const Text('Export Local Data'),
                  subtitle: const Text(
                    'JSON / PGN archive export (coming soon)',
                  ),
                  onTap: () => _showComingSoon(context, 'Export Local Data'),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.download_outlined),
                  title: const Text('Import Local Backup'),
                  subtitle: const Text(
                    'Restore from local backup (coming soon)',
                  ),
                  onTap: () => _showComingSoon(context, 'Import Local Backup'),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.error,
                  ),
                  title: const Text('Clear All Local Data'),
                  subtitle: const Text(
                    'Removes linked usernames and cached data from this device',
                  ),
                  onTap: () async {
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
                    await ref
                        .read(accountsControllerProvider.notifier)
                        .clearAllLocalData();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Local data cleared.')),
                      );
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
            child: SwitchListTile(
              secondary: const Icon(Icons.dark_mode_outlined),
              title: const Text('Dark Theme'),
              subtitle: const Text('Recommended for 64Trace'),
              value: themeMode == ThemeMode.dark,
              onChanged: (isDark) {
                final next = isDark ? ThemeMode.dark : ThemeMode.light;
                ref.read(themeModeProvider.notifier).state = next;
                ref
                    .read(localStorageProvider)
                    .settingsBox
                    .put(AppConstants.themeModeKey, isDark ? 'dark' : 'light');
              },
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
                const ListTile(
                  leading: Icon(Icons.info_outline_rounded),
                  title: Text(
                    '${AppConstants.appName} by ${AppConstants.brandName}',
                  ),
                  subtitle: Text(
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

  void _showComingSoon(BuildContext context, String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$feature will be available in a future milestone.'),
      ),
    );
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
