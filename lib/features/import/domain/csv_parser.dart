import 'dart:convert';
import 'dart:typed_data';

/// Hard limits that protect the app from oversized or hostile files.
abstract final class CsvLimits {
  static const maxBytes = 5 * 1024 * 1024; // 5 MiB
  static const maxRows = 20000;
  static const maxColumns = 200;
  static const maxFieldLength = 10000;
}

class CsvFormatException implements Exception {
  const CsvFormatException(this.message, {this.line});
  final String message;
  final int? line;

  String get userMessage => line == null ? message : '$message (línea $line)';

  @override
  String toString() => 'CsvFormatException($userMessage)';
}

/// Parsed table. [rows] exclude the header. Each row is padded / truncated
/// to the header width; [lineOf] maps a row index to its 1-based source
/// line (for error messages and traceability).
class CsvTable {
  const CsvTable({
    required this.headers,
    required this.rows,
    required this.lineOf,
    required this.delimiter,
    this.preamble = const [],
    this.raggedRows = 0,
  });

  final List<String> headers;
  final List<List<String>> rows;
  final List<int> lineOf;
  final String delimiter;

  /// Lines before the detected header (statement titles, summaries).
  final List<List<String>> preamble;

  /// Rows whose field count differed from the header (padded/truncated).
  final int raggedRows;

  int indexOf(String header) => headers.indexOf(header);

  Map<String, String> rowAsMap(int i) => {
    for (var c = 0; c < headers.length; c++) headers[c]: rows[i][c],
  };
}

/// Decodes file bytes: UTF-8 (BOM stripped) or, if not valid UTF-8,
/// Windows-1252/Latin-1 — Excel in Mexico often exports CSV that way.
String decodeCsvBytes(Uint8List bytes) {
  if (bytes.length > CsvLimits.maxBytes) {
    throw const CsvFormatException(
      'El archivo supera 5 MB. Exporta un periodo más corto.',
    );
  }
  var start = 0;
  if (bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF) {
    start = 3;
  }
  final body = Uint8List.sublistView(bytes, start);
  if (body.contains(0)) {
    throw const CsvFormatException(
      'El archivo parece binario (¿Excel .xlsx o PDF?). Exporta como CSV.',
    );
  }
  try {
    return utf8.decode(body);
  } on FormatException {
    return latin1.decode(body);
  }
}

/// Picks the delimiter that yields the most consistent column count over the
/// first lines (quotes respected).
String detectDelimiter(String text) {
  const candidates = [',', ';', '\t', '|'];
  final sample = text.length > 20000 ? text.substring(0, 20000) : text;
  String best = ',';
  var bestScore = -1.0;
  for (final d in candidates) {
    List<List<String>> rows;
    try {
      rows = _parse(sample, d, maxRows: 30, lenientTail: true);
    } on CsvFormatException {
      continue;
    }
    final counts = rows
        .where((r) => r.length > 1)
        .map((r) => r.length)
        .toList();
    if (counts.isEmpty) continue;
    final freq = <int, int>{};
    for (final c in counts) {
      freq[c] = (freq[c] ?? 0) + 1;
    }
    final mode = freq.entries.reduce((a, b) => a.value >= b.value ? a : b);
    // Consistency first, then width.
    final score = mode.value * 100.0 + mode.key;
    if (score > bestScore) {
      bestScore = score;
      best = d;
    }
  }
  return best;
}

