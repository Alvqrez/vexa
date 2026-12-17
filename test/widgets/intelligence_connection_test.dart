import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/core/data/local_prefs_service.dart';
import 'package:vexa_finance/core/network/http_lite_types.dart';
import 'package:vexa_finance/core/theme/app_theme.dart';
import 'package:vexa_finance/features/intelligence/data/intelligence_api.dart';
import 'package:vexa_finance/features/intelligence/data/intelligence_settings.dart';
import 'package:vexa_finance/features/intelligence/presentation/pages/intelligence_page.dart';

({int status, String body}) _fixture(String name) {
  final raw = jsonDecode(
          File('test/fixtures/intelligence/$name').readAsStringSync())
      as Map<String, dynamic>;
  return (status: raw['status'] as int, body: jsonEncode(raw['body']));
}

/// Fake service: health + auth check from fixtures; data endpoints 503 so
/// the page shows its honest "no data" state instead of numbers.
class _FakeService {
  bool reachable = true;
  String? requiredToken;
  final calls = <Uri>[];

  Future<({int status, String body})> get(
      Uri uri, Map<String, String> headers) async {
    calls.add(uri);
    if (!reachable) {
      throw const NetworkException(NetworkFailureKind.unreachable);
    }
    if (uri.path == '/v1/health') return _fixture('health.json');
    if (requiredToken != null &&
        headers['Authorization'] != 'Bearer $requiredToken') {
      return (status: 401, body: '{"detail":"unauthorized"}');
    }
    if (uri.path == '/v1/auth/check') return _fixture('auth_check.json');
    return (status: 503, body: '{"detail":"market data unavailable"}');
  }
}

Future<(ProviderContainer, MemorySecretStore)> _pump(
    WidgetTester tester, _FakeService svc, {ThemeMode mode = ThemeMode.dark}) async {
  LocalPrefsService.resetForTesting();
  final secrets = MemorySecretStore();
  final container = ProviderContainer(overrides: [
    secretStoreProvider.overrideWithValue(secrets),
    intelligenceHttpProvider.overrideWithValue(svc.get),
  ]);
  addTearDown(container.dispose);
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      home: const IntelligencePage(),
    ),
  ));
  await tester.pumpAndSettle();
  return (container, secrets);
}

Future<void> _openSheetAndSave(WidgetTester tester,
    {required String url, String? token}) async {
  await tester.enterText(find.byKey(const Key('intel-url')), url);
  if (token != null) {
    await tester.enterText(find.byKey(const Key('intel-token')), token);
  }
  await tester.tap(find.byKey(const Key('intel-test')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('unconfigured: honest empty state, no network calls',
      (tester) async {
    final svc = _FakeService();
    await _pump(tester, svc);
    expect(find.text('El servicio de análisis no está conectado'), findsOneWidget);
    expect(find.byKey(const Key('intel-connect')), findsOneWidget);
    expect(svc.calls, isEmpty);
  });

  testWidgets('invalid URL shows a specific error and saves nothing',
      (tester) async {
    final svc = _FakeService();
    final (container, _) = await _pump(tester, svc);
    await tester.tap(find.byKey(const Key('intel-connect')));
    await tester.pumpAndSettle();

    await _openSheetAndSave(tester, url: 'http://intel.example.com');
    expect(
        find.text(serviceUrlProblemMessage(ServiceUrlProblem.insecurePublicHost)),
        findsOneWidget);
    expect(container.read(intelligenceSettingsProvider).config.isConfigured,
        isFalse);
    expect(svc.calls, isEmpty);
  });

  testWidgets('valid URL connects, shows version, page leaves empty state',
      (tester) async {
    final svc = _FakeService();
    final (container, secrets) = await _pump(tester, svc);
    await tester.tap(find.byKey(const Key('intel-connect')));
    await tester.pumpAndSettle();

    await _openSheetAndSave(tester, url: 'http://10.0.2.2:8000', token: 'tok');
    expect(find.text('Conectado'), findsWidgets);
    expect(find.textContaining('Versión 1.1.0'), findsOneWidget);
    expect(secrets.values[kIntelligenceTokenSecretKey], 'tok');

    // Close the sheet: the page now shows the connection chip and the
    // service's own "no data" errors — never fabricated numbers.
    await tester.tapAt(const Offset(200, 40));
    await tester.pumpAndSettle();
    expect(find.text('El servicio de análisis no está conectado'), findsNothing);
    expect(find.byKey(const Key('intel-chip')), findsOneWidget);
    expect(find.textContaining('10.0.2.2:8000'), findsOneWidget);
    expect(
        find.text(const IntelligenceException(IntelligenceErrorKind.unavailable)
            .userMessage),
        findsWidgets);
    expect(container.read(connectionStatusProvider), isA<ConnectionOk>());
  });

  testWidgets('rejected token is reported as such, not as connected',
      (tester) async {
    final svc = _FakeService()..requiredToken = 'right';
    await _pump(tester, svc);
    await tester.tap(find.byKey(const Key('intel-connect')));
    await tester.pumpAndSettle();
    await _openSheetAndSave(tester, url: 'http://10.0.2.2:8000', token: 'wrong');
    expect(find.text('El servicio responde, pero rechazó el token'),
        findsOneWidget);
    expect(find.text('Conectado'), findsNothing);
  });

  testWidgets('unreachable service shows the network message; disconnect resets',
      (tester) async {
    final svc = _FakeService()..reachable = false;
    final (container, secrets) = await _pump(tester, svc, mode: ThemeMode.light);
    await tester.tap(find.byKey(const Key('intel-connect')));
    await tester.pumpAndSettle();
    await _openSheetAndSave(tester, url: 'http://192.168.1.20:8000', token: 't');
    expect(find.text('Sin conexión'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const Key('intel-status')),
            matching: find.text(
                const IntelligenceException(IntelligenceErrorKind.network)
                    .userMessage)),
        findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('intel-disconnect')));
    await tester.tap(find.byKey(const Key('intel-disconnect')));
    await tester.pumpAndSettle();
    expect(container.read(intelligenceSettingsProvider).config.isConfigured,
        isFalse);
    expect(secrets.values, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
