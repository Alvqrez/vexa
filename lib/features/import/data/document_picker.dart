import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A file chosen by the user, held in memory only.
class PickedDocument {
  const PickedDocument({required this.name, required this.bytes});
  final String name;
  final Uint8List bytes;
}

class DocumentPickException implements Exception {
  const DocumentPickException(this.userMessage);
  final String userMessage;
  @override
  String toString() => 'DocumentPickException($userMessage)';
}

/// Picks one text document. Returns null when the user cancels.
typedef DocumentPicker = Future<PickedDocument?> Function();

/// Android: Storage Access Framework through the app's own channel
/// (MainActivity.kt) — no storage permission, no third-party plugin, no
/// upload. Other platforms are not supported for file picking; the import
/// screen offers pasting the CSV text instead.
Future<PickedDocument?> pickTextDocument() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    throw const DocumentPickException(
      'Elegir archivos solo está disponible en Android. Pega el contenido '
      'del CSV en su lugar.',
    );
  }
  const channel = MethodChannel('vexa/document_picker');
  try {
    final res = await channel.invokeMapMethod<String, Object?>('pickText');
    if (res == null) return null;
    final bytes = res['bytes'];
    final name = res['name'];
    if (bytes is! Uint8List || name is! String) {
      throw const DocumentPickException('No se pudo leer el archivo.');
    }
    return PickedDocument(name: name, bytes: bytes);
  } on PlatformException catch (e) {
    throw DocumentPickException(switch (e.code) {
      'too_large' => 'El archivo supera 5 MB. Exporta un periodo más corto.',
      'denied' => 'Android no dio permiso para leer ese archivo.',
      'unavailable' => 'No hay un selector de archivos disponible.',
      _ => 'No se pudo leer el archivo.',
    });
  } on MissingPluginException {
    throw const DocumentPickException(
      'Elegir archivos no está disponible en esta plataforma.',
    );
  }
}
