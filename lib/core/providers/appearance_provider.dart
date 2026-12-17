import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../data/local_prefs_service.dart';
import '../theme/app_accent.dart';

// ── Calidad visual ───────────────────────────────────────────────────────────

/// How much real-time glass the UI renders.
///
/// * [high]   — real backdrop blur on every glass surface (default).
/// * [medium] — blur only on chrome (tab bar, sheets, dialogs); cards use a
///   simulated glass fill, which is far cheaper while scrolling.
/// * [low]    — solid surfaces, no blur at all (older / low-power devices).
enum VisualQuality { high, medium, low }

extension VisualQualityLabel on VisualQuality {
  String get label => switch (this) {
    VisualQuality.high => 'Alto',
    VisualQuality.medium => 'Medio',
    VisualQuality.low => 'Bajo',
  };

  String get description => switch (this) {
    VisualQuality.high => 'Vidrio real en toda la app',
    VisualQuality.medium => 'Vidrio real solo en barra, hojas y diálogos',
    VisualQuality.low => 'Superficies sólidas, sin desenfoque',
  };
}

/// Static mirror of [visualQualityProvider] for code that cannot read
/// Riverpod (route builders, sheet helpers). Kept in sync by the notifier.
abstract final class AppVisual {
  static VisualQuality quality = VisualQuality.high;
}

const _kQualityKey = 'settings_visual_quality';

/// Decodes the persisted index; unknown values fall back to [VisualQuality.high].
VisualQuality visualQualityFromIndex(int index) =>
    index >= 0 && index < VisualQuality.values.length
    ? VisualQuality.values[index]
    : VisualQuality.high;

class VisualQualityNotifier extends StateNotifier<VisualQuality> {
  VisualQualityNotifier() : super(AppVisual.quality) {
    _load().catchError((e) => debugPrint('VisualQuality load failed: $e'));
  }

  Future<void> _load() async {
    final i = await LocalPrefsService.getInt(_kQualityKey, defaultValue: 0);
    if (!mounted) return;
    final q = visualQualityFromIndex(i);
    AppVisual.quality = q;
    state = q;
  }

  Future<void> set(VisualQuality q) async {
    AppVisual.quality = q;
    state = q;
    await LocalPrefsService.setInt(_kQualityKey, q.index);
  }
}

final visualQualityProvider =
    StateNotifierProvider<VisualQualityNotifier, VisualQuality>(
      (ref) => VisualQualityNotifier(),
    );

// ── Portada de Inicio ────────────────────────────────────────────────────────

enum HomeCoverMode { art, photo }

@immutable
class HomeCover {
  const HomeCover({this.mode = HomeCoverMode.art, this.photoPath});
  final HomeCoverMode mode;

  /// Local copy inside the app's documents directory (never the original).
  final String? photoPath;

  bool get showsPhoto => mode == HomeCoverMode.photo && photoPath != null;
}

const _kCoverModeKey = 'home_cover_mode';
const _kCoverPathKey = 'home_cover_photo_path';

class HomeCoverNotifier extends StateNotifier<HomeCover> {
  HomeCoverNotifier() : super(const HomeCover()) {
    _load().catchError((e) => debugPrint('HomeCover load failed: $e'));
  }

  Future<void> _load() async {
    final modeIndex = await LocalPrefsService.getInt(
      _kCoverModeKey,
      defaultValue: 0,
    );
    final path = await LocalPrefsService.getString(_kCoverPathKey);
    final exists = path != null && File(path).existsSync();
    if (!mounted) return;
    final mode = modeIndex == HomeCoverMode.photo.index && exists
        ? HomeCoverMode.photo
        : HomeCoverMode.art;
    state = HomeCover(mode: mode, photoPath: exists ? path : null);
  }

  /// Back to the generated art. The stored photo is deleted from disk.
  Future<void> useArt() async {
    final old = state.photoPath;
    state = const HomeCover();
    await LocalPrefsService.setInt(_kCoverModeKey, HomeCoverMode.art.index);
    await LocalPrefsService.remove(_kCoverPathKey);
    _deleteQuietly(old);
  }

