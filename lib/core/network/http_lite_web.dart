import 'dart:async';
import 'dart:js_interop';

import 'http_lite_types.dart';

// Minimal bindings to the browser Fetch API (no package dependency).
@JS('fetch')
external JSPromise<_Response> _fetch(JSString url, _RequestInit init);

extension type _RequestInit._(JSObject _) implements JSObject {
  external factory _RequestInit({
    JSString method,
    JSAny headers,
    JSString mode,
  });
}

extension type _Response._(JSObject _) implements JSObject {
  external int get status;
  external JSPromise<JSString> text();
}

/// Browser implementation. Note: browsers forbid setting `User-Agent`, and
/// the server must allow the page's origin (CORS) — see
/// intelligence_service/README.md. Not reachable from the app today because
/// the app does not build for web (Isar 3 is native-only); kept so the
/// network layer itself is platform-neutral.
Future<HttpLiteResponse> platformHttpGet(
  Uri uri,
  Map<String, String> headers, {
  Duration connectTimeout = const Duration(seconds: 8),
  Duration timeout = const Duration(seconds: 20),
}) async {
  final safeHeaders = Map<String, String>.of(headers)
    ..removeWhere((k, _) => k.toLowerCase() == 'user-agent');
  try {
    final res = await _fetch(
      uri.toString().toJS,
      _RequestInit(
        method: 'GET'.toJS,
        headers: safeHeaders.jsify()!,
        mode: 'cors'.toJS,
      ),
    ).toDart.timeout(timeout);
    final body = (await res.text().toDart.timeout(timeout)).toDart;
    return (status: res.status, body: body);
  } on TimeoutException {
    throw const NetworkException(NetworkFailureKind.timeout);
  } catch (e) {
    // fetch rejects with a TypeError for DNS/CORS/offline failures; the
    // browser does not expose which one.
    throw NetworkException(NetworkFailureKind.unreachable, '$e');
  }
}
