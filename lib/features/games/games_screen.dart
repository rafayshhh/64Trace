import 'package:flutter/material.dart';

import '../../app/theme/app_tokens.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state_view.dart';

class GamesScreen extends StatefulWidget {
  const GamesScreen({super.key});

  @override
  State<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends State<GamesScreen> {
  String _selectedPlatform = 'All';
  String _selectedTimeControl = 'All';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Games', style: theme.textTheme.headlineMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Search and filter your locally stored PGN game archive.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.lg),

            // Search & Filter Bar
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 260,
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'Search opponent, opening, ECO...',
                        prefixIcon: Icon(Icons.search_rounded, size: 20),
                        isDense: true,
                      ),
                      onChanged: (_) {},
                    ),
                  ),
                  DropdownButton<String>(
                    value: _selectedPlatform,
                    dropdownColor: AppColors.bgElevated,
                    items: ['All', 'Chess.com', 'Lichess']
                        .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedPlatform = v);
                    },
                  ),
                  DropdownButton<String>(
                    value: _selectedTimeControl,
                    dropdownColor: AppColors.bgElevated,
                    items: ['All', 'Bullet', 'Blitz', 'Rapid', 'Classical']
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedTimeControl = v);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Empty State
            const Expanded(
              child: AppCard(
                child: EmptyStateView(
                  icon: Icons.history_rounded,
                  title: 'No games imported yet',
                  description:
                      'Connect your Chess.com or Lichess username in Settings or Overview. '
                      'Once game importing is enabled in the next milestone, your PGNs will be parsed and stored locally here.',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
