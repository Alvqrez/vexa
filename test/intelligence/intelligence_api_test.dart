import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/features/intelligence/data/intelligence_api.dart';

/// Contract tests: fixtures are real responses of intelligence_service,
/// regenerated with `intelligence_service/scripts/export_contract_fixtures.py`
/// (synthetic prices — values are meaningless, the SHAPE is what is tested).
({int status, String body}) _fixture(String name) {
  final raw = jsonDecode(
          File('test/fixtures/intelligence/$name').readAsStringSync())
      as Map<String, dynamic>;
  return (status: raw['status'] as int, body: jsonEncode(raw['body']));
}

IntelligenceApi _api(({int status, String body}) Function(Uri) respond,
        {String? token, List<Map<String, String>>? seenHeaders,
        List<Uri>? seenUris}) =>
    IntelligenceApi(
      IntelligenceConfig(baseUrl: 'http://svc.test/', token: token),
      httpGet: (uri, headers) async {
        seenHeaders?.add(headers);
        seenUris?.add(uri);
        return respond(uri);
      },
    );

void main() {
  group('contract parsing', () {
    test('analysis', () async {
      final a = await _api((_) => _fixture('analysis.json'))
          .analysis('btc', 'MXN');
      expect(a.dataPoints, 400);
      expect(a.lastClose, greaterThan(0));
      expect(a.indicators['rsi_14'], isNotNull);
      expect(a.indicators['macd_hist'], isNotNull);
      expect(a.indicators['change_30d'], isNotNull);
      expect(a.trend, isNot('unknown'));
      expect(a.regimeLabel, isNot('unknown'));
      expect(a.regimeExplanation, isNotEmpty);
      expect(a.series, hasLength(10));
      expect(a.staleWarning, isNull);
    });

    test('forecast carries interval, baseline, evaluation and backtest',
        () async {
      final f = await _api((_) => _fixture('forecast_7d.json'))
          .forecast('btc', 'mxn', 7);
      expect(f.horizonDays, 7);
      expect(f.modelVersion, 'logit-v1');
      expect(f.probLow, lessThanOrEqualTo(f.probUp));
      expect(f.probHigh, greaterThanOrEqualTo(f.probUp));
      expect(f.baselineProbUp, inInclusiveRange(0, 1));
      expect(f.evaluation.nTest, greaterThan(0));
      expect(f.evaluation.verdict,
          isIn(['evidence_of_skill', 'inconclusive', 'no_skill',
              'insufficient_data']));
      expect(f.evaluation.skillLow, isNotNull);
      expect(f.strategyReturn, isNotNull);
      expect(f.buyHoldReturn, isNotNull);
      expect(f.costPerTrade, 0.005);
      expect(f.disclaimer, contains('No es asesoría'));
    });

    test('performance with no resolved predictions keeps nulls', () async {
      final p = await _api((_) => _fixture('performance.json'))
          .performance('btc', 'mxn');
      expect(p.total, 1);
      expect(p.pending, 1);
      expect(p.brierModel, isNull);
      expect(p.degraded, isNull);
    });
  });

  group('requests', () {
    test('builds URL, lower-cases vs, strips trailing slash, sends token',
        () async {
      final headers = <Map<String, String>>[];
      final uris = <Uri>[];
      await _api((_) => _fixture('forecast_7d.json'),
              token: 't0k', seenHeaders: headers, seenUris: uris)
          .forecast('btc', 'MXN', 7);
      expect(uris.single.toString(),
          'http://svc.test/v1/assets/btc/forecast?vs=mxn&horizon_days=7');
      expect(headers.single['Authorization'], 'Bearer t0k');
    });

    test('no Authorization header without a token', () async {
      final headers = <Map<String, String>>[];
      await _api((_) => _fixture('analysis.json'), seenHeaders: headers)
          .analysis('btc', 'mxn');
      expect(headers.single.containsKey('Authorization'), isFalse);
    });
  });

  group('errors', () {
    Future<IntelligenceErrorKind> kindOf(Future<Object?> f) async {
      try {
        await f;
      } on IntelligenceException catch (e) {
        return e.kind;
      }
      fail('expected IntelligenceException');
    }

    test('not configured', () async {
      final api = IntelligenceApi(const IntelligenceConfig(baseUrl: ''),
          httpGet: (_, _) async => fail('must not call the network'));
      expect(await kindOf(api.analysis('btc', 'mxn')),
          IntelligenceErrorKind.notConfigured);
    });

    test('422 and 404 surface the server detail', () async {
      try {
        await _api((_) => _fixture('error_422.json')).forecast('btc', 'mxn', 3);
        fail('expected error');
      } on IntelligenceException catch (e) {
        expect(e.kind, IntelligenceErrorKind.invalidRequest);
        expect(e.userMessage, contains('horizon_days'));
      }
      expect(
          await kindOf(_api((_) => _fixture('error_404.json'))
              .analysis('doge', 'mxn')),
          IntelligenceErrorKind.invalidRequest);
    });

    test('status mapping', () async {
      for (final (status, kind) in [
        (401, IntelligenceErrorKind.unauthorized),
        (403, IntelligenceErrorKind.unauthorized),
        (503, IntelligenceErrorKind.unavailable),
        (500, IntelligenceErrorKind.badResponse),
      ]) {
        expect(
            await kindOf(_api((_) => (status: status, body: '{}'))
                .analysis('btc', 'mxn')),
            kind,
            reason: 'HTTP $status');
      }
    });

    test('network failure', () async {
      final api = IntelligenceApi(
          const IntelligenceConfig(baseUrl: 'http://svc.test'),
          httpGet: (_, _) async => throw const SocketException('down'));
      expect(await kindOf(api.analysis('btc', 'mxn')),
          IntelligenceErrorKind.network);
    });

    test('malformed body and missing prob_up are bad responses', () async {
      expect(
          await kindOf(_api((_) => (status: 200, body: 'not json'))
              .analysis('btc', 'mxn')),
          IntelligenceErrorKind.badResponse);
      expect(
          await kindOf(_api((_) => (status: 200, body: '{"horizon_days":7}'))
              .forecast('btc', 'mxn', 7)),
          IntelligenceErrorKind.badResponse);
    });
  });
}
