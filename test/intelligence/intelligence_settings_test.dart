import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/features/intelligence/presentation/pages/intelligence_page.dart';
import 'package:vexa_finance/core/data/local_prefs_service.dart';
import 'package:vexa_finance/core/network/http_lite_types.dart';
import 'package:vexa_finance/features/intelligence/data/intelligence_api.dart';
import 'package:vexa_finance/features/intelligence/data/intelligence_settings.dart';

({int status, String body}) _fixture(String name) {
  final raw = jsonDecode(
          File('test/fixtures/intelligence/$name').readAsStringSync())
      as Map<String, dynamic>;
  return (status: raw['status'] as int, body: jsonEncode(raw['body']));
}

IntelligenceApi _api(IntelHttpGet get, {String? token}) => IntelligenceApi(
    IntelligenceConfig(baseUrl: 'http://10.0.2.2:8000', token: token),
    httpGet: get);

Future<void> _settle(ProviderContainer c) async {
  for (var i = 0; i < 20 && !c.read(intelligenceSettingsProvider).loaded; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  test('release setup steps only suggest an address the app accepts', () {
    final steps = intelligenceSetupSteps(release: true);
    expect(steps, isNot(contains('http://')));
    final url = steps.split('\n').last;
    expect(validateServiceUrl(url, allowCleartext: false), isNull);
  });

  group('validateServiceUrl', () {
    final valid = [
      'http://10.0.2.2:8000',
      'http://localhost:8000',
      'http://127.0.0.1:8000/',
      'http://192.168.1.20:8000',
      'http://172.16.0.5',
      'http://172.31.255.1:9000',
      'http://my-pc.local:8000',
      'https://intel.example.com',
      'https://intel.example.com/base/path',
      '  https://intel.example.com  ',
    ];
    for (final u in valid) {
      test('accepts $u', () => expect(validateServiceUrl(u), isNull));
    }

    final invalid = {
      '': ServiceUrlProblem.empty,
      '   ': ServiceUrlProblem.empty,
      'ftp://10.0.0.1': ServiceUrlProblem.unsupportedScheme,
      'javascript:alert(1)': ServiceUrlProblem.unsupportedScheme,
      '10.0.2.2:8000': ServiceUrlProblem.unsupportedScheme,
      'http://': ServiceUrlProblem.missingHost,
      'https://user:pass@intel.example.com': ServiceUrlProblem.credentialsInUrl,
      'https://intel.example.com/?token=abc': ServiceUrlProblem.queryOrFragment,
      'https://intel.example.com/#x': ServiceUrlProblem.queryOrFragment,
      'http://intel.example.com': ServiceUrlProblem.insecurePublicHost,
      'http://8.8.8.8:8000': ServiceUrlProblem.insecurePublicHost,
      'http://172.32.0.1': ServiceUrlProblem.insecurePublicHost,
      'http://192.169.1.1': ServiceUrlProblem.insecurePublicHost,
      'http://[': ServiceUrlProblem.malformed,
    };
    invalid.forEach((u, p) {
      test('rejects "$u" as $p', () => expect(validateServiceUrl(u), p));
    });

    test('release builds reject http even on the local network', () {
      expect(validateServiceUrl('http://192.168.1.20:8000', allowCleartext: false),
          ServiceUrlProblem.cleartextNotAllowed);
      expect(validateServiceUrl('https://intel.example.com', allowCleartext: false),
          isNull);
      final c = IntelligenceSettingsController(MemorySecretStore(),
          allowCleartext: false);
      addTearDown(c.dispose);
      expect(c.save(url: 'http://10.0.2.2:8000'),
          completion(ServiceUrlProblem.cleartextNotAllowed));
    });

    test('every problem has a Spanish message', () {
      for (final p in ServiceUrlProblem.values) {
        expect(serviceUrlProblemMessage(p), isNotEmpty);
      }
    });

    test('normalize trims and drops trailing slashes', () {
      expect(normalizeServiceUrl(' http://10.0.2.2:8000/// '),
          'http://10.0.2.2:8000');
    });
  });

  group('transport errors are classified', () {
    final cases = {
      const NetworkException(NetworkFailureKind.timeout):
          IntelligenceErrorKind.timeout,
      const NetworkException(NetworkFailureKind.unreachable):
          IntelligenceErrorKind.network,
      const NetworkException(NetworkFailureKind.secureConnection):
          IntelligenceErrorKind.insecureConnection,
      const NetworkException(NetworkFailureKind.other):
          IntelligenceErrorKind.network,
      TimeoutException('slow'): IntelligenceErrorKind.timeout,
      const SocketException('refused'): IntelligenceErrorKind.network,
      const HttpException('reset'): IntelligenceErrorKind.network,
    };
    cases.forEach((thrown, kind) {
      test('$thrown → $kind', () async {
        final api = _api((_, _) async => throw thrown);
        await expectLater(
            api.health(),
            throwsA(isA<IntelligenceException>()
                .having((e) => e.kind, 'kind', kind)
                .having((e) => e.userMessage, 'msg', isNotEmpty)));
      });
    });

    test('timeout message is distinct from network message', () {
      expect(
          const IntelligenceException(IntelligenceErrorKind.timeout).userMessage,
          isNot(const IntelligenceException(IntelligenceErrorKind.network)
              .userMessage));
    });
  });

  group('health & connection check', () {
    test('health parses the contract fixture', () async {
      final seen = <Uri>[];
      final h = await _api((uri, _) async {
        seen.add(uri);
        return _fixture('health.json');
      }).health();
      expect(h.ok, isTrue);
      expect(h.version, '1.1.0');
      expect(h.modelVersion, 'logit-v1');
      expect(seen.single.toString(), 'http://10.0.2.2:8000/v1/health');
    });

    test('malformed health payload is a badResponse, not success', () async {
      for (final body in ['{"version":"1"}', '[]', 'not json', '']) {
        await expectLater(
            _api((_, _) async => (status: 200, body: body)).health(),
            throwsA(isA<IntelligenceException>().having(
                (e) => e.kind, 'kind', IntelligenceErrorKind.badResponse)));
      }
    });

    test('authorized when /v1/auth/check accepts the token', () async {
      final headers = <Map<String, String>>[];
      final r = await _api((uri, h) async {
        headers.add(h);
        return uri.path.endsWith('/health')
            ? _fixture('health.json')
            : _fixture('auth_check.json');
      }, token: 'tok').checkConnection();
      expect(r.authorized, isTrue);
      expect(r.authRequired, isFalse);
      expect(headers.every((h) => h['Authorization'] == 'Bearer tok'), isTrue);
    });

    test('rejected token → authorized false (service reachable)', () async {
      final r = await _api((uri, _) async => uri.path.endsWith('/health')
          ? _fixture('health.json')
          : (status: 401, body: '{"detail":"unauthorized"}')).checkConnection();
      expect(r.authorized, isFalse);
      expect(r.health.ok, isTrue);
    });

    test('older service without /v1/auth/check → unverified, not success',
        () async {
      final r = await _api((uri, _) async => uri.path.endsWith('/health')
          ? _fixture('health.json')
          : (status: 404, body: '{"detail":"Not Found"}')).checkConnection();
      expect(r.authorized, isNull);
    });

    test('unreachable service propagates the error', () async {
      await expectLater(
          _api((_, _) async =>
                  throw const NetworkException(NetworkFailureKind.unreachable))
              .checkConnection(),
          throwsA(isA<IntelligenceException>()
              .having((e) => e.kind, 'kind', IntelligenceErrorKind.network)));
    });

    test('server error on auth check propagates (no false positive)',
        () async {
      await expectLater(
          _api((uri, _) async => uri.path.endsWith('/health')
              ? _fixture('health.json')
              : (status: 500, body: '')).checkConnection(),
          throwsA(isA<IntelligenceException>()
              .having((e) => e.kind, 'kind', IntelligenceErrorKind.badResponse)));
    });
  });

  group('IntelligenceSettingsController', () {
    late MemorySecretStore secrets;
    late ProviderContainer c;

    setUp(() {
      LocalPrefsService.resetForTesting();
      secrets = MemorySecretStore();
      c = ProviderContainer(overrides: [
        secretStoreProvider.overrideWithValue(secrets),
      ]);
    });
    tearDown(() => c.dispose());

    test('starts from the build configuration (none in tests)', () async {
      await _settle(c);
      final s = c.read(intelligenceSettingsProvider);
      expect(s.loaded, isTrue);
      expect(s.source, IntelligenceConfigSource.none);
      expect(s.config.isConfigured, isFalse);
      expect(c.read(intelligenceApiProvider).config.isConfigured, isFalse);
    });

    test('invalid URL is not saved', () async {
      await _settle(c);
      final problem = await c
          .read(intelligenceSettingsProvider.notifier)
          .save(url: 'http://intel.example.com', token: 'x');
      expect(problem, ServiceUrlProblem.insecurePublicHost);
      expect(c.read(intelligenceSettingsProvider).config.isConfigured, isFalse);
      expect(await LocalPrefsService.getString(kIntelligenceUrlPrefKey), isNull);
      expect(secrets.values, isEmpty);
    });

    test('save stores URL in prefs and token ONLY in the secret store',
        () async {
      await _settle(c);
      final problem = await c
          .read(intelligenceSettingsProvider.notifier)
          .save(url: 'http://192.168.1.20:8000/', token: '  tok-123 ');
      expect(problem, isNull);
      final s = c.read(intelligenceSettingsProvider);
      expect(s.source, IntelligenceConfigSource.runtime);
      expect(s.config.baseUrl, 'http://192.168.1.20:8000');
      expect(s.config.token, 'tok-123');
      expect(await LocalPrefsService.getString(kIntelligenceUrlPrefKey),
          'http://192.168.1.20:8000');
      expect(secrets.values[kIntelligenceTokenSecretKey], 'tok-123');
      // The API follows the settings.
      expect(c.read(intelligenceApiProvider).config.baseUrl,
          'http://192.168.1.20:8000');
    });

    test('runtime settings are restored on next launch', () async {
      await _settle(c);
      await c
          .read(intelligenceSettingsProvider.notifier)
          .save(url: 'https://intel.example.com', token: 'abc');
      final c2 = ProviderContainer(overrides: [
        secretStoreProvider.overrideWithValue(secrets),
      ]);
      addTearDown(c2.dispose);
      c2.read(intelligenceSettingsProvider);
      await _settle(c2);
      final s = c2.read(intelligenceSettingsProvider);
      expect(s.source, IntelligenceConfigSource.runtime);
      expect(s.config.baseUrl, 'https://intel.example.com');
      expect(s.config.token, 'abc');
    });

    test('null token keeps the stored one; empty token removes it', () async {
      await _settle(c);
      final n = c.read(intelligenceSettingsProvider.notifier);
      await n.save(url: 'http://10.0.2.2:8000', token: 'first');
      await n.save(url: 'http://10.0.2.2:9000');
      expect(c.read(intelligenceSettingsProvider).config.token, 'first');
      await n.save(url: 'http://10.0.2.2:9000', token: '');
      expect(c.read(intelligenceSettingsProvider).config.token, isNull);
      expect(secrets.values, isEmpty);
    });

    test('clear removes URL and token and falls back to build config',
        () async {
      await _settle(c);
      final n = c.read(intelligenceSettingsProvider.notifier);
      await n.save(url: 'http://10.0.2.2:8000', token: 't');
      await n.clear();
      final s = c.read(intelligenceSettingsProvider);
      expect(s.source, IntelligenceConfigSource.none);
      expect(await LocalPrefsService.getString(kIntelligenceUrlPrefKey), isNull);
      expect(secrets.values, isEmpty);
    });

    test('a tampered stored URL is ignored, not used', () async {
      await LocalPrefsService.setString(
          kIntelligenceUrlPrefKey, 'http://evil.example.com');
      final c2 = ProviderContainer(overrides: [
        secretStoreProvider.overrideWithValue(secrets),
      ]);
      addTearDown(c2.dispose);
      c2.read(intelligenceSettingsProvider);
      await _settle(c2);
      expect(c2.read(intelligenceSettingsProvider).config.isConfigured, isFalse);
    });

    test('connection status reflects the real check and resets on change',
        () async {
      var reachable = true;
      final c2 = ProviderContainer(overrides: [
        secretStoreProvider.overrideWithValue(secrets),
        intelligenceHttpProvider.overrideWithValue((uri, _) async {
          if (!reachable) {
            throw const NetworkException(NetworkFailureKind.timeout);
          }
          return uri.path.endsWith('/health')
              ? _fixture('health.json')
              : _fixture('auth_check.json');
        }),
      ]);
      addTearDown(c2.dispose);
      c2.read(intelligenceSettingsProvider);
      await _settle(c2);

      // Not configured → explicit failure, no network call.
      await c2.read(connectionStatusProvider.notifier).check();
      expect(
          (c2.read(connectionStatusProvider) as ConnectionFailed).error.kind,
          IntelligenceErrorKind.notConfigured);

      await c2
          .read(intelligenceSettingsProvider.notifier)
          .save(url: 'http://10.0.2.2:8000');
      expect(c2.read(connectionStatusProvider), isA<ConnectionUnknown>());
      await c2.read(connectionStatusProvider.notifier).check();
      final ok = c2.read(connectionStatusProvider) as ConnectionOk;
      expect(ok.check.authorized, isTrue);

      reachable = false;
      await c2.read(connectionStatusProvider.notifier).check();
      expect(
          (c2.read(connectionStatusProvider) as ConnectionFailed).error.kind,
          IntelligenceErrorKind.timeout);
    });
  });
}
