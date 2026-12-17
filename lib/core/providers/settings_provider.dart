import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import '../data/local_prefs_service.dart';

/// Global toggle: when false, all UI animations are disabled (reduced motion).
final animationsEnabledProvider = StateProvider<bool>((ref) => true);

/// Static mirror of [animationsEnabledProvider] for contexts that can't read
/// Riverpod (route transition builders, plain widgets). Kept in sync at splash
/// startup and from the Ajustes toggle.
abstract final class AppMotion {
  static bool enabled = true;
}

/// Plays an entry/reveal animation, or jumps straight to the end when the user
/// has turned animations off (reduced motion). Use for screen stagger reveals.
extension ReducedMotionController on AnimationController {
  void revealForward() {
    if (AppMotion.enabled) {
      forward();
    } else {
      value = 1.0;
    }
  }
}

/// When true, sensitive monetary values are hidden behind asterisks.
final hideAmountsProvider = StateProvider<bool>((ref) => false);

/// Replaces a formatted money string with a masked placeholder when the privacy
/// setting "Ocultar montos" is on. Keeps a leading sign if present so layout and
/// color cues stay intact (e.g. "+••••" / "-••••").
String maskMoney(bool hide, String formatted) {
  if (!hide) return formatted;
  if (formatted.startsWith('+')) return '+••••';
  if (formatted.startsWith('-')) return '-••••';
  return '••••';
}

/// Static mirror of [hideAmountsProvider] for deep widgets that receive their
/// data via constructor (and can't easily watch Riverpod). Kept in sync at
/// splash startup and from the Ajustes toggle. These screens rebuild on
/// navigation, so reading the static at build time stays correct.
abstract final class AppPrivacy {
  static bool hideAmounts = false;
}

/// [maskMoney] using the global [AppPrivacy.hideAmounts] flag.
String pmask(String formatted) => maskMoney(AppPrivacy.hideAmounts, formatted);

/// Currently selected currency symbol.
final currencySymbolProvider = StateProvider<String>((ref) => '\$');

/// Currently selected currency code (e.g. 'USD', 'EUR').
final currencyCodeProvider = StateProvider<String>((ref) => 'USD');

/// App theme mode: dark, light, or follow system.
/// Persisted to LocalPrefsService under key 'theme_mode'.
/// 0 = system, 1 = light, 2 = dark (default).
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.dark);

/// Persist the theme choice.
Future<void> saveThemeMode(ThemeMode mode) async {
  final index = ThemeMode.values.indexOf(mode);
  await LocalPrefsService.setInt('theme_mode', index);
}

/// Load the persisted theme choice (returns dark if unset).
Future<ThemeMode> loadThemeMode() async {
  final index = await LocalPrefsService.getInt('theme_mode', defaultValue: 2);
  if (index < 0 || index >= ThemeMode.values.length) return ThemeMode.dark;
  return ThemeMode.values[index];
}

// ── User profile ──────────────────────────────────────────────────────────────

class UserProfile {
  const UserProfile({
    this.name = '',
    this.email = '',
    this.phone = '',
    this.birthdate = '',
    this.photoPath,
  });
  final String name;
  final String email;
  final String phone;
  final String birthdate;
  final String? photoPath;

  String get firstName {
    final n = name.trim();
    return n.isEmpty ? '' : n.split(' ').first;
  }

  String get initial {
    final n = name.trim();
    return n.isEmpty ? '?' : n[0].toUpperCase();
  }

  UserProfile copyWith({
    String? name,
    String? email,
    String? phone,
    String? birthdate,
    String? photoPath,
    bool clearPhoto = false,
  }) => UserProfile(
    name: name ?? this.name,
    email: email ?? this.email,
    phone: phone ?? this.phone,
    birthdate: birthdate ?? this.birthdate,
    photoPath: clearPhoto ? null : (photoPath ?? this.photoPath),
  );
}

class UserProfileNotifier extends StateNotifier<UserProfile> {
  UserProfileNotifier() : super(const UserProfile()) {
    _load().catchError(
      (e) => debugPrint('UserProfileNotifier._load failed: $e'),
    );
  }

