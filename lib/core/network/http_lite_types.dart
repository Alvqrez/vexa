enum NetworkFailureKind {
  /// No answer within the allowed time.
  timeout,

  /// DNS failure, connection refused, no route, offline.
  unreachable,

  /// TLS / certificate problem.
  secureConnection,

  /// Anything else at transport level.
  other,
}

class NetworkException implements Exception {
  const NetworkException(this.kind, [this.detail]);
  final NetworkFailureKind kind;

  /// Technical detail for debugging. Never contains request bodies or
  /// headers (which may hold tokens).
  final String? detail;

  @override
  String toString() =>
      'NetworkException($kind${detail == null ? '' : ', $detail'})';
}

typedef HttpLiteResponse = ({int status, String body});

/// Signature shared by the clients so tests can inject fakes.
typedef HttpGetFn =
    Future<HttpLiteResponse> Function(Uri uri, Map<String, String> headers);
