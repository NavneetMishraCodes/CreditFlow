import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:credit_flow/theme/theme_controller.dart';
import 'package:credit_flow/utils/app_colors.dart';
import 'package:credit_flow/utils/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('light and dark palettes are complete and distinct', () {
    const light = KhataColors.light;
    const dark = KhataColors.dark;

    expect(light.isDark, isFalse);
    expect(dark.isDark, isTrue);

    // Every token is a real colour in both palettes, and the two are not the
    // same object with a filter applied.
    expect(light.textPrimary, isNot(dark.textPrimary));
    expect(light.background, isNot(dark.background));
    expect(light.glassTop, isNot(dark.glassTop));

    // Readability: ink is dark on light, light on dark.
    expect(light.textPrimary.computeLuminance(), lessThan(0.2));
    expect(dark.textPrimary.computeLuminance(), greaterThan(0.6));
    expect(dark.textSecondary.computeLuminance(), greaterThan(0.3));

    // Semantic colours stay distinguishable in dark mode.
    expect(dark.credit, isNot(dark.debit));
    expect(dark.creditSoft, isNot(dark.debitSoft));
  });

  test('balance colours follow the palette', () {
    for (final k in <KhataColors>[KhataColors.light, KhataColors.dark]) {
      expect(k.forBalance(1), k.credit);
      expect(k.forBalance(-1), k.debit);
      expect(k.forBalance(0), k.neutral);
      expect(k.tintForBalance(1), k.creditSoft);
      expect(k.tintForBalance(-1), k.debitSoft);
    }
  });

  testWidgets('KhataColors.of resolves the active theme', (tester) async {
    // A distinct key per pump forces a fresh subtree, so the assertion cannot
    // read a stale palette from the previous frame.
    Future<KhataColors> resolve(ThemeData theme, String tag) async {
      late KhataColors resolved;
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey<String>(tag),
          theme: theme,
          darkTheme: theme,
          themeMode: ThemeMode.light,
          home: Builder(
            builder: (context) {
              resolved = KhataColors.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      return resolved;
    }

    expect((await resolve(AppTheme.dark(), 'dark')).isDark, isTrue);
    expect((await resolve(AppTheme.light(), 'light')).isDark, isFalse);
  });

  test('both themes expose a full Material colour scheme', () {
    final light = AppTheme.light();
    final dark = AppTheme.dark();

    expect(light.brightness, Brightness.light);
    expect(dark.brightness, Brightness.dark);
    expect(dark.colorScheme.onSurface, KhataColors.dark.textPrimary);
    expect(light.colorScheme.onSurface, KhataColors.light.textPrimary);
    // Scaffolds stay transparent so the shared backdrop shows through.
    expect(light.scaffoldBackgroundColor, Colors.transparent);
    expect(dark.scaffoldBackgroundColor, Colors.transparent);
  });

  test('theme preference is persisted and restored', () async {
    final first = ThemeController();
    await first.load();
    expect(first.mode, ThemeMode.system);

    await first.setMode(ThemeMode.dark);
    expect(first.mode, ThemeMode.dark);
    first.dispose();

    final restored = ThemeController();
    await restored.load();
    expect(restored.mode, ThemeMode.dark);

    await restored.setMode(ThemeMode.light);
    final again = ThemeController();
    await again.load();
    expect(again.mode, ThemeMode.light);
  });
}
