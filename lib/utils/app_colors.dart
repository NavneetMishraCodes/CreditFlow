import 'package:material_ui/material_ui.dart';

/// The CreditFlow design tokens.
///
/// There is exactly one palette class with two instances ([light] and [dark]);
/// widgets read it with [KhataColors.of] so a theme switch repaints every
/// surface without any widget holding a hardcoded colour.
///
/// The brand green comes from the app logo. Semantic colours: [credit]
/// (receivable — they owe you), [debit] (payable — you owe them), [neutral]
/// (settled).
class KhataColors {
  const KhataColors({
    required this.background,
    required this.backgroundTop,
    required this.backgroundBottom,
    required this.glassTop,
    required this.glassBottom,
    required this.glassBorder,
    required this.surface,
    required this.hairline,
    required this.brand,
    required this.brandDeep,
    required this.brandLight,
    required this.brandGradient,
    required this.credit,
    required this.creditSoft,
    required this.debit,
    required this.debitSoft,
    required this.neutral,
    required this.neutralSoft,
    required this.accent,
    required this.accentSoft,
    required this.textPrimary,
    required this.textSecondary,
    required this.textHint,
    required this.inversePrimary,
    required this.divider,
    required this.shadow,
    required this.shadowStrong,
    required this.glowGreen,
    required this.glowGreenFade,
    required this.glowTeal,
    required this.glowTealFade,
    required this.glowMint,
    required this.glowMintFade,
    required this.field,
    required this.ringTrack,
    required this.onDarkSurface,
    required this.brightness,
  });

  // ---- Canvas ----
  final Color background;
  final Color backgroundTop;
  final Color backgroundBottom;

  // ---- Glass surfaces ----
  final Color glassTop;
  final Color glassBottom;
  final Color glassBorder;
  final Color surface;
  final Color hairline;

  // ---- Brand ----
  final Color brand;
  final Color brandDeep;
  final Color brandLight;
  final List<Color> brandGradient;

  // ---- Semantic ----
  final Color credit;
  final Color creditSoft;
  final Color debit;
  final Color debitSoft;
  final Color neutral;
  final Color neutralSoft;
  final Color accent;
  final Color accentSoft;

  // ---- Text ----
  final Color textPrimary;
  final Color textSecondary;
  final Color textHint;
  final Color inversePrimary;

  // ---- Lines & shadows ----
  final Color divider;
  final Color shadow;
  final Color shadowStrong;

  // ---- Backdrop glows (radial, very low alpha) ----
  final Color glowGreen;
  final Color glowGreenFade;
  final Color glowTeal;
  final Color glowTealFade;
  final Color glowMint;
  final Color glowMintFade;

  /// Fill for text fields and segmented controls.
  final Color field;

  /// Unfilled part of a progress ring.
  final Color ringTrack;

  /// Text/icons that sit on a saturated brand fill.
  final Color onDarkSurface;

  final Brightness brightness;

  bool get isDark => brightness == Brightness.dark;

  /// Resolves the palette for the current theme.
  static KhataColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  /// Glass fill shared by cards and bars.
  LinearGradient get glassGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[glassTop, glassBottom],
  );

  LinearGradient get brandFill => LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: brandGradient,
  );

  /// Colour for an amount: green owed to you, rose owed by you.
  Color forBalance(int paise) {
    if (paise > 0) return credit;
    if (paise < 0) return debit;
    return neutral;
  }

  /// Soft background tint that pairs with [forBalance].
  Color tintForBalance(int paise) {
    if (paise > 0) return creditSoft;
    if (paise < 0) return debitSoft;
    return neutralSoft;
  }

  // --------------------------------------------------------------- light ----

  static const KhataColors light = KhataColors(
    brightness: Brightness.light,
    background: Color(0xFFF1F7F3),
    backgroundTop: Color(0xFFFFFFFF),
    backgroundBottom: Color(0xFFE3EFE8),
    glassTop: Color(0xF0FFFFFF),
    glassBottom: Color(0xA8FFFFFF),
    glassBorder: Color(0xE6FFFFFF),
    surface: Color(0xFFFFFFFF),
    hairline: Color(0x140A2418),
    brand: Color(0xFF10B981),
    brandDeep: Color(0xFF059669),
    brandLight: Color(0xFF34D399),
    brandGradient: <Color>[Color(0xFF12B981), Color(0xFF0D9488)],
    credit: Color(0xFF047857),
    creditSoft: Color(0xFFD9F6E8),
    debit: Color(0xFFBE123C),
    debitSoft: Color(0xFFFFE4E9),
    neutral: Color(0xFF64766D),
    neutralSoft: Color(0xFFEAF1EC),
    accent: Color(0xFF0D9488),
    accentSoft: Color(0xFFD5F4F1),
    textPrimary: Color(0xFF0A2018),
    textSecondary: Color(0xFF51645B),
    textHint: Color(0xFF84968D),
    inversePrimary: Color(0xFFFFFFFF),
    divider: Color(0x140A2418),
    shadow: Color(0x14063021),
    shadowStrong: Color(0x1A042A1B),
    glowGreen: Color(0x3D22C55E),
    glowGreenFade: Color(0x0022C55E),
    glowTeal: Color(0x2E0D9488),
    glowTealFade: Color(0x000D9488),
    glowMint: Color(0x59A7F3D0),
    glowMintFade: Color(0x00A7F3D0),
    field: Color(0xB8FFFFFF),
    ringTrack: Color(0xE6FFFFFF),
    onDarkSurface: Color(0xFFFFFFFF),
  );

  // ---------------------------------------------------------------- dark ----

  /// The dark theme is not a filter over the light one: the canvas is a deep
  /// green-black, glass is a low-alpha white wash, and the brand colours are
  /// lifted so they stay legible against it.
  static const KhataColors dark = KhataColors(
    brightness: Brightness.dark,
    background: Color(0xFF07120E),
    backgroundTop: Color(0xFF0C1B15),
    backgroundBottom: Color(0xFF040A08),
    glassTop: Color(0x1FFFFFFF),
    glassBottom: Color(0x0FFFFFFF),
    glassBorder: Color(0x2BFFFFFF),
    surface: Color(0xFF101F19),
    hairline: Color(0x1FFFFFFF),
    brand: Color(0xFF10B981),
    brandDeep: Color(0xFF34D399),
    brandLight: Color(0xFF6EE7B7),
    brandGradient: <Color>[Color(0xFF10B981), Color(0xFF0D9488)],
    credit: Color(0xFF34D399),
    creditSoft: Color(0x2620C58B),
    debit: Color(0xFFFB7185),
    debitSoft: Color(0x26FB7185),
    neutral: Color(0xFF9BAEA5),
    neutralSoft: Color(0x1F9BAEA5),
    accent: Color(0xFF2DD4BF),
    accentSoft: Color(0x242DD4BF),
    textPrimary: Color(0xFFECFDF5),
    textSecondary: Color(0xFFA9BFB5),
    textHint: Color(0xFF7C9188),
    inversePrimary: Color(0xFF04211A),
    divider: Color(0x1FFFFFFF),
    shadow: Color(0x59000000),
    shadowStrong: Color(0x7A000000),
    glowGreen: Color(0x3D10B981),
    glowGreenFade: Color(0x0010B981),
    glowTeal: Color(0x330D9488),
    glowTealFade: Color(0x000D9488),
    glowMint: Color(0x1FA7F3D0),
    glowMintFade: Color(0x00A7F3D0),
    field: Color(0x14FFFFFF),
    ringTrack: Color(0x1FFFFFFF),
    onDarkSurface: Color(0xFFFFFFFF),
  );
}
