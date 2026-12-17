import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'http_lite_types.dart';

/// dart:io implementation (Android, iOS, desktop, tests).
Future<HttpLiteResponse> platformHttpGet(
  Uri uri,
  Map<String, String> headers, {
  Duration connectTimeout = const Duration(seconds: 8),
  Duration timeout = const Duration(seconds: 20),
}) async {
  final client = HttpClient()..connectionTimeout = connectTimeout;
  try {
    final req = await client.getUrl(uri).timeout(timeout);
    headers.forEach(req.headers.set);
    final res = await req.close().timeout(timeout);
    final body = await res.transform(utf8.decoder).join().timeout(timeout);
    return (status: res.statusCode, body: body);
  } on TimeoutException {
    throw const NetworkException(NetworkFailureKind.timeout);
  } on HandshakeException catch (e) {
    throw NetworkException(NetworkFailureKind.secureConnection, e.message);
  } on TlsException catch (e) {
    throw NetworkException(NetworkFailureKind.secureConnection, e.message);
  } on SocketException catch (e) {
    throw NetworkException(
      NetworkFailureKind.unreachable,
      e.osError?.message ?? e.message,
    );
  } on HttpException catch (e) {
    throw NetworkException(NetworkFailureKind.other, e.message);
  } on FormatException catch (e) {
    // Undecodable (non-UTF-8) body.
    throw NetworkException(NetworkFailureKind.other, e.message);
  } finally {
    client.close(force: true);
  }
}
