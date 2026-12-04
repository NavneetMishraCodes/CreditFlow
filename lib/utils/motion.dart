import 'package:material_ui/material_ui.dart';

/// Motion helpers that respect the platform's "reduce motion" setting.
///
/// `MediaQuery.disableAnimations` is true when the OS asks for reduced motion
/// (and in widget tests by default), so every decorative movement collapses to
/// its end state instead of animating.
class Motion {
  Motion._();

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// A press-down scale, or `1` when motion is reduced.
  static double scale(BuildContext context, double value) =>
      reduced(context) ? 1 : value;

  /// A duration, or [Duration.zero] when motion is reduced.
  static Duration duration(BuildContext context, Duration value) =>
      reduced(context) ? Duration.zero : value;

  /// Entrance animations should simply be skipped.
  static bool entrance(BuildContext context) => !reduced(context);
}
