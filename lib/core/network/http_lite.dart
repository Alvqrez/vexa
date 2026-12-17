/// Minimal, dependency-free HTTP GET used by the market-data and
/// intelligence clients. No `dart:io` in callers: the implementation is
/// chosen at compile time (dart:io on Android/iOS/desktop, `fetch` on web).
///
/// Failures surface as [NetworkException] with a [NetworkFailureKind], so
/// clients can show precise messages without platform-specific types.
library;

export 'http_lite_types.dart';
export 'http_lite_io.dart'
    if (dart.library.js_interop) 'http_lite_web.dart'
    show platformHttpGet;
