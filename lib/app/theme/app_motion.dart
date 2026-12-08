import 'package:material_ui/material_ui.dart';

/// Centralized motion tokens for 64Trace.
abstract final class AppMotion {
  static const Duration instant = Duration(milliseconds: 80);
  static const Duration micro = Duration(milliseconds: 140);
  static const Duration short = Duration(milliseconds: 200);
  static const Duration standard = Duration(milliseconds: 280);
  static const Duration emphasized = Duration(milliseconds: 380);

  static const Curve standardCurve = Curves.easeOutCubic;
  static const Curve emphasizedCurve = Curves.easeInOutCubic;

  /// Returns [Duration.zero] when [reducedMotion] is true.
  static Duration resolve(Duration duration, {required bool reducedMotion}) {
    return reducedMotion ? Duration.zero : duration;
  }
}
