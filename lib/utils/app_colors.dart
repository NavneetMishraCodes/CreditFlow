import 'package:material_ui/material_ui.dart';

/// Light, frosted-glass palette for CreditFlow.
///
/// The brand green comes from the app logo; everything else is a soft, neutral
/// ink-on-white scale so large amounts stay highly legible. Semantic colours:
/// [credit] (receivable, they owe you) is emerald, [debit] (payable, you owe
/// them) is rose, [neutral] (settled) is a muted sage.
class KhataColors {
  KhataColors._();

  // ---- Canvas ----
  /// Base canvas behind every screen.
  static const Color background = Color(0xFFF1F7F3);

  /// Top of the backdrop gradient.
  static const Color backgroundTop = Color(0xFFFFFFFF);

  /// Bottom of the backdrop gradient.
  static const Color backgroundBottom = Color(0xFFE3EFE8);

  // ---- Glass surfaces ----
  /// Lighter stop of the glass fill (top-left).
  static const Color glassTop = Color(0xF0FFFFFF);

  /// Deeper stop of the glass fill (bottom-right).
  static const Color glassBottom = Color(0xA8FFFFFF);

  /// Hairline light edge on glass.
  static const Color glassBorder = Color(0xE6FFFFFF);

  /// Opaque surface (dialogs, sheets).
  static const Color surface = Color(0xFFFFFFFF);

  /// Ink-tinted hairline used for dividers and outlines.
  static const Color hairline = Color(0x140A2418);

  // ---- Brand ----
  static const Color brand = Color(0xFF10B981);
  static const Color brandDeep = Color(0xFF059669);
  static const Color brandLight = Color(0xFF34D399);

  /// Gradient used for primary actions and brand accents.
  static const List<Color> brandGradient = <Color>[
    Color(0xFF12B981),
    Color(0xFF0D9488),
  ];

  // ---- Semantic ----
  /// Receivable — the customer owes you.
  static const Color credit = Color(0xFF047857);
  static const Color creditSoft = Color(0xFFD9F6E8);

  /// Payable — you owe the customer.
  static const Color debit = Color(0xFFBE123C);
  static const Color debitSoft = Color(0xFFFFE4E9);

  /// Settled — nothing outstanding.
  static const Color neutral = Color(0xFF64766D);
  static const Color neutralSoft = Color(0xFFEAF1EC);

  static const Color accent = Color(0xFF0D9488);
  static const Color accentSoft = Color(0xFFD5F4F1);

  // ---- Text ----
  static const Color textPrimary = Color(0xFF0A2018);
  static const Color textSecondary = Color(0xFF51645B);
  static const Color textHint = Color(0xFF84968D);
  static const Color inversePrimary = Color(0xFFFFFFFF);

  // ---- Lines & shadows ----
  static const Color divider = Color(0x140A2418);
  static const Color shadow = Color(0x14063021);
  static const Color shadowStrong = Color(0x1A042A1B);

  // ---- Backdrop glows (radial, very low alpha) ----
  static const Color glowGreen = Color(0x3D22C55E);
  static const Color glowGreenFade = Color(0x0022C55E);
  static const Color glowTeal = Color(0x2E0D9488);
  static const Color glowTealFade = Color(0x000D9488);
  static const Color glowMint = Color(0x59A7F3D0);
  static const Color glowMintFade = Color(0x00A7F3D0);

  /// Glass fill shared by cards and bars.
  static const LinearGradient glassGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[glassTop, glassBottom],
  );

  /// Colour for an amount: emerald owed to you, rose owed by you.
  static Color forBalance(int paise) {
    if (paise > 0) return credit;
    if (paise < 0) return debit;
    return neutral;
  }

  /// Soft background tint that pairs with [forBalance].
  static Color tintForBalance(int paise) {
    if (paise > 0) return creditSoft;
    if (paise < 0) return debitSoft;
    return neutralSoft;
  }
}