  /// Copies [sourcePath] (from the image picker) into the documents directory
  /// and uses it as cover. A fresh file name per pick avoids stale image cache.
  Future<void> usePhoto(String sourcePath) async {
    final dir = await getApplicationDocumentsDirectory();
    final dest =
        '${dir.path}/home_cover_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File(sourcePath).copy(dest);
    final old = state.photoPath;
    state = HomeCover(mode: HomeCoverMode.photo, photoPath: dest);
    await LocalPrefsService.setInt(_kCoverModeKey, HomeCoverMode.photo.index);
    await LocalPrefsService.setString(_kCoverPathKey, dest);
    if (old != dest) _deleteQuietly(old);
  }

  void _deleteQuietly(String? path) {
    if (path == null) return;
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }
}

final homeCoverProvider = StateNotifierProvider<HomeCoverNotifier, HomeCover>(
  (ref) => HomeCoverNotifier(),
);

// ── Color (fondo + acento) ───────────────────────────────────────────────────

/// The chosen accent: a preset, or [AccentChoice.photo] with the colour
/// taken from the Inicio cover photo ([photoColor], null without a photo).
@immutable
class AccentSettings {
  const AccentSettings({this.choice = AccentChoice.blue, this.photoColor});
  final AccentChoice choice;
  final Color? photoColor;

  /// The colour the app paints with.
  Color get color => choice.preset ?? photoColor ?? kDefaultAccent;
}

const _kAccentChoiceKey = 'appearance_accent_choice';
const _kAccentPhotoKey = 'appearance_accent_photo_argb';

AccentChoice accentChoiceFromIndex(int index) =>
    index >= 0 && index < AccentChoice.values.length
    ? AccentChoice.values[index]
    : AccentChoice.blue;

/// Reads the saved accent into [AppAccent.current]. Called once in `main`
/// before the first frame so the app never flashes the default blue.
Future<void> preloadAccent() async {
  try {
    final settings = await _readAccent();
    AppAccent.current = settings.color;
  } catch (e) {
    debugPrint('preloadAccent failed: $e');
  }
}

Future<AccentSettings> _readAccent() async {
  final choice = accentChoiceFromIndex(
    await LocalPrefsService.getInt(_kAccentChoiceKey, defaultValue: 0),
  );
  final argb = await LocalPrefsService.getInt(
    _kAccentPhotoKey,
    defaultValue: 0,
  );
  return AccentSettings(
    choice: choice,
    photoColor: argb == 0 ? null : Color(argb),
  );
}

/// The representative colour of the photo at [path], or null when it cannot
/// be read. Decodes a small thumbnail only; the file never leaves the device.
Future<Color?> accentFromPhotoFile(String path) async {
  try {
    final bytes = await File(path).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 48);
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    frame.image.dispose();
    codec.dispose();
    if (data == null) return null;
    return accentFromPixels(data.buffer.asUint8List());
  } catch (e) {
    debugPrint('accentFromPhotoFile failed: $e');
    return null;
  }
}

class AccentNotifier extends StateNotifier<AccentSettings> {
  AccentNotifier(this._ref) : super(AccentSettings(choice: AccentChoice.blue)) {
    _load().catchError((e) => debugPrint('Accent load failed: $e'));
    // A new cover photo re-derives the colour while "De mi foto" is chosen.
    _ref.listen<HomeCover>(homeCoverProvider, (prev, next) {
      if (prev?.photoPath == next.photoPath) return;
      if (state.choice == AccentChoice.photo) _derivePhoto(next);
    });
  }

  final Ref _ref;

  Future<void> _load() async {
    final s = await _readAccent();
    if (!mounted) return;
    _apply(s);
  }

  void _apply(AccentSettings s) {
    AppAccent.current = s.color;
    state = s;
  }

  Future<void> choose(AccentChoice choice) async {
    if (choice == AccentChoice.photo) {
      await _derivePhoto(_ref.read(homeCoverProvider));
      if (!mounted) return;
      _apply(AccentSettings(choice: choice, photoColor: state.photoColor));
    } else {
      _apply(AccentSettings(choice: choice, photoColor: state.photoColor));
    }
    await LocalPrefsService.setInt(_kAccentChoiceKey, choice.index);
  }

  Future<void> _derivePhoto(HomeCover cover) async {
    final path = cover.showsPhoto ? cover.photoPath : null;
    final color = path == null ? null : await accentFromPhotoFile(path);
    if (!mounted) return;
    _apply(AccentSettings(choice: state.choice, photoColor: color));
    await LocalPrefsService.setInt(_kAccentPhotoKey, color?.toARGB32() ?? 0);
  }
}

final accentProvider = StateNotifierProvider<AccentNotifier, AccentSettings>(
  (ref) => AccentNotifier(ref),
);
