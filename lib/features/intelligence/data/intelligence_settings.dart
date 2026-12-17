import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/data/local_prefs_service.dart';
import 'intelligence_api.dart';

/// Where the active service configuration came from.
enum IntelligenceConfigSource { none, build, runtime }

/// Minimal secret store so the token never touches the plain JSON prefs file
/// and tests can inject an in-memory implementation.
abstract interface class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SecureSecretStore implements SecretStore {
  const SecureSecretStore();
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  @override
  Future<String?> read(String key) => _storage.read(key: key);
  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class MemorySecretStore implements SecretStore {
  final Map<String, String> values = {};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

const kIntelligenceUrlPrefKey = 'intelligence_service_url';
const kIntelligenceTokenSecretKey = 'intelligence_service_token';

class IntelligenceSettings {
  const IntelligenceSettings({
    required this.config,
    required this.source,
    this.loaded = true,
  });

  final IntelligenceConfig config;
  final IntelligenceConfigSource source;

  /// False until runtime overrides have been read from storage.
  final bool loaded;

  bool get hasToken => (config.token ?? '').isNotEmpty;
}

IntelligenceSettings _buildDefaults({bool loaded = true}) {
  const env = IntelligenceConfig.fromEnvironment;
  return IntelligenceSettings(
    config: env,
    source: env.isConfigured
        ? IntelligenceConfigSource.build
        : IntelligenceConfigSource.none,
    loaded: loaded,
  );
}

/// Runtime configuration of the Intelligence service.
///
/// Precedence: a URL saved by the user overrides the compile-time define.
/// The token is stored only in platform secure storage (Keystore/Keychain);
/// the URL is not secret and lives in local prefs. Clearing the runtime
/// settings falls back to the build configuration (if any).
class IntelligenceSettingsController
    extends StateNotifier<IntelligenceSettings> {
  IntelligenceSettingsController(this._secrets, {bool? allowCleartext})
    : _allowCleartext = allowCleartext ?? !kReleaseMode,
      super(_buildDefaults(loaded: false)) {
    _load();
  }

  final SecretStore _secrets;
  final bool _allowCleartext;

  Future<void> _load() async {
    String? url;
    String? token;
    try {
      url = await LocalPrefsService.getString(kIntelligenceUrlPrefKey);
      token = await _secrets.read(kIntelligenceTokenSecretKey);
    } catch (_) {
      // Storage unavailable: keep build defaults rather than failing.
    }
    if (!mounted) return;
    if (url != null &&
        url.isNotEmpty &&
        validateServiceUrl(url, allowCleartext: _allowCleartext) == null) {
      state = IntelligenceSettings(
        config: IntelligenceConfig(
          baseUrl: url,
          token: (token ?? '').isEmpty ? null : token,
        ),
        source: IntelligenceConfigSource.runtime,
      );
    } else {
      state = _buildDefaults();
    }
  }

  /// Validates and persists. Returns the problem instead of saving when the
  /// URL is invalid. A null [token] keeps the stored token; an empty one
  /// removes it.
  Future<ServiceUrlProblem?> save({required String url, String? token}) async {
    final problem = validateServiceUrl(url, allowCleartext: _allowCleartext);
    if (problem != null) return problem;
    final normalized = normalizeServiceUrl(url);
    await LocalPrefsService.setString(kIntelligenceUrlPrefKey, normalized);
    String? effectiveToken;
    if (token == null) {
      effectiveToken = state.source == IntelligenceConfigSource.runtime
          ? state.config.token
          : await _secrets.read(kIntelligenceTokenSecretKey);
    } else if (token.trim().isEmpty) {
      await _secrets.delete(kIntelligenceTokenSecretKey);
    } else {
      effectiveToken = token.trim();
      await _secrets.write(kIntelligenceTokenSecretKey, effectiveToken);
    }
    state = IntelligenceSettings(
      config: IntelligenceConfig(baseUrl: normalized, token: effectiveToken),
      source: IntelligenceConfigSource.runtime,
    );
    return null;
  }

  /// Removes the runtime URL and token ("Desconectar").
  Future<void> clear() async {
    await LocalPrefsService.remove(kIntelligenceUrlPrefKey);
    await _secrets.delete(kIntelligenceTokenSecretKey);
    state = _buildDefaults();
  }
}

final secretStoreProvider = Provider<SecretStore>(
  (_) => const SecureSecretStore(),
);

final intelligenceSettingsProvider =
    StateNotifierProvider<IntelligenceSettingsController, IntelligenceSettings>(
      (ref) => IntelligenceSettingsController(ref.watch(secretStoreProvider)),
    );

/// Overridable HTTP transport (tests inject fakes).
final intelligenceHttpProvider = Provider<IntelHttpGet?>((_) => null);

final intelligenceApiProvider = Provider<IntelligenceApi>(
  (ref) => IntelligenceApi(
    ref.watch(intelligenceSettingsProvider.select((s) => s.config)),
    httpGet: ref.watch(intelligenceHttpProvider),
  ),
);

/// State of the last explicit connection check.
sealed class ConnectionStatus {
  const ConnectionStatus();
}

class ConnectionUnknown extends ConnectionStatus {
  const ConnectionUnknown();
}

class ConnectionChecking extends ConnectionStatus {
  const ConnectionChecking();
}

class ConnectionOk extends ConnectionStatus {
  const ConnectionOk(this.check, this.at);
  final ConnectionCheck check;
  final DateTime at;
}

class ConnectionFailed extends ConnectionStatus {
  const ConnectionFailed(this.error, this.at);
  final IntelligenceException error;
  final DateTime at;
}

class ConnectionStatusController extends StateNotifier<ConnectionStatus> {
  ConnectionStatusController(this._api) : super(const ConnectionUnknown());
  final IntelligenceApi _api;

  Future<void> check() async {
    if (!_api.config.isConfigured) {
      state = ConnectionFailed(
        const IntelligenceException(IntelligenceErrorKind.notConfigured),
        DateTime.now(),
      );
      return;
    }
    state = const ConnectionChecking();
    try {
      final result = await _api.checkConnection();
      if (mounted) state = ConnectionOk(result, DateTime.now());
    } on IntelligenceException catch (e) {
      if (mounted) state = ConnectionFailed(e, DateTime.now());
    }
  }
}

/// Resets automatically whenever the configuration (and thus the API) changes.
final connectionStatusProvider =
    StateNotifierProvider<ConnectionStatusController, ConnectionStatus>(
      (ref) => ConnectionStatusController(ref.watch(intelligenceApiProvider)),
    );
