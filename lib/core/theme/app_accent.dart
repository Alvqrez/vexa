import 'package:flutter/painting.dart';

/// The colour choices for the app accent and backdrop light (Ajustes ›
/// Apariencia › Color). [photo] takes it from the Inicio cover photo.
enum AccentChoice { blue, teal, green, amber, orange, red, pink, gray, photo }

extension AccentChoiceX on AccentChoice {
  String get label => switch (this) {
    AccentChoice.blue => 'Azul',
    AccentChoice.teal => 'Turquesa',
    AccentChoice.green => 'Verde',
    AccentChoice.amber => 'Ámbar',
    AccentChoice.orange => 'Naranja',
    AccentChoice.red => 'Rojo',
    AccentChoice.pink => 'Rosa',
    AccentChoice.gray => 'Gris',
    AccentChoice.photo => 'De mi foto',
  };

  /// The fixed colour of a preset (null for [AccentChoice.photo]).
  Color? get preset => switch (this) {
    AccentChoice.blue => kDefaultAccent,
    AccentChoice.teal => const Color(0xFF2EC4B6),
    AccentChoice.green => const Color(0xFF34C77B),
    AccentChoice.amber => const Color(0xFFF5B841),
    AccentChoice.orange => const Color(0xFFFF8A3D),
    AccentChoice.red => const Color(0xFFFF5A5F),
    AccentChoice.pink => const Color(0xFFFF6FAE),
    AccentChoice.gray => const Color(0xFF9AA3B2),
    AccentChoice.photo => null,
  };
}

/// Ion blue, the original accent.
const Color kDefaultAccent = Color(0xFF3F8CFF);

/// The live accent. Like `AppMotion.enabled`, it is a static mirror of a
/// provider (`accentProvider`) so deep widgets and `AppColors` can read it
/// without a `BuildContext`. Change it only through the provider, which
/// also rebuilds the widget tree.
abstract final class AppAccent {
  static Color current = kDefaultAccent;
}

/// A darker shade of [c] for pressed states and gradients.
Color darkerShade(Color c) {
  final hsl = HSLColor.fromColor(c);
  return hsl.withLightness((hsl.lightness * 0.82).clamp(0.0, 1.0)).toColor();
}

/// Turns any colour (e.g. the average of a photo) into a usable accent:
/// bright enough to read on the dark glass, and saturated enough to tell
/// apart from grey unless the source really is grey.
Color normalizeAccent(Color c) {
  final hsl = HSLColor.fromColor(c);
  final greyish = hsl.saturation < 0.12;
  return hsl
      .withSaturation(greyish ? 0.10 : hsl.saturation.clamp(0.45, 0.85))
      .withLightness(hsl.lightness.clamp(0.55, 0.66))
      .toColor();
}

/// The representative colour of an image given as RGBA bytes (any size):
/// the mean of its reasonably saturated, mid-bright pixels, falling back to
/// the mean of all pixels for a grey image. Pure and deterministic.
Color accentFromPixels(List<int> rgba) {
  var r = 0, g = 0, b = 0, n = 0;
  var ar = 0, ag = 0, ab = 0, an = 0;
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    if (rgba[i + 3] < 128) continue; // transparent
    final pr = rgba[i], pg = rgba[i + 1], pb = rgba[i + 2];
    ar += pr;
    ag += pg;
    ab += pb;
    an++;
    final mx = [pr, pg, pb].reduce((a, b) => a > b ? a : b);
    final mn = [pr, pg, pb].reduce((a, b) => a < b ? a : b);
    final light = (mx + mn) / 510;
    final sat = mx == 0 ? 0.0 : (mx - mn) / mx;
    if (sat > 0.25 && light > 0.15 && light < 0.9) {
      r += pr;
      g += pg;
      b += pb;
      n++;
    }
  }
  if (an == 0) return kDefaultAccent;
  // Too few colourful pixels: the photo is essentially grey.
  if (n < an * 0.05) {
    return normalizeAccent(Color.fromARGB(255, ar ~/ an, ag ~/ an, ab ~/ an));
  }
  return normalizeAccent(Color.fromARGB(255, r ~/ n, g ~/ n, b ~/ n));
}
