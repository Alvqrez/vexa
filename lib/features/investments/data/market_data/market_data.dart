import 'dart:async';
import 'dart:convert';

import '../../../../core/network/http_lite.dart';
import 'package:flutter/foundation.dart';
import '../../domain/money.dart';
import '../../domain/models/investment_models.dart';
import '../investment_repository.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Market data — isolated integration layer.
//
// The app depends only on [MarketDataSource]. Swapping CoinGecko for another
// provider (or for the Vexa Intelligence service acting as a gateway) is a
// one-class change. No API key is used or stored in the client: CoinGecko's
// keyless public endpoints are rate-limited (~5 calls/min per IP, see
// docs/integrations/README.md), so [MarketDataService] caches aggressively
// and falls back to the last persisted price, clearly marked stale.
// ─────────────────────────────────────────────────────────────────────────────

enum MarketDataErrorKind { network, rateLimited, badResponse, unsupported }

class MarketDataException implements Exception {
  const MarketDataException(this.kind, this.message);
  final MarketDataErrorKind kind;
  final String message;

  String get userMessage => switch (kind) {
    MarketDataErrorKind.network => 'Sin conexión con el proveedor de precios',
    MarketDataErrorKind.rateLimited =>
      'El proveedor de precios limitó las consultas. Intenta en un minuto',
    MarketDataErrorKind.badResponse =>
      'Respuesta inválida del proveedor de precios',
    MarketDataErrorKind.unsupported =>
      'Precio no disponible para este activo/moneda',
  };

  @override
  String toString() => 'MarketDataException($kind): $message';
}

abstract interface class MarketDataSource {
  String get id;

  Future<PriceQuote> latestPrice(Asset asset, String currency);

  /// Daily closes, oldest first.
  Future<List<PriceQuote>> dailyHistory(
    Asset asset,
    String currency, {
    int days = 365,
  });
}

/// Minimal HTTP abstraction so sources are testable without the network.
typedef HttpGet = Future<({int status, String body})> Function(Uri uri);

Future<({int status, String body})> defaultHttpGet(Uri uri) =>
    platformHttpGet(uri, {
      'Accept': 'application/json',
      // Generic client name — no user or device identifiers are sent.
      'User-Agent': 'VexaFinance/1.0',
    });

class CoinGeckoSource implements MarketDataSource {
  CoinGeckoSource({
    HttpGet? httpGet,
    this.baseUrl = 'https://api.coingecko.com/api/v3',
  }) : _get = httpGet ?? defaultHttpGet;

  final HttpGet _get;
  final String baseUrl;

  @override
  String get id => 'coingecko';

  Future<dynamic> _json(Uri uri) async {
    final ({int status, String body}) res;
    try {
      res = await _get(uri);
    } on NetworkException catch (e) {
      throw MarketDataException(MarketDataErrorKind.network, '$e');
    } on TimeoutException catch (e) {
      throw MarketDataException(MarketDataErrorKind.network, '$e');
    } on Exception catch (e) {
      // Any other transport failure from an injected getter.
      throw MarketDataException(MarketDataErrorKind.network, '$e');
    }
    if (res.status == 429) {
      throw const MarketDataException(
        MarketDataErrorKind.rateLimited,
        'HTTP 429',
      );
    }
    if (res.status < 200 || res.status >= 300) {
      throw MarketDataException(
        MarketDataErrorKind.badResponse,
        'HTTP ${res.status}',
      );
    }
    try {
      return jsonDecode(res.body);
    } on FormatException catch (e) {
      throw MarketDataException(MarketDataErrorKind.badResponse, '$e');
    }
  }

  String _idOf(Asset asset) {
    final id = asset.marketDataId;
    if (id == null) {
      throw MarketDataException(
        MarketDataErrorKind.unsupported,
        '${asset.symbol} has no market id',
      );
    }
    return id;
  }

  @override
  Future<PriceQuote> latestPrice(Asset asset, String currency) async {
    final id = _idOf(asset);
    final vs = currency.toLowerCase();
    final uri = Uri.parse('$baseUrl/simple/price').replace(
      queryParameters: {
        'ids': id,
        'vs_currencies': vs,
        'include_last_updated_at': 'true',
      },
    );
    final data = await _json(uri);
    final entry = data is Map ? data[id] : null;
    final price = entry is Map ? entry[vs] : null;
    if (price is! num || price <= 0) {
      throw MarketDataException(
        MarketDataErrorKind.unsupported,
        'No $vs price for $id in response',
      );
    }
    final updated = entry['last_updated_at'];
    final asOf = updated is int
        ? DateTime.fromMillisecondsSinceEpoch(updated * 1000, isUtc: true)
        : DateTime.now().toUtc();
    return PriceQuote(
      assetId: asset.id,
      // Float payload → exact minor units at the boundary (half-even).
      price: Money.fromDouble(price.toDouble(), currency),
      asOf: asOf,
      source: 'coingecko',
    );
  }

