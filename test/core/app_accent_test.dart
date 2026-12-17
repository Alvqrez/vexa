import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/core/data/local_prefs_service.dart';
import 'package:vexa_finance/core/providers/appearance_provider.dart';
import 'package:vexa_finance/core/theme/app_accent.dart';
import 'package:vexa_finance/core/theme/app_colors.dart';

List<int> _solid(int r, int g, int b, {int n = 100}) => [
  for (var i = 0; i < n; i++) ...[r, g, b, 255],
];

void main() {
  test('every preset has a colour except "De mi foto"; none is violet', () {
    for (final c in AccentChoice.values) {
      if (c == AccentChoice.photo) {
        expect(c.preset, isNull);
        continue;
      }
      final hue = HSLColor.fromColor(c.preset!).hue;
      expect(hue >= 255 && hue <= 300, isFalse, reason: c.label);
    }
  });

  test('a red photo gives a red, readable accent', () {
    final c = HSLColor.fromColor(accentFromPixels(_solid(200, 30, 30)));
    expect(c.hue < 15 || c.hue > 345, isTrue);
    expect(c.lightness, inInclusiveRange(0.53, 0.68)); // 8-bit rounding
    expect(c.saturation, greaterThanOrEqualTo(0.45));
  });

  test('colourful pixels win over a grey background', () {
    final px = [..._solid(120, 120, 120, n: 80), ..._solid(30, 160, 60, n: 20)];
    final hue = HSLColor.fromColor(accentFromPixels(px)).hue;
    expect(hue, inInclusiveRange(100, 160)); // green
  });

  test('a grey photo stays grey (not forced into a colour)', () {
    final c = HSLColor.fromColor(accentFromPixels(_solid(90, 90, 95)));
    expect(c.saturation, lessThanOrEqualTo(0.12));
  });

  test('empty or transparent images fall back to Ion blue', () {
    expect(accentFromPixels(const []), kDefaultAccent);
    expect(accentFromPixels(const [255, 0, 0, 0]), kDefaultAccent);
  });

  test('settings resolve: preset, photo colour, photo without colour', () {
    expect(
      const AccentSettings(choice: AccentChoice.red).color,
      AccentChoice.red.preset,
    );
    const own = Color(0xFF12AB34);
    expect(
      const AccentSettings(choice: AccentChoice.photo, photoColor: own).color,
      own,
    );
    expect(
      const AccentSettings(choice: AccentChoice.photo).color,
      kDefaultAccent,
    );
  });

  test('AppColors follow AppAccent.current', () {
    final saved = AppAccent.current;
    addTearDown(() => AppAccent.current = saved);
    AppAccent.current = AccentChoice.green.preset!;
    expect(AppColors.accent, AccentChoice.green.preset);
    expect(AppColors.accentSurface.a, closeTo(0x24 / 255, 0.01));
    expect(accentChoiceFromIndex(99), AccentChoice.blue);
  });

  test('choosing a colour applies it at once and survives a restart', () async {
    final saved = AppAccent.current;
    addTearDown(() => AppAccent.current = saved);
    LocalPrefsService.resetForTesting();
    final c1 = ProviderContainer();
    addTearDown(c1.dispose);
    c1.read(accentProvider);
    await Future<void>.delayed(Duration.zero);
    await c1.read(accentProvider.notifier).choose(AccentChoice.orange);
    expect(AppAccent.current, AccentChoice.orange.preset);

    AppAccent.current = kDefaultAccent;
    await preloadAccent();
    expect(AppAccent.current, AccentChoice.orange.preset);

    // "De mi foto" without a cover photo paints Ion blue (nothing invented).
    await c1.read(accentProvider.notifier).choose(AccentChoice.photo);
    expect(AppAccent.current, kDefaultAccent);
  });
}
