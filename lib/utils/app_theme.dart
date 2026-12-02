import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:credit_flow/utils/app_colors.dart';

/// Central Material 3 theme for CreditFlow.
///
/// A light, translucent theme with iOS/macOS-style surfaces: transparent
/// scaffolds over the shared `GlassBackdrop`, glass-toned fields, dark ink text
/// and a soft fade-through page transition.
class AppTheme {
  AppTheme._();

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: KhataColors.brandDeep,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFD9F6E8),
      onPrimaryContainer: Color(0xFF043324),
      secondary: KhataColors.accent,
      onSecondary: Colors.white,
      secondaryContainer: KhataColors.accentSoft,
      onSecondaryContainer: Color(0xFF04302C),
      surface: Colors.white,
      onSurface: KhataColors.textPrimary,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Color(0xFFF7FBF8),
      surfaceContainer: Color(0xFFF2F8F4),
      surfaceContainerHigh: Color(0xFFEDF4EF),
      surfaceContainerHighest: Color(0xFFE7F0EA),
      onSurfaceVariant: KhataColors.textSecondary,
      outline: Color(0xFFD5E2DA),
      outlineVariant: Color(0xFFE8F0EB),
      error: KhataColors.debit,
      onError: Colors.white,
      shadow: KhataColors.shadow,
    );

    final base = ThemeData(useMaterial3: true, colorScheme: scheme);

    final textTheme = base.textTheme
        .apply(
          bodyColor: KhataColors.textPrimary,
          displayColor: KhataColors.textPrimary,
        )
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
          titleSmall: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
            color: KhataColors.textSecondary,
          ),
          bodyLarge: const TextStyle(fontSize: 15, height: 1.4),
          bodyMedium: const TextStyle(
            fontSize: 14,
            height: 1.45,
            color: KhataColors.textSecondary,
          ),
          bodySmall: const TextStyle(
            fontSize: 12.5,
            height: 1.4,
            color: KhataColors.textHint,
          ),
          labelLarge: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
        );

    return base.copyWith(
      // The backdrop is painted once for the whole app in GlassBackdrop.
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: KhataColors.surface,
      textTheme: textTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 20,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: Color(0xFFF1F7F3),
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        iconTheme: IconThemeData(color: KhataColors.textPrimary, size: 22),
        actionsIconTheme: IconThemeData(
          color: KhataColors.textSecondary,
          size: 22,
        ),
        titleTextStyle: TextStyle(
          color: KhataColors.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.72),
        isDense: false,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        labelStyle: const TextStyle(
          color: KhataColors.textSecondary,
          fontSize: 14,
        ),
        floatingLabelStyle: const TextStyle(
          color: KhataColors.brandDeep,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: const TextStyle(
          color: KhataColors.textHint,
          fontSize: 14,
        ),
        prefixIconColor: KhataColors.textSecondary,
        suffixIconColor: KhataColors.textSecondary,
        border: _border(const Color(0xFFDCE8E1)),
        enabledBorder: _border(const Color(0xFFDCE8E1)),
        focusedBorder: _border(KhataColors.brand, width: 1.5),
        errorBorder: _border(KhataColors.debit),
        focusedErrorBorder: _border(KhataColors.debit, width: 1.5),
        errorStyle: const TextStyle(
          color: KhataColors.debit,
          fontSize: 12,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: KhataColors.brandDeep,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFD7E3DC),
          disabledForegroundColor: Colors.white,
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
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: KhataColors.brandDeep,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFD7E3DC),
          disabledForegroundColor: Colors.white,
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
          foregroundColor: KhataColors.textSecondary,
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: KhataColors.brandDeep,
        foregroundColor: Colors.white,
        elevation: 3,
        focusElevation: 3,
        hoverElevation: 3,
        highlightElevation: 5,
        extendedTextStyle: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF0F2A20),
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 14,
        ),
        actionTextColor: KhataColors.brandLight,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        insetPadding: const EdgeInsets.all(16),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: KhataColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 18,
        shadowColor: KhataColors.shadowStrong,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
        ),
        titleTextStyle: const TextStyle(
          color: KhataColors.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        contentTextStyle: const TextStyle(
          color: KhataColors.textSecondary,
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
        backgroundColor: KhataColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shadowColor: KhataColors.shadowStrong,
        headerBackgroundColor: Colors.transparent,
        headerForegroundColor: KhataColors.textPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: KhataColors.brandDeep,
        linearTrackColor: KhataColors.hairline,
      ),
      dividerTheme: const DividerThemeData(
        color: KhataColors.divider,
        thickness: 1,
        space: 1,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: const Color(0xFF0F2A20),
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: const TextStyle(color: Colors.white, fontSize: 12),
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
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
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
