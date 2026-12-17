import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:isar/isar.dart';
import 'package:vexa_finance/core/data/isar/isar_subcategory.dart';
import 'package:vexa_finance/core/data/isar/isar_wallet_category.dart';
import 'package:vexa_finance/core/data/local_prefs_service.dart';
import 'package:vexa_finance/core/providers/isar_provider.dart';
import 'package:vexa_finance/core/providers/settings_provider.dart';
import 'package:vexa_finance/core/theme/app_theme.dart';
import 'package:vexa_finance/features/home/presentation/providers/home_provider.dart';
import 'package:vexa_finance/features/shell/presentation/pages/main_shell.dart';

import 'test_isar.dart';

/// Mounts the real [MainShell] (all five tabs, real providers) on a real,
/// empty Isar database, skipping splash/onboarding/tutorial.
class AppHarness {
  AppHarness._(this.isar, this.container);

  static final _open = <Isar>[];

  /// Call from `tearDownAll`.
  static Future<void> closeAll() async {
    // Best effort: a transaction scheduled in a widget test's fake-async zone
    // may never resolve, which would block close() forever. Each test uses
    // its own temp database, so an unclosed one is harmless.
    for (final i in _open) {
      if (!i.isOpen) continue;
      try {
        await closeTestIsar(i).timeout(const Duration(seconds: 2));
      } catch (_) {}
    }
    _open.clear();
  }
  final Isar isar;
  final ProviderContainer container;

  static Future<AppHarness> start(WidgetTester tester,
      {List<Override> overrides = const [],
      ThemeMode theme = ThemeMode.dark}) async {
    LocalPrefsService.resetForTesting();
    await LocalPrefsService.setBool('tutorial_shown', true);
    await LocalPrefsService.setBool('savings_explained', true);
    await initializeDateFormatting('es', null);
    final isar = (await tester.runAsync(openTestIsar))!;
    final container = ProviderContainer(overrides: [
      isarProvider.overrideWithValue(isar),
      ...overrides,
    ]);
    container.read(themeModeProvider.notifier).state = theme;
    await tester.binding.setSurfaceSize(const Size(412, 915));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: Consumer(builder: (context, ref, _) {
        return MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: ref.watch(themeModeProvider),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('es'), Locale('en')],
          locale: const Locale('es'),
          home: const MainShell(),
        );
      }),
    ));
    final h = AppHarness._(isar, container);
    await h.pumpUntil(tester, () => container.read(accountsProvider).isNotEmpty);
    // First launch seeds default categories and subcategories (the Coach's
    // month charts read them). Those Isar writes start in the fake-async
    // zone; until they finish, a write inside `runAsync` would wait forever.
    await h.pumpUntil(
      tester,
      () =>
          isar.isarWalletCategorys.countSync() > 0 &&
          isar.isarSubcategorys.countSync() > 0,
    );
    await h.settle(tester);
    return h;
  }

  /// Settles until [condition] holds (max ~10 s of real time).
  Future<void> pumpUntil(WidgetTester tester, bool Function() condition) async {
    for (var i = 0; i < 100 && !condition(); i++) {
      await settle(tester, rounds: 1);
    }
    if (!condition()) throw StateError('pumpUntil: condition never met');
  }

  /// Lets real async work (Isar, prefs) complete, then pumps frames.
  Future<void> settle(WidgetTester tester, {int rounds = 3}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  /// Creator chains of every overflowing Flex currently laid out — for
  /// diagnosing layout bugs.
  static List<String> overflowingFlexes(WidgetTester tester) {
    final out = <String>[];
    void visit(RenderObject r) {
      if (r is RenderFlex && r.toStringShort().contains('OVERFLOWING')) {
        out.add('${r.debugCreator}');
      }
      r.visitChildren(visit);
    }
    for (final v in tester.binding.renderViews) {
      visit(v);
    }
    return out;
  }

  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.binding.setSurfaceSize(null);
    // Isar is closed in [closeAll] (tearDownAll, real async zone): closing it
    // here would wait on transactions scheduled inside the fake-async zone.
    _open.add(isar);
  }
}
