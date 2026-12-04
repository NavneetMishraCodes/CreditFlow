import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:credit_flow/utils/app_colors.dart';

/// Central Material 3 theme for CreditFlow.
///
/// One builder produces both themes from the [KhataColors] palette, so light and
/// dark are the same design system with different tokens rather than two
/// separately maintained looks.
class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(KhataColors.light);

  static ThemeData dark() => _build(KhataColors.dark);

  static ThemeData _build(KhataColors k) {
    final isDark = k.isDark;

    final scheme = isDark
        ? ColorScheme.dark(
            brightness: Brightness.dark,
            primary: k.brandDeep,
            onPrimary: k.inversePrimary,
            primaryContainer: k.creditSoft,
            onPrimaryContainer: k.textPrimary,
            secondary: k.accent,
            onSecondary: k.inversePrimary,
            secondaryContainer: k.accentSoft,
            onSecondaryContainer: k.textPrimary,
            surface: k.surface,
            onSurface: k.textPrimary,
            surfaceContainerLowest: const Color(0xFF0A1712),
            surfaceContainerLow: const Color(0xFF0D1B16),
            surfaceContainer: const Color(0xFF101F19),
            surfaceContainerHigh: const Color(0xFF15261F),
            surfaceContainerHighest: const Color(0xFF1A2D25),
            onSurfaceVariant: k.textSecondary,
            outline: const Color(0xFF2A3F36),
            outlineVariant: const Color(0xFF1E2F28),
            error: k.debit,
            onError: const Color(0xFF2A0710),
            shadow: k.shadow,
          )
        : ColorScheme.light(
            brightness: Brightness.light,
            primary: k.brandDeep,
            onPrimary: Colors.white,
            primaryContainer: k.creditSoft,
            onPrimaryContainer: const Color(0xFF043324),
            secondary: k.accent,
            onSecondary: Colors.white,
            secondaryContainer: k.accentSoft,
            onSecondaryContainer: const Color(0xFF04302C),
            surface: k.surface,
            onSurface: k.textPrimary,
            surfaceContainerLowest: Colors.white,
            surfaceContainerLow: const Color(0xFFF7FBF8),
            surfaceContainer: const Color(0xFFF2F8F4),
            surfaceContainerHigh: const Color(0xFFEDF4EF),
            surfaceContainerHighest: const Color(0xFFE7F0EA),
            onSurfaceVariant: k.textSecondary,
            outline: const Color(0xFFD5E2DA),
            outlineVariant: const Color(0xFFE8F0EB),
            error: k.debit,
            onError: Colors.white,
            shadow: k.shadow,
          );

    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final onBrand = isDark ? k.inversePrimary : Colors.white;

    final textTheme = base.textTheme
        .apply(bodyColor: k.textPrimary, displayColor: k.textPrimary)
        .copyWith(
          displaySmall: const TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.4,
            height: 1.05,
          ),
          headlineSmall: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
          titleLarge: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
          titleMedium: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
          titleSmall: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
            color: k.textSecondary,
          ),
          bodyLarge: const TextStyle(fontSize: 15, height: 1.4),
          bodyMedium: TextStyle(
            fontSize: 14,
            height: 1.45,
            color: k.textSecondary,
          ),
          bodySmall: TextStyle(fontSize: 12.5, height: 1.4, color: k.textHint),
          labelLarge: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
        );

    return base.copyWith(
      brightness: k.brightness,
      // ThemeData.shadowColor defaults to opaque black, which painted a hard
      // black ring around the floating action button on the light theme.
      shadowColor: k.shadow,
      // The backdrop is painted once for the whole app in GlassBackdrop.
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: k.surface,
      textTheme: textTheme,
      iconTheme: IconThemeData(color: k.textSecondary, size: 22),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 20,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: k.background,
          systemNavigationBarIconBrightness: isDark
              ? Brightness.light
              : Brightness.dark,
          systemNavigationBarDividerColor: Colors.transparent,
        ),
        iconTheme: IconThemeData(color: k.textPrimary, size: 22),
        actionsIconTheme: IconThemeData(color: k.textSecondary, size: 22),
        titleTextStyle: TextStyle(
          color: k.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: k.field,
        isDense: false,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        labelStyle: TextStyle(color: k.textSecondary, fontSize: 14),
        floatingLabelStyle: TextStyle(
          color: k.brandDeep,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: TextStyle(color: k.textHint, fontSize: 14),
        prefixIconColor: k.textSecondary,
        suffixIconColor: k.textSecondary,
        border: _border(k.isDark ? k.hairline : const Color(0xFFDCE8E1)),
        enabledBorder: _border(
          k.isDark ? k.hairline : const Color(0xFFDCE8E1),
        ),
        focusedBorder: _border(k.brand, width: 1.5),
        errorBorder: _border(k.debit),
        focusedErrorBorder: _border(k.debit, width: 1.5),
        errorStyle: TextStyle(color: k.debit, fontSize: 12),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: k.brandDeep,
          foregroundColor: onBrand,
          disabledBackgroundColor: isDark
              ? k.hairline
              : const Color(0xFFD7E3DC),
          disabledForegroundColor: isDark
              ? k.textHint
              : Colors.white,
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: k.textPrimary,
          side: BorderSide(color: k.isDark ? k.glassBorder : k.hairline),
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: k.brandDeep,
          foregroundColor: onBrand,
          disabledBackgroundColor: isDark
              ? k.hairline
              : const Color(0xFFD7E3DC),
          disabledForegroundColor: isDark ? k.textHint : Colors.white,
          elevation: 0,
          minimumSize: const Size.fromHeight(54),
          textStyle: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: k.textSecondary,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: k.brandDeep,
        foregroundColor: onBrand,
        elevation: 2,
        focusElevation: 2,
        hoverElevation: 2,
        highlightElevation: 4,
        extendedTextStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFF1B2C24) : const Color(0xFF0F2A20),
        contentTextStyle: TextStyle(color: k.textPrimary, fontSize: 14),
        actionTextColor: k.brandLight,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.all(16),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: k.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 18,
        shadowColor: k.shadowStrong,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        titleTextStyle: TextStyle(
          color: k.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        contentTextStyle: TextStyle(
          color: k.textSecondary,
          fontSize: 14,
          height: 1.5,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: Colors.transparent,
        elevation: 0,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: k.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shadowColor: k.shadowStrong,
        headerBackgroundColor: Colors.transparent,
        headerForegroundColor: k.textPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: k.brandDeep,
        linearTrackColor: k.hairline,
      ),
      dividerTheme: DividerThemeData(
        color: k.divider,
        thickness: 1,
        space: 1,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1B2C24) : const Color(0xFF0F2A20),
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: TextStyle(color: k.textPrimary, fontSize: 12),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: FadeSlidePageTransitionsBuilder(),
          TargetPlatform.fuchsia: FadeSlidePageTransitionsBuilder(),
          TargetPlatform.iOS: FadeSlidePageTransitionsBuilder(),
          TargetPlatform.linux: FadeSlidePageTransitionsBuilder(),
          TargetPlatform.macOS: FadeSlidePageTransitionsBuilder(),
          TargetPlatform.windows: FadeSlidePageTransitionsBuilder(),
        },
      ),
    );
  }

  static OutlineInputBorder _border(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: color, width: width),
    );
  }
}

/// A restrained fade-through with a short upward drift — the motion used by
/// current iOS and macOS navigation stacks, without the platform-specific
/// parallax of Cupertino routes.
class FadeSlidePageTransitionsBuilder extends PageTransitionsBuilder {
  const FadeSlidePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Respect "reduce motion": cross-fade only, no movement.
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    if (reduced) return FadeTransition(opacity: curved, child: child);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.035),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
