import 'dart:async';
import 'dart:convert';

import '../../../core/network/http_lite.dart';

/// Client for the Vexa Intelligence service (intelligence_service/).
/// Contract: docs/intelligence/API_CONTRACT.md.
///
/// Configuration, highest precedence first:
///   1. Runtime settings saved from the Intelligence screen (URL in local
///      prefs, token in secure storage) — see intelligence_settings.dart.
///   2. Compile-time defines:
///      flutter run --dart-define=VEXA_INTELLIGENCE_URL=http://10.0.2.2:8000
///      (optional) --dart-define=VEXA_INTELLIGENCE_TOKEN=...
///
/// The token only authorises access to the user's OWN service instance. No
/// third-party credential ever lives in the app: market-data keys, if any,
/// are configured on the server.
class IntelligenceConfig {
  const IntelligenceConfig({required this.baseUrl, this.token});

  final String baseUrl;
  final String? token;

  static const fromEnvironment = IntelligenceConfig(
    baseUrl: String.fromEnvironment('VEXA_INTELLIGENCE_URL'),
    token: String.fromEnvironment('VEXA_INTELLIGENCE_TOKEN') == ''
        ? null
        : String.fromEnvironment('VEXA_INTELLIGENCE_TOKEN'),
  );

  bool get isConfigured => baseUrl.isNotEmpty;
}

/// Why a service URL was rejected. Null from [validateServiceUrl] = valid.
enum ServiceUrlProblem {
  empty,
  malformed,
  unsupportedScheme,
  missingHost,
  credentialsInUrl,
  queryOrFragment,
  insecurePublicHost,

  /// Release builds keep Android's HTTPS-only policy (see the debug-only
  /// usesCleartextTraffic in android/app/src/debug/AndroidManifest.xml).
  cleartextNotAllowed,
}

String serviceUrlProblemMessage(ServiceUrlProblem p) => switch (p) {
  ServiceUrlProblem.empty => 'Escribe la dirección del servicio.',
  ServiceUrlProblem.malformed => 'La dirección no es válida.',
  ServiceUrlProblem.unsupportedScheme =>
    'Usa una dirección que empiece con http:// o https://.',
  ServiceUrlProblem.missingHost => 'Falta el servidor en la dirección.',
  ServiceUrlProblem.credentialsInUrl =>
    'No incluyas usuario o contraseña en la dirección; usa el campo de token.',
  ServiceUrlProblem.queryOrFragment =>
    'La dirección no debe llevar parámetros (?…) ni fragmentos (#…).',
  ServiceUrlProblem.insecurePublicHost =>
    'Para servidores públicos usa https://. http:// solo se permite en '
        'tu red local (localhost, 10.x, 192.168.x, 172.16–31.x).',
  ServiceUrlProblem.cleartextNotAllowed =>
    'Esta versión de la app solo se conecta por https://. Pon el '
        'servicio detrás de HTTPS (por ejemplo, un proxy con certificado).',
};

/// True for loopback / RFC1918 / link-local / `.local` hosts, where plain
/// http is acceptable for a self-hosted development service.
bool isPrivateHost(String host) {
  final h = host.toLowerCase();
  if (h == 'localhost' || h.endsWith('.localhost') || h.endsWith('.local')) {
    return true;
  }
  if (h == '::1' || h == '[::1]') return true;
  final parts = h.split('.');
  if (parts.length != 4) return false;
  final o = parts.map(int.tryParse).toList();
  if (o.any((x) => x == null || x < 0 || x > 255)) return false;
  final a = o[0]!, b = o[1]!;
  return a == 127 ||
      a == 10 ||
      (a == 192 && b == 168) ||
      (a == 172 && b >= 16 && b <= 31) ||
      (a == 169 && b == 254);
}