  Future<void> _load() async {
    final name = await LocalPrefsService.getString('profile_name') ?? '';
    final email = await LocalPrefsService.getString('profile_email') ?? '';
    final phone = await LocalPrefsService.getString('profile_phone') ?? '';
    final birthdate =
        await LocalPrefsService.getString('profile_birthdate') ?? '';
    String? photoPath = await LocalPrefsService.getString('profile_photo_path');

    // Validate stored path; fall back to the standard filename if the path is
    // stale (e.g. after a reinstall or documents-dir change).
    if (photoPath == null || !File(photoPath).existsSync()) {
      try {
        final dir = await getApplicationDocumentsDirectory();
        final standard = File('${dir.path}/profile_photo.jpg');
        if (standard.existsSync()) {
          photoPath = standard.path;
          await LocalPrefsService.setString('profile_photo_path', photoPath);
        } else {
          photoPath = null;
        }
      } catch (_) {
        photoPath = null;
      }
    }

    state = UserProfile(
      name: name,
      email: email,
      phone: phone,
      birthdate: birthdate,
      photoPath: photoPath,
    );
  }

  Future<void> clearProfile() async {
    final photoPath = state.photoPath;
    state = const UserProfile();
    // Remove LocalPrefs entries.
    for (final key in const [
      'profile_name',
      'profile_email',
      'profile_phone',
      'profile_birthdate',
      'profile_photo_path',
    ]) {
      await LocalPrefsService.remove(key);
    }
    // Delete photo file from disk.
    if (photoPath != null) {
      try {
        final f = File(photoPath);
        if (f.existsSync()) f.deleteSync();
      } catch (_) {}
    }
    // Also try the standard filename as a fallback.
    try {
      final dir = await getApplicationDocumentsDirectory();
      final standard = File('${dir.path}/profile_photo.jpg');
      if (standard.existsSync()) standard.deleteSync();
    } catch (_) {}
  }

  Future<void> update({
    String? name,
    String? email,
    String? phone,
    String? birthdate,
    String? photoPath,
  }) async {
    state = state.copyWith(
      name: name,
      email: email,
      phone: phone,
      birthdate: birthdate,
      photoPath: photoPath,
    );
    if (name != null) await LocalPrefsService.setString('profile_name', name);
    if (email != null) {
      await LocalPrefsService.setString('profile_email', email);
    }
    if (phone != null) {
      await LocalPrefsService.setString('profile_phone', phone);
    }
    if (birthdate != null) {
      await LocalPrefsService.setString('profile_birthdate', birthdate);
    }
    if (photoPath != null) {
      await LocalPrefsService.setString('profile_photo_path', photoPath);
    }
  }
}

final userProfileProvider =
    StateNotifierProvider<UserProfileNotifier, UserProfile>(
      (ref) => UserProfileNotifier(),
    );

// ── Notification preferences ──────────────────────────────────────────────────

class NotifPrefs {
  const NotifPrefs({
    this.dailyTip = true,
    this.logReminder = true,
    this.budgetAlerts = true,
    this.subscriptionAlerts = true,
  });
  final bool dailyTip;
  final bool logReminder;
  final bool budgetAlerts;
  final bool subscriptionAlerts;
}

class NotifPrefsNotifier extends StateNotifier<NotifPrefs> {
  NotifPrefsNotifier() : super(const NotifPrefs()) {
    _load().catchError(
      (e) => debugPrint('NotifPrefsNotifier._load failed: $e'),
    );
  }

  Future<void> _load() async {
    try {
      final dailyTip = await LocalPrefsService.getBool(
        'notif_daily_tip',
        defaultValue: true,
      );
      final logReminder = await LocalPrefsService.getBool(
        'notif_log_reminder',
        defaultValue: true,
      );
      final budgetAlerts = await LocalPrefsService.getBool(
        'notif_budget_alerts',
        defaultValue: true,
      );
      final subscriptionAlerts = await LocalPrefsService.getBool(
        'notif_subscription_alerts',
        defaultValue: true,
      );
      state = NotifPrefs(
        dailyTip: dailyTip,
        logReminder: logReminder,
        budgetAlerts: budgetAlerts,
        subscriptionAlerts: subscriptionAlerts,
      );
    } catch (e) {
      debugPrint('NotifPrefsNotifier._load: error loading preferences: $e');
    }
  }

  Future<void> reload() => _load();
}

final notifPrefsProvider =
    StateNotifierProvider<NotifPrefsNotifier, NotifPrefs>(
      (ref) => NotifPrefsNotifier(),
    );
