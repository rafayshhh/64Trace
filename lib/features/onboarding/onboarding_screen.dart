import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/widgets/app_card.dart';
import '../../data/models/linked_account.dart';
import '../accounts/account_controller.dart';
import '../themes/app_theme_controller.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.isReplay = false});

  final bool isReplay;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  final TextEditingController _chessComController = TextEditingController();
  final TextEditingController _lichessController = TextEditingController();

  int _currentPage = 0;
  static const int _totalPages =
      9; // Welcome + 5 features + Accounts + Theme + Done

  bool _connectingChessCom = false;
  bool _connectingLichess = false;
  String? _chessComError;
  String? _lichessError;
  String? _chessComSuccess;
  String? _lichessSuccess;

  @override
  void dispose() {
    _pageController.dispose();
    _chessComController.dispose();
    _lichessController.dispose();
    super.dispose();
  }

  void _goToPage(int page) {
    if (page < 0 || page >= _totalPages) return;
    _pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _completeOnboarding() async {
    await ref
        .read(appThemePreferencesProvider.notifier)
        .setOnboardingCompleted(true);
    if (!mounted) return;
    if (widget.isReplay && context.canPop()) {
      context.pop();
    } else {
      context.go('/overview');
    }
  }

  Future<void> _connectPlatform(ChessPlatform platform) async {
    final username =
        (platform == ChessPlatform.chessCom
                ? _chessComController.text
                : _lichessController.text)
            .trim();
    if (username.isEmpty) return;

    setState(() {
      if (platform == ChessPlatform.chessCom) {
        _connectingChessCom = true;
        _chessComError = null;
        _chessComSuccess = null;
      } else {
        _connectingLichess = true;
        _lichessError = null;
        _lichessSuccess = null;
      }
    });

    try {
      final ok = await ref
          .read(accountsControllerProvider.notifier)
          .connect(platform, username);
      if (!mounted) return;
      if (ok) {
        setState(() {
          if (platform == ChessPlatform.chessCom) {
            _chessComSuccess = 'Connected @$username';
          } else {
            _lichessSuccess = 'Connected @$username';
          }
        });
      } else {
        setState(() {
          if (platform == ChessPlatform.chessCom) {
            _chessComError = 'Could not connect Chess.com @$username.';
          } else {
            _lichessError = 'Could not connect Lichess @$username.';
          }
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (platform == ChessPlatform.chessCom) {
          _chessComError = e.toString();
        } else {
          _lichessError = e.toString();
        }
      });
    } finally {
      if (mounted) {
        setState(() {
          if (platform == ChessPlatform.chessCom) {
            _connectingChessCom = false;
          } else {
            _connectingLichess = false;
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                // Top bar with progress + Skip
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadii.full),
                          child: LinearProgressIndicator(
                            value: (_currentPage + 1) / _totalPages,
                            minHeight: 6,
                            backgroundColor: palette.bgElevated,
                            color: palette.accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      if (_currentPage < _totalPages - 1)
                        TextButton(
                          onPressed: _completeOnboarding,
                          child: const Text('Skip'),
                        ),
                    ],
                  ),
                ),

                // Pages
                Expanded(
                  child: PageView(
                    controller: _pageController,
                    onPageChanged: (index) =>
                        setState(() => _currentPage = index),
                    children: [
                      _WelcomePage(onContinue: () => _goToPage(1)),
                      const _FeaturePage(
                        icon: Icons.timeline_rounded,
                        title: 'Your Chess Journey',
                        subtitle: 'Bring your entire chess history, ratings, and daily activity into one calm, local-first workspace.',
                      ),
                      const _FeaturePage(
                        icon: Icons.hub_outlined,
                        title: 'One Unified Overview',
                        subtitle: 'Connect your Chess.com and Lichess public profiles. Your ratings always stay separate and are never blended.',
                      ),
                      const _FeaturePage(
                        icon: Icons.psychology_outlined,
                        title: 'Understand Your Games',
                        subtitle: 'Analyze games locally with Stockfish 19, review move classifications, and inspect accuracy swings.',
                      ),
                      const _FeaturePage(
                        icon: Icons.fitness_center_rounded,
                        title: 'Improve Your Chess',
                        subtitle: 'Turn your own mistakes into spaced-repetition training positions and track your mastery over time.',
                      ),
                      const _FeaturePage(
                        icon: Icons.auto_awesome_outlined,
                        title: 'Your Personal Chess Identity',
                        subtitle: 'Explore your contribution heatmap, yearly chess recap, and customize boards, pieces, and themes.',
                      ),
                      _AccountSetupPage(
                        chessComController: _chessComController,
                        lichessController: _lichessController,
                        connectingChessCom: _connectingChessCom,
                        connectingLichess: _connectingLichess,
                        chessComError: _chessComError,
                        lichessError: _lichessError,
                        chessComSuccess: _chessComSuccess,
                        lichessSuccess: _lichessSuccess,
                        onConnectChessCom: () =>
                            _connectPlatform(ChessPlatform.chessCom),
                        onConnectLichess: () =>
                            _connectPlatform(ChessPlatform.lichess),
                      ),
                      const _PersonalizationPage(),
                      _CompletionPage(onFinish: _completeOnboarding),
                    ],
                  ),
                ),

                // Bottom navigation
                if (_currentPage > 0 && _currentPage < _totalPages - 1)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Row(
                      children: [
                        OutlinedButton(
                          onPressed: () => _goToPage(_currentPage - 1),
                          child: const Text('Back'),
                        ),
                        const Spacer(),
                        FilledButton(
                          onPressed: () => _goToPage(_currentPage + 1),
                          child: const Text('Continue'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WelcomePage extends StatelessWidget {
  const _WelcomePage({required this.onContinue});

  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.lg),
            child: Image.asset(
              'assets/branding/64trace-logo.png',
              width: 96,
              height: 96,
              errorBuilder: (_, _, _) => Icon(
                Icons.grid_view_rounded,
                size: 72,
                color: palette.accent,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            '64Trace',
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Every game leaves a trace.',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(color: palette.accent, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Track your games. Understand your progress. Explore your chess journey.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xxl),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onContinue,
              child: const Text('Get Started'),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturePage extends StatelessWidget {
  const _FeaturePage({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: palette.accentSubtle,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: Border.all(color: palette.accent.withValues(alpha: 0.35)),
            ),
            child: Icon(icon, size: 42, color: palette.accent),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: palette.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _AccountSetupPage extends StatelessWidget {
  const _AccountSetupPage({
    required this.chessComController,
    required this.lichessController,
    required this.connectingChessCom,
    required this.connectingLichess,
    required this.chessComError,
    required this.lichessError,
    required this.chessComSuccess,
    required this.lichessSuccess,
    required this.onConnectChessCom,
    required this.onConnectLichess,
  });

  final TextEditingController chessComController;
  final TextEditingController lichessController;
  final bool connectingChessCom;
  final bool connectingLichess;
  final String? chessComError;
  final String? lichessError;
  final String? chessComSuccess;
  final String? lichessSuccess;
  final VoidCallback onConnectChessCom;
  final VoidCallback onConnectLichess;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        Text(
          'Connect Your Public Profiles',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Public usernames only — no passwords or OAuth required. You can skip this and connect later in Settings.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: palette.textSecondary),
        ),
        const SizedBox(height: AppSpacing.xl),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Chess.com',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: chessComController,
                      decoration: const InputDecoration(
                        hintText: 'Chess.com username',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  FilledButton(
                    onPressed: connectingChessCom ? null : onConnectChessCom,
                    child: connectingChessCom
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Connect'),
                  ),
                ],
              ),
              if (chessComSuccess != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  chessComSuccess!,
                  style: TextStyle(color: palette.success, fontSize: 12),
                ),
              ],
              if (chessComError != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  chessComError!,
                  style: TextStyle(color: palette.error, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Lichess',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: lichessController,
                      decoration: const InputDecoration(
                        hintText: 'Lichess username',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  FilledButton(
                    onPressed: connectingLichess ? null : onConnectLichess,
                    child: connectingLichess
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Connect'),
                  ),
                ],
              ),
              if (lichessSuccess != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  lichessSuccess!,
                  style: TextStyle(color: palette.success, fontSize: 12),
                ),
              ],
              if (lichessError != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  lichessError!,
                  style: TextStyle(color: palette.error, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _PersonalizationPage extends ConsumerWidget {
  const _PersonalizationPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final prefs = ref.watch(appThemePreferencesProvider);
    final controller = ref.read(appThemePreferencesProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        Text(
          'Choose Your Look',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'You can customize boards, pieces, and themes anytime in Settings.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: palette.textSecondary),
        ),
        const SizedBox(height: AppSpacing.xl),
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(value: ThemeMode.light, label: Text('Light')),
            ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
            ButtonSegment(value: ThemeMode.system, label: Text('System')),
          ],
          selected: {prefs.themeMode},
          onSelectionChanged: (v) {
            if (v.isNotEmpty) controller.setThemeMode(v.first);
          },
        ),
        const SizedBox(height: AppSpacing.xl),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: AppThemePreset.values.map((preset) {
            return ChoiceChip(
              selected: prefs.themePreset == preset,
              label: Text(preset.displayName),
              onSelected: (_) => controller.setThemePreset(preset),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _CompletionPage extends StatelessWidget {
  const _CompletionPage({required this.onFinish});

  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle_rounded, size: 72, color: palette.accent),
          const SizedBox(height: AppSpacing.xl),
          Text(
            'You’re Ready to Explore',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Welcome to 64Trace. Import your games, analyze key moments, and watch your chess journey unfold.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xxl),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onFinish,
              child: const Text('Enter 64Trace'),
            ),
          ),
        ],
      ),
    );
  }
}