/// Validates a user-entered service base URL. Returns null when valid.
/// [allowCleartext] is false in release builds, where Android blocks http.
ServiceUrlProblem? validateServiceUrl(
  String raw, {
  bool allowCleartext = true,
}) {
  final text = raw.trim();
  if (text.isEmpty) return ServiceUrlProblem.empty;
  // "10.0.2.2:8000" / "javascript:…": tell the user what is missing.
  if (!text.contains('://')) return ServiceUrlProblem.unsupportedScheme;
  final uri = Uri.tryParse(text);
  if (uri == null) return ServiceUrlProblem.malformed;
  if (uri.scheme != 'http' && uri.scheme != 'https') {
    return ServiceUrlProblem.unsupportedScheme;
  }
  if (uri.host.isEmpty) return ServiceUrlProblem.missingHost;
  if (uri.userInfo.isNotEmpty) return ServiceUrlProblem.credentialsInUrl;
  if (uri.hasQuery || uri.hasFragment) return ServiceUrlProblem.queryOrFragment;
  if (uri.scheme == 'http' && !isPrivateHost(uri.host)) {
    return ServiceUrlProblem.insecurePublicHost;
  }
  if (uri.scheme == 'http' && !allowCleartext) {
    return ServiceUrlProblem.cleartextNotAllowed;
  }
  return null;
}

/// Canonical form of a valid URL: trimmed, without trailing slashes.
String normalizeServiceUrl(String raw) {
  var t = raw.trim();
  while (t.endsWith('/')) {
    t = t.substring(0, t.length - 1);
  }
  return t;
}

enum IntelligenceErrorKind {
  notConfigured,
  network,
  timeout,
  insecureConnection,
  unauthorized,
  unavailable,
  invalidRequest,
  badResponse,
}

class IntelligenceException implements Exception {
  const IntelligenceException(this.kind, [this.detail]);
  final IntelligenceErrorKind kind;
  final String? detail;

  String get userMessage => switch (kind) {
    IntelligenceErrorKind.notConfigured =>
      'El servicio de análisis no está configurado.',
    IntelligenceErrorKind.network =>
      'No se pudo conectar con el servicio de análisis. Revisa la '
          'dirección y que el servicio esté en marcha.',
    IntelligenceErrorKind.timeout =>
      'El servicio tardó demasiado en responder. Puede estar '
          'calculando o con poca conexión; inténtalo de nuevo.',
    IntelligenceErrorKind.insecureConnection =>
      'No se pudo establecer una conexión segura (certificado TLS).',
    IntelligenceErrorKind.unauthorized =>
      'El servicio rechazó la credencial configurada.',
    IntelligenceErrorKind.unavailable =>
      'El servicio no tiene datos de mercado disponibles ahora.',
    IntelligenceErrorKind.invalidRequest =>
      detail ?? 'Solicitud no válida para este activo.',
    IntelligenceErrorKind.badResponse =>
      'Respuesta inesperada del servicio de análisis.',
  };

  @override
  String toString() => 'IntelligenceException($kind, $detail)';
}

typedef IntelHttpGet =
    Future<({int status, String body})> Function(
      Uri uri,
      Map<String, String> headers,
    );

Future<({int status, String body})> _defaultGet(
  Uri uri,
  Map<String, String> headers,
) => platformHttpGet(uri, headers, timeout: const Duration(seconds: 30));

/// `GET /v1/health` payload.
class ServiceHealth {
  const ServiceHealth({
    required this.status,
    required this.version,
    required this.dataSource,
    required this.modelVersion,
  });

  final String status;
  final String version;
  final String dataSource;
  final String modelVersion;

  bool get ok => status == 'ok';

  factory ServiceHealth.fromJson(Map<String, dynamic> j) {
    final status = j['status'];
    if (status is! String) {
      throw const IntelligenceException(
        IntelligenceErrorKind.badResponse,
        'health.status',
      );
    }
    return ServiceHealth(
      status: status,
      version: _s(j['version']) ?? '—',
      dataSource: _s(j['data_source']) ?? '—',
      modelVersion: _s(j['model_version']) ?? '—',
    );
  }
}

