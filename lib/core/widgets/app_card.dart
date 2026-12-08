import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_tokens.dart';
import '../../features/themes/app_theme_controller.dart';

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    bool textureEnabled = true;
    try {
      textureEnabled = ProviderScope.containerOf(
        context,
        listen: false,
      ).read(appThemePreferencesProvider).surfaceTextureEnabled;
    } catch (_) {
      // Standalone widget tests without ProviderScope fall back to default.
    }

    final content = Container(
      decoration: textureEnabled
          ? BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  palette.bgSurface,
                  Color.lerp(palette.bgSurface, palette.bgElevated, 0.45)!,
                ],
              ),
            )
          : null,
      padding: padding,
      child: child,
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: onTap != null ? InkWell(onTap: onTap, child: content) : content,
    );
  }
}