  @override
  Future<List<PriceQuote>> dailyHistory(
    Asset asset,
    String currency, {
    int days = 365,
  }) async {
    final id = _idOf(asset);
    final uri = Uri.parse('$baseUrl/coins/$id/market_chart').replace(
      queryParameters: {
        'vs_currency': currency.toLowerCase(),
        // Keyless access serves at most the last 365 days.
        'days': days.clamp(1, 365).toString(),
        'interval': 'daily',
      },
    );
    final data = await _json(uri);
    final prices = data is Map ? data['prices'] : null;
    if (prices is! List) {
      throw const MarketDataException(
        MarketDataErrorKind.badResponse,
        'missing prices[]',
      );
    }
    final out = <PriceQuote>[];
    for (final p in prices) {
      if (p is List &&
          p.length >= 2 &&
          p[0] is num &&
          p[1] is num &&
          p[1] > 0) {
        out.add(
          PriceQuote(
            assetId: asset.id,
            price: Money.fromDouble((p[1] as num).toDouble(), currency),
            asOf: DateTime.fromMillisecondsSinceEpoch(
              (p[0] as num).toInt(),
              isUtc: true,
            ),
            source: 'coingecko',
          ),
        );
      }
    }
    out.sort((a, b) => a.asOf.compareTo(b.asOf));
    return out;
  }
}

enum QuoteFreshness {
  /// Fetched from the provider within the cache window.
  live,

  /// Entered by the user (custom assets). Never market data.
  manual,

  /// Provider unreachable; showing the last persisted price.
  stale,

  /// No price at all.
  unavailable,
}

class QuoteResult {
  const QuoteResult({this.quote, required this.freshness, this.error});
  final PriceQuote? quote;
  final QuoteFreshness freshness;
  final MarketDataException? error;
}

/// Orchestrates source → cache → persistence → fallback.
class MarketDataService {
  MarketDataService({
    required this.source,
    required this.store,
    this.ttl = const Duration(minutes: 3),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final MarketDataSource source;
  final PriceStore store;
  final Duration ttl;
  final DateTime Function() _clock;
  final _cache = <String, (DateTime fetchedAt, PriceQuote quote)>{};
  final _inFlight = <String, Future<QuoteResult>>{};

  Future<QuoteResult> quote(
    Asset asset,
    String currency, {
    bool force = false,
  }) {
    final key = '${asset.id}|$currency';
    final cached = _cache[key];
    if (!force && cached != null && _clock().difference(cached.$1) < ttl) {
      return Future.value(
        QuoteResult(quote: cached.$2, freshness: QuoteFreshness.live),
      );
    }
    // Coalesce concurrent requests for the same key (rate-limit friendly).
    // Block body on purpose: `=> _inFlight.remove(key)` would return the
    // in-flight future itself, and whenComplete would await it → deadlock.
    return _inFlight[key] ??= _fetch(asset, currency, key).whenComplete(() {
      _inFlight.remove(key);
    });
  }

  Future<QuoteResult> _fetch(Asset asset, String currency, String key) async {
    try {
      final q = await source.latestPrice(asset, currency);
      _cache[key] = (_clock(), q);
      try {
        await store.saveAll([q]);
      } catch (e) {
        debugPrint('MarketDataService: persist failed: $e');
      }
      return QuoteResult(quote: q, freshness: QuoteFreshness.live);
    } on MarketDataException catch (e) {
      final last = await store.latest(asset.id, currency);
      return QuoteResult(
        quote: last,
        freshness: last == null
            ? QuoteFreshness.unavailable
            : QuoteFreshness.stale,
        error: e,
      );
    }
  }

  /// Fetches daily history, persists it, and returns what is stored.
  /// On failure returns the stored series (possibly empty) — never throws.
  Future<({List<PriceQuote> points, MarketDataException? error})> history(
    Asset asset,
    String currency, {
    int days = 365,
  }) async {
    MarketDataException? error;
    try {
      final pts = await source.dailyHistory(asset, currency, days: days);
      await store.saveAll(pts);
    } on MarketDataException catch (e) {
      error = e;
    }
    final since = _clock().toUtc().subtract(Duration(days: days + 1));
    final stored = await store.history(asset.id, currency, since: since);
    return (points: stored, error: error);
  }
}
