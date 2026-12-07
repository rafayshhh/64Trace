import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_tokens.dart';
import '../../data/models/linked_account.dart';
import 'account_controller.dart';

Future<void> showConnectAccountDialog(
  BuildContext context, {
  required ChessPlatform platform,
  String? initialUsername,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => _ConnectAccountDialog(
      platform: platform,
      initialUsername: initialUsername,
    ),
  );
}

class _ConnectAccountDialog extends ConsumerStatefulWidget {
  const _ConnectAccountDialog({
    required this.platform,
    this.initialUsername,
  });

  final ChessPlatform platform;
  final String? initialUsername;

  @override
  ConsumerState<_ConnectAccountDialog> createState() =>
      _ConnectAccountDialogState();
}

class _ConnectAccountDialogState extends ConsumerState<_ConnectAccountDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialUsername ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(accountsControllerProvider);
    final isConnecting = widget.platform == ChessPlatform.chessCom
        ? state.isConnectingChessCom
        : state.isConnectingLichess;
    final error = widget.platform == ChessPlatform.chessCom
        ? state.chessComError
        : state.lichessError;

    return AlertDialog(
      backgroundColor: AppColors.bgSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
        side: const BorderSide(color: AppColors.borderSubtle),
      ),
      title: Text('Connect ${widget.platform.displayName}'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter your public ${widget.platform.displayName} username. '
              '64Trace only reads public profile data and does not require a password or login.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _controller,
              enabled: !isConnecting,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: '${widget.platform.displayName} username',
                hintText: widget.platform == ChessPlatform.chessCom
                    ? 'e.g. hikaru'
                    : 'e.g. DrNykterstein',
                errorText: error,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Note: Linking a username fetches public data only and does not prove account ownership.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: isConnecting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: isConnecting ? null : _submit,
          child: isConnecting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Validate & Save'),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    final success = await ref
        .read(accountsControllerProvider.notifier)
        .connect(widget.platform, _controller.text);
    if (success && mounted) {
      Navigator.of(context).pop();
    }
  }
}