/// Result of an explicit "Probar conexión": reachability via /v1/health,
/// then credential validity via the authenticated /v1/auth/check.
class ConnectionCheck {
  const ConnectionCheck({
    required this.health,
    required this.authorized,
    this.authRequired,
  });
  final ServiceHealth health;

  /// True = the configured credential was accepted. False = rejected.
  /// Null = the service predates /v1/auth/check (API < 1.1), so the token
  /// could not be verified; never reported as success.
  final bool? authorized;

  /// Whether the service enforces a token at all (null when unknown).
  final bool? authRequired;
}

double? _d(Object? v) => v is num ? v.toDouble() : null;
int _i(Object? v) => v is num ? v.toInt() : 0;
String? _s(Object? v) => v is String ? v : null;
Map<String, dynamic> _m(Object? v) =>
    v is Map<String, dynamic> ? v : const <String, dynamic>{};

class PricePoint {
  const PricePoint(this.date, this.close);
  final DateTime date;
  final double close;
}

class MarketAnalysis {
  const MarketAnalysis({
    required this.asOf,
    required this.lastClose,
    required this.dataPoints,
    required this.historyStart,
    required this.indicators,
    required this.trend,
    required this.regimeLabel,
    required this.regimeExplanation,
    required this.series,
    this.staleWarning,
  });

  final String asOf;
  final double lastClose;
  final int dataPoints;
  final String historyStart;
  final Map<String, double?> indicators;
  final String trend;
  final String regimeLabel;
  final String regimeExplanation;
  final List<PricePoint> series;
  final String? staleWarning;

  factory MarketAnalysis.fromJson(Map<String, dynamic> j) {
    final ind = _m(j['indicators']);
    final macd = _m(ind['macd']);
    final regime = _m(j['regime']);
    return MarketAnalysis(
      asOf: _s(j['as_of']) ?? '',
      lastClose: _d(j['last_close']) ?? 0,
      dataPoints: _i(j['data_points']),
      historyStart: _s(j['history_start']) ?? '',
      indicators: {
        for (final k in const [
          'sma_20',
          'sma_50',
          'sma_200',
          'ema_12',
          'ema_26',
          'rsi_14',
          'volatility_30d',
          'max_drawdown',
          'current_drawdown',
          'change_1d',
          'change_7d',
          'change_30d',
        ])
          k: _d(ind[k]),
        'macd': _d(macd['macd']),
        'macd_signal': _d(macd['signal']),
        'macd_hist': _d(macd['hist']),
      },
      trend: _s(j['trend']) ?? 'unknown',
      regimeLabel: _s(regime['label']) ?? 'unknown',
      regimeExplanation: _s(regime['explanation']) ?? '',
      series: [
        for (final p in (j['series'] as List? ?? const []))
          if (p is Map && p['t'] is String && p['close'] is num)
            PricePoint(
              DateTime.parse(p['t'] as String),
              (p['close'] as num).toDouble(),
            ),
      ],
      staleWarning: _s(j['stale_warning']),
    );
  }
}

class ModelEvaluation {
  const ModelEvaluation({
    required this.nTest,
    required this.verdict,
    this.testStart,
    this.testEnd,
    this.brierModel,
    this.brierBaseline,
    this.accuracy,
    this.skill,
    this.skillLow,
    this.skillHigh,
  });

  final int nTest;
  final String verdict;
  final String? testStart;
  final String? testEnd;
  final double? brierModel;
  final double? brierBaseline;
  final double? accuracy;
  final double? skill;
  final double? skillLow;
  final double? skillHigh;

