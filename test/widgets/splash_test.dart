import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/core/data/local_prefs_service.dart';
import 'package:vexa_finance/features/splash/presentation/pages/splash_page.dart';
import 'package:vexa_finance/shared/design_system/vx_components.dart';

void main() {
  testWidgets('splash: the mark starts at the exact centre of the screen',
      (tester) async {
    LocalPrefsService.resetForTesting();
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: SplashPage())),
    );
    await tester.pump();

    // Before the wordmark rises, the tile is where the native splash put it.
    final center = tester.getCenter(find.byType(VxLogoMark));
    expect(center.dx, closeTo(412 / 2, 0.5));
    expect(center.dy, closeTo(915 / 2, 0.5));

    // Unmount before the sequence navigates away.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
}
