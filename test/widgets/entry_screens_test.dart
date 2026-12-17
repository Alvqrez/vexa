import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/core/data/local_prefs_service.dart';
import 'package:vexa_finance/core/services/local_auth_service.dart';
import 'package:vexa_finance/core/theme/app_theme.dart';
import 'package:vexa_finance/features/auth/presentation/pages/lock_screen_page.dart';
import 'package:vexa_finance/features/auth/presentation/pages/login_page.dart';
import 'package:vexa_finance/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:vexa_finance/shared/design_system/vx_components.dart';

import '../helpers/app_harness.dart';

Future<void> _pump(WidgetTester tester, Widget page,
    {Size size = const Size(412, 915), ThemeMode mode = ThemeMode.dark}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    child: MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      home: page,
    ),
  ));
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tapPill(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(VxPillButton, label));
  await _settle(tester);
}

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    LocalPrefsService.resetForTesting();
  });

  testWidgets('Login (registro): centred mark, grouped fields, validation',
      (tester) async {
    await _pump(tester, const LoginPage());
    expect(find.byType(VxLogoMark), findsOneWidget);
    expect(find.text('Crea tu cuenta'), findsOneWidget);
    expect(find.byType(VxGlassField), findsNWidgets(3));
    expect(AppHarness.overflowingFlexes(tester), isEmpty);

    await _tapPill(tester, 'Crear cuenta');
    expect(find.text('Introduce un email válido'), findsOneWidget);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'ana@correo.test');
    await tester.enterText(fields.at(1), '1234');
    await tester.enterText(fields.at(2), '9999');
    await _tapPill(tester, 'Crear cuenta');
    expect(find.text('Las contraseñas no coinciden'), findsOneWidget);
  });

  testWidgets('Login (cuenta existente): wrong password shows the error',
      (tester) async {
    await LocalAuthService.setupAccount('ana@correo.test', 'secreta');
    await _pump(tester, const LoginPage(), mode: ThemeMode.light);
    expect(find.text('Bienvenido de vuelta'), findsOneWidget);
    expect(find.byType(VxGlassField), findsNWidgets(2));
    await tester.enterText(find.byType(TextField).at(1), 'otra');
    await _tapPill(tester, 'Entrar');
    expect(find.text('Email o contraseña incorrectos'), findsOneWidget);
    expect(find.text('¿Olvidaste tu contraseña?'), findsOneWidget);
  });

  testWidgets('Bloqueo: glass keypad, wrong PIN counts attempts',
      (tester) async {
    await LocalAuthService.setPin('1234');
    await _pump(tester, const LockScreenPage(), size: const Size(360, 640));
    expect(find.text('Introduce tu PIN'), findsOneWidget);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('1'));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await _settle(tester);
    expect(find.text('PIN incorrecto. 4 intentos restantes'), findsOneWidget);
  });

  testWidgets('Introducción: centred mark, white pill advances the slides',
      (tester) async {
    await _pump(tester, const OnboardingPage(), size: const Size(360, 720));
    expect(find.byType(VxLogoMark), findsOneWidget);
    expect(find.text('Omitir'), findsOneWidget);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    await _tapPill(tester, 'Continuar');
    expect(find.textContaining('hábitos financieros'), findsOneWidget);
    await tester.tap(find.text('Omitir'));
    await _settle(tester);
    expect(find.text('Tu moneda'), findsOneWidget);
    expect(find.widgetWithText(VxPillButton, 'Comenzar'), findsOneWidget);
    await tester.tap(find.text('Peso mexicano'));
    await _settle(tester);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
  });
}