  factory ModelEvaluation.fromJson(Map<String, dynamic> j) => ModelEvaluation(
    nTest: _i(j['n_test']),
    verdict: _s(j['verdict']) ?? 'insufficient_data',
    testStart: _s(j['test_start']),
    testEnd: _s(j['test_end']),
    brierModel: _d(j['brier_model']),
    brierBaseline: _d(j['brier_baseline']),
    accuracy: _d(j['accuracy']),
    skill: _d(j['skill']),
    skillLow: _d(j['skill_ci_low']),
    skillHigh: _d(j['skill_ci_high']),
  );
}

class Forecast {
  const Forecast({
    required this.horizonDays,
    required this.modelVersion,
    required this.asOf,
    required this.probUp,
    required this.probLow,
    required this.probHigh,
    required this.baselineProbUp,
    required this.nTrain,
    required this.trainStart,
    required this.trainEnd,
    required this.evaluation,
    required this.disclaimer,
    this.strategyReturn,
    this.buyHoldReturn,
    this.trades = 0,
    this.costPerTrade,
    this.staleWarning,
  });

  final int horizonDays;
  final String modelVersion;
  final String asOf;
  final double probUp;
  final double probLow;
  final double probHigh;
  final double baselineProbUp;
  final int nTrain;
  final String trainStart;
  final String trainEnd;
  final ModelEvaluation evaluation;
  final String disclaimer;
  final double? strategyReturn;
  final double? buyHoldReturn;
  final int trades;
  final double? costPerTrade;
  final String? staleWarning;

  factory Forecast.fromJson(Map<String, dynamic> j) {
    final bt = _m(j['backtest']);
    final p = _d(j['prob_up']);
    if (p == null) {
      throw const IntelligenceException(
        IntelligenceErrorKind.badResponse,
        'prob_up',
      );
    }
    return Forecast(
      horizonDays: _i(j['horizon_days']),
      modelVersion: _s(j['model_version']) ?? '?',
      asOf: _s(j['as_of']) ?? '',
      probUp: p,
      probLow: _d(j['prob_low']) ?? p,
      probHigh: _d(j['prob_high']) ?? p,
      baselineProbUp: _d(j['baseline_prob_up']) ?? 0.5,
      nTrain: _i(j['n_train']),
      trainStart: _s(j['train_start']) ?? '',
      trainEnd: _s(j['train_end']) ?? '',
      evaluation: ModelEvaluation.fromJson(_m(j['evaluation'])),
      disclaimer: _s(j['disclaimer']) ?? '',
      strategyReturn: _d(bt['strategy_return']),
      buyHoldReturn: _d(bt['buy_hold_return']),
      trades: _i(bt['trades']),
      costPerTrade: _d(bt['cost_per_trade']),
      staleWarning: _s(j['stale_warning']),
    );
  }
}

class LivePerformance {
  const LivePerformance({
    required this.total,
    required this.resolved,
    required this.pending,
    this.brierModel,
    this.brierBaseline,
    this.hitRate,
    this.skill,
    this.degraded,
  });

  final int total;
  final int resolved;
  final int pending;
  final double? brierModel;
  final double? brierBaseline;
  final double? hitRate;
  final double? skill;
  final bool? degraded;

  factory LivePerformance.fromJson(Map<String, dynamic> j) => LivePerformance(
    total: _i(j['total']),
    resolved: _i(j['resolved']),
    pending: _i(j['pending']),
    brierModel: _d(j['brier_model']),
    brierBaseline: _d(j['brier_baseline']),
    hitRate: _d(j['hit_rate']),
    skill: _d(j['skill']),
    degraded: j['degraded'] is bool ? j['degraded'] as bool : null,
  );
}

class IntelligenceApi {
  IntelligenceApi(this.config, {IntelHttpGet? httpGet})
    : _get = httpGet ?? _defaultGet;

  final IntelligenceConfig config;
  final IntelHttpGet _get;