/// RFC 4180 parser: quoted fields, escaped quotes (""), delimiters and line
/// breaks inside quotes, CRLF / LF / CR line endings.
///
/// The header is the first row with ≥2 non-empty cells whose width matches
/// the dominant row width; anything above it is kept as [CsvTable.preamble].
CsvTable parseCsv(String text, {String? delimiter}) {
  final d = delimiter ?? detectDelimiter(text);
  final all = _parse(text, d);
  final lines = _lastLines;
  // Drop fully empty rows but remember their source lines.
  final kept = <List<String>>[];
  final keptLines = <int>[];
  for (var i = 0; i < all.length; i++) {
    if (all[i].every((c) => c.trim().isEmpty)) continue;
    kept.add(all[i]);
    keptLines.add(lines[i]);
  }
  if (kept.isEmpty) throw const CsvFormatException('El archivo está vacío');

  final freq = <int, int>{};
  for (final r in kept) {
    freq[r.length] = (freq[r.length] ?? 0) + 1;
  }
  final width = freq.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  if (width < 2) {
    throw const CsvFormatException(
      'No se encontraron columnas. ¿Es realmente un CSV?',
    );
  }
  if (width > CsvLimits.maxColumns) {
    throw const CsvFormatException('Demasiadas columnas');
  }
  var headerAt = kept.indexWhere(
    (r) => r.length == width && r.where((c) => c.trim().isNotEmpty).length >= 2,
  );
  if (headerAt < 0) headerAt = 0;

  final headers = <String>[];
  final seen = <String, int>{};
  for (var c = 0; c < width; c++) {
    var h = c < kept[headerAt].length ? kept[headerAt][c].trim() : '';
    if (h.isEmpty) h = 'Columna ${c + 1}';
    final n = seen[h] = (seen[h] ?? 0) + 1;
    headers.add(n == 1 ? h : '$h ($n)');
  }

  final rows = <List<String>>[];
  final rowLines = <int>[];
  var ragged = 0;
  for (var i = headerAt + 1; i < kept.length; i++) {
    final r = kept[i];
    if (r.length != width) ragged++;
    rows.add([for (var c = 0; c < width; c++) c < r.length ? r[c] : '']);
    rowLines.add(keptLines[i]);
    if (rows.length > CsvLimits.maxRows) {
      throw const CsvFormatException(
        'El archivo tiene más de 20,000 filas. Exporta un periodo más corto.',
      );
    }
  }
  return CsvTable(
    headers: headers,
    rows: rows,
    lineOf: rowLines,
    delimiter: d,
    preamble: kept.sublist(0, headerAt),
    raggedRows: ragged,
  );
}

// Source line (1-based) where each row returned by the last _parse started.
List<int> _lastLines = const [];

List<List<String>> _parse(
  String text,
  String d, {
  int? maxRows,
  bool lenientTail = false,
}) {
  final rows = <List<String>>[];
  final lines = <int>[];
  var row = <String>[];
  final field = StringBuffer();
  var inQuotes = false;
  var quotedField = false;
  var line = 1;
  var rowStart = 1;
  var i = 0;
  final n = text.length;

  void endField() {
    if (field.length > CsvLimits.maxFieldLength) {
      throw CsvFormatException('Campo demasiado largo', line: line);
    }
    row.add(quotedField ? field.toString() : field.toString().trim());
    field.clear();
    quotedField = false;
  }

  void endRow() {
    endField();
    rows.add(row);
    lines.add(rowStart);
    row = <String>[];
  }

  while (i < n) {
    if (maxRows != null && rows.length >= maxRows) break;
    final ch = text[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < n && text[i + 1] == '"') {
          field.write('"');
          i += 2;
          continue;
        }
        inQuotes = false;
        i++;
        continue;
      }
      if (ch == '\n') line++;
      if (ch == '\r') {
        line++;
        if (i + 1 < n && text[i + 1] == '\n') {
          field.write('\r\n');
          i += 2;
          continue;
        }
      }
      field.write(ch);
      i++;
      continue;
    }
    if (ch == '"' && field.toString().trim().isEmpty) {
      field.clear();
      inQuotes = true;
      quotedField = true;
      i++;
      continue;
    }
    if (ch == d) {
      endField();
      i++;
      continue;
    }
    if (ch == '\r' || ch == '\n') {
      endRow();
      if (ch == '\r' && i + 1 < n && text[i + 1] == '\n') i++;
      i++;
      line++;
      rowStart = line;
      continue;
    }
    field.write(ch);
    i++;
  }
  if (inQuotes && !lenientTail) {
    throw CsvFormatException('Comillas sin cerrar', line: rowStart);
  }
  if (field.isNotEmpty || row.isNotEmpty) endRow();
  _lastLines = lines;
  return rows;
}