  Future<Map<String, dynamic>> _json(
    String path,
    Map<String, String> query,
  ) async {
    if (!config.isConfigured) {
      throw const IntelligenceException(IntelligenceErrorKind.notConfigured);
    }
    final base = config.baseUrl.endsWith('/')
        ? config.baseUrl.substring(0, config.baseUrl.length - 1)
        : config.baseUrl;
    final uri = Uri.parse(
      '$base$path',
    ).replace(queryParameters: query.isEmpty ? null : query);
    final headers = {
      'Accept': 'application/json',
      if (config.token != null) 'Authorization': 'Bearer ${config.token}',
    };
    final ({int status, String body}) res;
    try {
      res = await _get(uri, headers);
    } on NetworkException catch (e) {
      throw IntelligenceException(switch (e.kind) {
        NetworkFailureKind.timeout => IntelligenceErrorKind.timeout,
        NetworkFailureKind.secureConnection =>
          IntelligenceErrorKind.insecureConnection,
        _ => IntelligenceErrorKind.network,
      }, e.detail);
    } on TimeoutException catch (e) {
      throw IntelligenceException(IntelligenceErrorKind.timeout, '$e');
    } on IntelligenceException {
      rethrow;
    } on Exception catch (e) {
      // Platform socket/HTTP errors from injected or future clients.
      throw IntelligenceException(IntelligenceErrorKind.network, '$e');
    }
    String? detail() {
      try {
        final d = jsonDecode(res.body);
        return d is Map ? d['detail']?.toString() : null;
      } catch (_) {
        return null;
      }
    }

    switch (res.status) {
      case 200:
        break;
      case 401:
      case 403:
        throw const IntelligenceException(IntelligenceErrorKind.unauthorized);
      case 404:
      case 422:
        throw IntelligenceException(
          IntelligenceErrorKind.invalidRequest,
          detail(),
        );
      case 503:
        throw IntelligenceException(
          IntelligenceErrorKind.unavailable,
          detail(),
        );
      default:
        throw IntelligenceException(
          IntelligenceErrorKind.badResponse,
          'HTTP ${res.status}',
        );
    }
    try {
      final d = jsonDecode(res.body);
      if (d is Map<String, dynamic>) return d;
    } on FormatException {
      // fall through
    }
    throw const IntelligenceException(
      IntelligenceErrorKind.badResponse,
      'json',
    );
  }

  /// Unauthenticated liveness probe.
  Future<ServiceHealth> health() async =>
      ServiceHealth.fromJson(await _json('/v1/health', const {}));

  /// Reachability + credential check. Never fabricates success: any failure
  /// other than a credential rejection propagates as [IntelligenceException].
  Future<ConnectionCheck> checkConnection() async {
    final h = await health();
    try {
      final j = await _json('/v1/auth/check', const {});
      final required = j['auth_required'];
      return ConnectionCheck(
        health: h,
        authorized: true,
        authRequired: required is bool ? required : null,
      );
    } on IntelligenceException catch (e) {
      return switch (e.kind) {
        IntelligenceErrorKind.unauthorized => ConnectionCheck(
          health: h,
          authorized: false,
          authRequired: true,
        ),
        IntelligenceErrorKind.invalidRequest => ConnectionCheck(
          health: h,
          authorized: null,
        ),
        _ => throw e,
      };
    }
  }

  Future<MarketAnalysis> analysis(String asset, String vs) async =>
      MarketAnalysis.fromJson(
        await _json('/v1/assets/$asset/analysis', {'vs': vs.toLowerCase()}),
      );

  Future<Forecast> forecast(String asset, String vs, int horizonDays) async =>
      Forecast.fromJson(
        await _json('/v1/assets/$asset/forecast', {
          'vs': vs.toLowerCase(),
          'horizon_days': '$horizonDays',
        }),
      );

  Future<LivePerformance> performance(
    String asset,
    String vs, {
    int? horizonDays,
  }) async => LivePerformance.fromJson(
    await _json('/v1/models/performance', {
      'asset': asset,
      'vs': vs.toLowerCase(),
      if (horizonDays != null) 'horizon_days': '$horizonDays',
    }),
  );
}
