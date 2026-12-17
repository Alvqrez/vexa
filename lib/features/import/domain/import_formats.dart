import 'csv_parser.dart';
import 'import_models.dart';
import 'value_parsers.dart';

/// Result of interpreting one row with a format's rules (before duplicate
/// detection and target validation).
class RowInterpretation {
  const RowInterpretation({
    required this.kind,
    required this.description,
    this.date,
    this.amountMinor,
    this.kindGuessed = false,
    this.reference,
    this.symbol,
    this.quantityText,
    this.feeMinor,
    this.issues = const [],
  });

  final ImportKind kind;
  final String description;
  final DateTime? date;
  final int? amountMinor;
  final bool kindGuessed;
  final String? reference;
  final String? symbol;
  final String? quantityText;
  final int? feeMinor;
  final List<ImportIssue> issues;
}

/// A supported (or generic) CSV layout.
abstract class ImportFormat {
  const ImportFormat();

  String get id;
  String get name;
  String get summary;

  /// True only when the column layout is backed by provider documentation
  /// (see [sourceUrl]); generic layouts are false.
  bool get documented;
  String? get sourceUrl => null;
  ImportTargetKind get preferredTarget;

  /// 0 = not this format, 1 = certain.
  double score(List<String> headers);

  /// Initial column mapping proposed for [table].
  ColumnMapping proposeMapping(CsvTable table);

  /// Whether the user may edit the mapping (documented formats are fixed).
  bool get mappingEditable => !documented;

  RowInterpretation interpret(
    Map<String, String> row,
    ColumnMapping m,
    int scale,
  );
}

const kImportFormats = <ImportFormat>[
  MercadoPagoReleaseFormat(),
  GenericBrokerageFormat(),
  GenericCashFormat(),
];

ImportFormat formatById(String id) => kImportFormats.firstWhere(
  (f) => f.id == id,
  orElse: () => kImportFormats.last,
);

/// Formats ordered by how well they match [headers] (best first, > 0 only;
/// the generic cash format is always offered last).
List<(ImportFormat, double)> rankFormats(List<String> headers) {
  final ranked = [for (final f in kImportFormats) (f, f.score(headers))]
    ..sort((a, b) => b.$2.compareTo(a.$2));
  return ranked.where((r) => r.$2 > 0 || r.$1 is GenericCashFormat).toList();
}

// ── Keyword classification (es / en) ─────────────────────────────────────────

const _rules = <(ImportKind, List<String>)>[
  (
    ImportKind.summary,
    [
      'saldo inicial',
      'saldo final',
      'saldo anterior',
      'saldo al corte',
      'initial balance',
      'closing balance',
      'opening balance',
      'subtotal',
    ],
  ),
  (
    ImportKind.refund,
    [
      'reembolso',
      'devolucion',
      'refund',
      'chargeback',
      'contracargo',
      'cancelacion de compra',
    ],
  ),
  (ImportKind.dividend, ['dividendo', 'dividend']),
  (ImportKind.interest, ['interes', 'interest']),
  (ImportKind.yieldReturn, ['rendimiento', 'yield', 'ganancia diaria']),
  (
    ImportKind.fee,
    [
      'comision',
      'fee',
      'iva',
      'isr',
      'impuesto',
      'tax',
      'retencion',
      'cuota',
      'anualidad',
    ],
  ),
  (
    ImportKind.transferIn,
    ['transferencia recibida', 'spei recibido', 'deposito spei'],
  ),
  (ImportKind.transferOut, ['transferencia enviada', 'spei enviado']),
  (ImportKind.purchase, ['compra', 'buy', 'purchase']),
  (ImportKind.sale, ['venta', 'sell', 'sale']),
  (ImportKind.withdrawal, ['retiro', 'withdraw', 'payout', 'disposicion']),
  (ImportKind.deposit, ['deposito', 'deposit', 'fondeo']),
  (ImportKind.adjustment, ['ajuste', 'adjustment', 'reserva', 'retenido']),
];

/// Classifies from an explicit type value first, then the description;
/// falls back to the sign. [guessed] is true unless a keyword matched the
/// explicit type value.
({ImportKind kind, bool guessed}) classifyKind(
  String? typeText,
  String description,
  int? signedMinor,
) {
  ImportKind? match(String text) {
    final t = normalizeForMatch(text);
    if (t.isEmpty) return null;
    for (final (kind, words) in _rules) {
      for (final w in words) {
        if (RegExp('(^| )${RegExp.escape(w)}( |\$)').hasMatch(t)) return kind;
      }
    }
    if (RegExp(
      r'(^| )(transferencia|transfer|spei|traspaso)( |$)',
    ).hasMatch(t)) {
      return (signedMinor ?? 0) >= 0
          ? ImportKind.transferIn
          : ImportKind.transferOut;
    }
    return null;
  }

  if (typeText != null && typeText.trim().isNotEmpty) {
    final k = match(typeText);
    if (k != null) return (kind: k, guessed: false);
  }
  final k = match(description);
  if (k != null) return (kind: k, guessed: true);
  return (
    kind: (signedMinor ?? 0) >= 0 ? ImportKind.income : ImportKind.expense,
    guessed: true,
  );
}

/// Applies a kind's intrinsic direction to an amount (brokerage exports
/// often list every amount as positive and carry the meaning in "type").
int? applyDirection(ImportKind kind, int? minor) {
  if (minor == null) return null;
  final d = kind.direction;
  if (d == null) return minor;
  return d * minor.abs();
}

Set<String> _set(List<String?> xs) => xs.whereType<String>().toSet();

// ── Header matching ──────────────────────────────────────────────────────────

String? _find(
  List<String> headers,
  List<String> synonyms, {
  Set<String> exclude = const {},
}) {
  final norm = {for (final h in headers) h: normalizeForMatch(h)};
  for (final s in synonyms) {
    for (final h in headers) {
      if (!exclude.contains(h) && norm[h] == s) return h;
    }
  }
  for (final s in synonyms) {
    for (final h in headers) {
      if (!exclude.contains(h) &&
          RegExp('(^| )${RegExp.escape(s)}( |\$)').hasMatch(norm[h]!)) {
        return h;
      }
    }
  }
  return null;
}

const _dateSyn = [
  'fecha',
  'date',
  'fecha de operacion',
  'fecha operacion',
  'fecha valor',
  'fecha de liquidacion',
  'release date',
  'fecha de movimiento',
];
const _descSyn = [
  'descripcion',
  'concepto',
  'description',
  'detalle',
  'movimiento',
  'referencia comercio',
  'establecimiento',
  'nombre',
];
const _amountSyn = [
  'monto',
  'importe',
  'amount',
  'total',
  'valor',
  'neto',
  'net amount',
];
const _creditSyn = [
  'abono',
  'abonos',
  'deposito',
  'depositos',
  'credito',
  'credit',
  'ingreso',
  'ingresos',
  'entrada',
  'entradas',
];
const _debitSyn = [
  'cargo',
  'cargos',
  'retiro',
  'retiros',
  'debito',
  'debit',
  'egreso',
  'egresos',
  'salida',
  'salidas',
];
const _typeSyn = [
  'tipo',
  'type',
  'tipo de movimiento',
  'operacion',
  'tipo de operacion',
  'transaction type',
  'clase',
];
const _refSyn = [
  'referencia',
  'folio',
  'reference',
  'id',
  'id de operacion',
  'numero de operacion',
  'clave de rastreo',
  'transaction id',
];
const _symbolSyn = [
  'emisora',
  'simbolo',
  'symbol',
  'ticker',
  'instrumento',
  'clave de pizarra',
  'activo',
  'serie',
];
const _qtySyn = [
  'titulos',
  'cantidad',
  'quantity',
  'acciones',
  'shares',
  'unidades',
  'units',
];
const _priceSyn = ['precio', 'price', 'precio unitario', 'unit price'];
const _feeSyn = ['comision', 'fee', 'commission', 'comisiones'];

ColumnMapping _detectNumbers(CsvTable t, ColumnMapping m) {
  Iterable<String> col(String? h) {
    if (h == null) return const [];
    final i = t.indexOf(h);
    return t.rows.take(500).map((r) => r[i]);
  }

  final amountCols = [m.amount, m.credit, m.debit, m.price, m.fee];
  return m.copyWith(
    dateOrder: detectDateOrder(col(m.date)),
    decimalStyle: detectDecimalStyle(amountCols.expand(col)),
  );
}

// ── Mercado Pago: "Reporte de dinero liberado" (released money) ──────────────

/// Columns documented by Mercado Pago for the released-money report
/// (https://www.mercadopago.com.mx/developers/en/docs/reports/released-money/report-fields).
/// Semantics follow the MX documentation: NET_CREDIT_AMOUNT increases the
/// available balance, NET_DEBIT_AMOUNT decreases it. Summary record types
/// (initial_available_balance, subtotal, total, available_balance) are not
/// movements. The personal-account activity export is NOT documented
/// publicly: use the generic format for it.
class MercadoPagoReleaseFormat extends ImportFormat {
  const MercadoPagoReleaseFormat();

  @override
  String get id => 'mercadopago_release';
  @override
  String get name => 'Mercado Pago · Dinero liberado';
  @override
  String get summary =>
      'Reporte de dinero liberado (cobros, reembolsos, retiros) descargado '
      'desde tu cuenta de Mercado Pago.';
  @override
  bool get documented => true;
  @override
  String get sourceUrl =>
      'https://www.mercadopago.com.mx/developers/en/docs/reports/released-money/report-fields';
  @override
  ImportTargetKind get preferredTarget => ImportTargetKind.cash;

  static const _required = [
    'RECORD_TYPE',
    'NET_CREDIT_AMOUNT',
    'NET_DEBIT_AMOUNT',
  ];
  static const summaryRecordTypes = {
    'initial_available_balance',
    'subtotal',
    'total',
    'available_balance',
  };

  String? _h(List<String> headers, String name) {
    for (final h in headers) {
      if (h.trim().toUpperCase() == name) return h;
    }
    return null;
  }

  @override
  double score(List<String> headers) {
    final hits = _required.where((r) => _h(headers, r) != null).length;
    if (hits < _required.length) return 0;
    return _h(headers, 'DATE') != null ? 1 : 0.9;
  }

  @override
  ColumnMapping proposeMapping(CsvTable table) {
    final h = table.headers;
    final m = ColumnMapping(
      date: _h(h, 'DATE') ?? _h(h, 'RELEASE_DATE'),
      description: _h(h, 'DESCRIPTION'),
      credit: _h(h, 'NET_CREDIT_AMOUNT'),
      debit: _h(h, 'NET_DEBIT_AMOUNT'),
      type: _h(h, 'RECORD_TYPE'),
      reference: _h(h, 'SOURCE_ID'),
    );
    return _detectNumbers(table, m).copyWith(dateOrder: DateOrder.ymd);
  }

  static const _descriptionKinds = <String, (ImportKind, String)>{
    'payment': (ImportKind.income, 'Cobro'),
    'refund': (ImportKind.refund, 'Reembolso'),
    'chargeback': (ImportKind.refund, 'Contracargo'),
    'cancellation': (ImportKind.refund, 'Cancelación'),
    'payout': (ImportKind.transferOut, 'Retiro a cuenta bancaria'),
    'withdrawal': (ImportKind.transferOut, 'Retiro'),
    'shipping': (ImportKind.fee, 'Envío'),
    'fee': (ImportKind.fee, 'Comisión'),
    'mediation': (ImportKind.adjustment, 'Mediación'),
    'dispute': (ImportKind.adjustment, 'Disputa'),
  };

  @override
  RowInterpretation interpret(
    Map<String, String> row,
    ColumnMapping m,
    int scale,
  ) {
    final issues = <ImportIssue>[];
    final recordType = (row[m.type] ?? '').trim().toLowerCase();
    final desc = (row[m.description] ?? '').trim();
    final descKey = desc.toLowerCase();
    final date = parseDateCell(row[m.date] ?? '', order: DateOrder.ymd);
    final credit = parseAmountMinor(
      row[m.credit] ?? '',
      style: m.decimalStyle,
      scale: scale,
    );
    final debit = parseAmountMinor(
      row[m.debit] ?? '',
      style: m.decimalStyle,
      scale: scale,
    );
    final sourceId = (row[m.reference] ?? '').trim();

    if (summaryRecordTypes.contains(recordType)) {
      return RowInterpretation(
        kind: ImportKind.summary,
        description: 'Resumen: $recordType',
        date: date,
        amountMinor: (credit ?? 0) - (debit ?? 0),
      );
    }
    int? amount;
    if (credit == null && debit == null) {
      issues.add(
        const ImportIssue(
          IssueSeverity.error,
          'Sin monto en NET_CREDIT_AMOUNT ni NET_DEBIT_AMOUNT',
        ),
      );
    } else {
      amount = (credit ?? 0).abs() - (debit ?? 0).abs();
    }
    if (date == null) {
      issues.add(const ImportIssue(IssueSeverity.error, 'Fecha inválida'));
    }

    var kind = ImportKind.adjustment;
    var guessed = false;
    var label = desc;
    final known = _descriptionKinds.entries
        .where((e) => descKey == e.key || descKey.startsWith('${e.key}_'))
        .firstOrNull;
    if (known != null) {
      kind = known.value.$1;
      label = known.value.$2;
    } else if (descKey.startsWith('reserve') || descKey.contains('_reserve')) {
      kind = ImportKind.adjustment;
      label = 'Dinero retenido ($desc)';
    } else if (descKey.startsWith('tax') || descKey.contains('_tax')) {
      kind = ImportKind.fee;
      label = 'Impuesto ($desc)';
    } else {
      final c = classifyKind(null, desc, amount);
      kind = c.kind;
      guessed = true;
      issues.add(
        ImportIssue(
          IssueSeverity.warning,
          'Tipo "$desc" no reconocido: se clasificó por el signo del monto',
        ),
      );
    }
    // Keep the documented sign (credit − debit); only fix kinds whose
    // direction is intrinsic when the report shows the opposite sign.
    if (kind.direction != null &&
        amount != null &&
        amount != 0 &&
        amount.sign != kind.direction) {
      issues.add(
        ImportIssue(
          IssueSeverity.warning,
          'El signo del monto no coincide con "${kind.label}"; se respetó el reporte',
        ),
      );
      kind = amount > 0 ? ImportKind.income : ImportKind.expense;
    }
    return RowInterpretation(
      kind: kind,
      kindGuessed: guessed,
      description: cleanText(
        sourceId.isEmpty
            ? 'Mercado Pago · $label'
            : 'Mercado Pago · $label #$sourceId',
      ),
      date: date,
      amountMinor: amount,
      reference: sourceId.isEmpty
          ? null
          : 'mp:$sourceId:$recordType:$descKey:${row[m.date]?.trim()}',
      issues: issues,
    );
  }
}

// ── Generic bank / wallet statement ──────────────────────────────────────────

class GenericCashFormat extends ImportFormat {
  const GenericCashFormat();

  @override
  String get id => 'generic_cash';
  @override
  String get name => 'Estado de cuenta genérico';
  @override
  String get summary =>
      'Cualquier CSV con fecha, descripción y monto (o columnas de cargo y '
      'abono). Tú confirmas qué significa cada columna.';
  @override
  bool get documented => false;
  @override
  ImportTargetKind get preferredTarget => ImportTargetKind.cash;

  @override
  double score(List<String> headers) {
    final hasDate = _find(headers, _dateSyn) != null;
    final hasAmount =
        _find(headers, _amountSyn) != null ||
        (_find(headers, _creditSyn) != null &&
            _find(headers, _debitSyn) != null);
    return hasDate && hasAmount ? 0.5 : 0.05;
  }

  @override
  ColumnMapping proposeMapping(CsvTable table) {
    final h = table.headers;
    final date = _find(h, _dateSyn);
    final credit = _find(h, _creditSyn, exclude: _set([date]));
    final debit = _find(
      h,
      _debitSyn,
      exclude: {date, credit}.whereType<String>().toSet(),
    );
    final useSplit = credit != null && debit != null;
    final used = {date, credit, debit}.whereType<String>().toSet();
    final amount = useSplit ? null : _find(h, _amountSyn, exclude: used);
    final m = ColumnMapping(
      date: date,
      description: _find(
        h,
        _descSyn,
        exclude: {
          ...used,
          ..._set([amount]),
        },
      ),
      amount: amount,
      credit: useSplit ? credit : null,
      debit: useSplit ? debit : null,
      type: _find(h, _typeSyn, exclude: used),
      reference: _find(h, _refSyn, exclude: used),
    );
    return _detectNumbers(table, m);
  }

  @override
  RowInterpretation interpret(
    Map<String, String> row,
    ColumnMapping m,
    int scale,
  ) => interpretGeneric(row, m, scale, brokerage: false);
}

// ── Generic brokerage (GBM and others) ───────────────────────────────────────

/// Brokerage statements vary by firm and are not publicly documented (GBM
/// included), so the layout is mapped by the user: date, type, symbol,
/// quantity, amount and optional fee/reference columns.
class GenericBrokerageFormat extends ImportFormat {
  const GenericBrokerageFormat();

  @override
  String get id => 'generic_brokerage';
  @override
  String get name => 'Casa de bolsa (GBM u otra)';
  @override
  String get summary =>
      'Movimientos de una cuenta de inversión: depósitos, retiros, compras y '
      'ventas con emisora y títulos, dividendos y comisiones.';
  @override
  bool get documented => false;
  @override
  ImportTargetKind get preferredTarget => ImportTargetKind.investment;

  @override
  double score(List<String> headers) {
    final hasSymbol = _find(headers, _symbolSyn) != null;
    final hasQty = _find(headers, _qtySyn) != null;
    final hasDate = _find(headers, _dateSyn) != null;
    if (hasSymbol && hasQty && hasDate) return 0.8;
    if (hasSymbol && hasDate) return 0.4;
    return 0;
  }

  @override
  ColumnMapping proposeMapping(CsvTable table) {
    final h = table.headers;
    final date = _find(h, _dateSyn);
    final symbol = _find(
      h,
      _symbolSyn,
      exclude: {date}.whereType<String>().toSet(),
    );
    final qty = _find(
      h,
      _qtySyn,
      exclude: {date, symbol}.whereType<String>().toSet(),
    );
    final used = {date, symbol, qty}.whereType<String>().toSet();
    final price = _find(h, _priceSyn, exclude: used);
    final fee = _find(
      h,
      _feeSyn,
      exclude: {
        ...used,
        ..._set([price]),
      },
    );
    final used2 = {...used, price, fee}.whereType<String>().toSet();
    final amount = _find(h, _amountSyn, exclude: used2);
    final m = ColumnMapping(
      date: date,
      symbol: symbol,
      quantity: qty,
      price: price,
      fee: fee,
      amount: amount,
      type: _find(
        h,
        _typeSyn,
        exclude: {
          ...used2,
          ..._set([amount]),
        },
      ),
      description: _find(
        h,
        _descSyn,
        exclude: {
          ...used2,
          ..._set([amount]),
        },
      ),
      reference: _find(
        h,
        _refSyn,
        exclude: {
          ...used2,
          ..._set([amount]),
        },
      ),
    );
    return _detectNumbers(table, m);
  }

  @override
  RowInterpretation interpret(
    Map<String, String> row,
    ColumnMapping m,
    int scale,
  ) => interpretGeneric(row, m, scale, brokerage: true);
}

/// Shared interpretation for user-mapped layouts.
RowInterpretation interpretGeneric(
  Map<String, String> row,
  ColumnMapping m,
  int scale, {
  required bool brokerage,
}) {
  final issues = <ImportIssue>[];
  String cell(String? h) => h == null ? '' : (row[h] ?? '').trim();

  final date = parseDateCell(cell(m.date), order: m.dateOrder);
  if (date == null) {
    issues.add(
      ImportIssue(
        IssueSeverity.error,
        cell(m.date).isEmpty
            ? 'Falta la fecha'
            : 'Fecha inválida: "${cell(m.date)}"',
      ),
    );
  }

  int? amount;
  if (m.amount != null) {
    final raw = cell(m.amount);
    amount = parseAmountMinor(raw, style: m.decimalStyle, scale: scale);
    if (amount == null) {
      issues.add(
        ImportIssue(
          IssueSeverity.error,
          raw.isEmpty ? 'Falta el monto' : 'Monto inválido: "$raw"',
        ),
      );
    } else if (!m.positiveIsInflow) {
      amount = -amount;
    }
  } else {
    final cRaw = cell(m.credit), dRaw = cell(m.debit);
    final c = parseAmountMinor(cRaw, style: m.decimalStyle, scale: scale);
    final d = parseAmountMinor(dRaw, style: m.decimalStyle, scale: scale);
    if ((cRaw.isNotEmpty && c == null) || (dRaw.isNotEmpty && d == null)) {
      issues.add(
        const ImportIssue(IssueSeverity.error, 'Monto inválido en cargo/abono'),
      );
    } else if (c == null && d == null) {
      issues.add(
        const ImportIssue(IssueSeverity.error, 'Sin monto en cargo ni abono'),
      );
    } else {
      amount = (c ?? 0).abs() - (d ?? 0).abs();
    }
  }

  final typeText = cell(m.type);
  final desc = cell(m.description);
  final symbol = brokerage && m.symbol != null
      ? cell(m.symbol).toUpperCase()
      : null;
  final c = classifyKind(
    typeText.isEmpty ? null : typeText,
    desc.isEmpty ? typeText : desc,
    amount,
  );
  var kind = c.kind;
  if (brokerage &&
      kind == ImportKind.income &&
      (symbol ?? '').isNotEmpty &&
      c.guessed) {
    issues.add(
      const ImportIssue(
        IssueSeverity.warning,
        'No se reconoció el tipo de operación; revisa si es compra o venta',
      ),
    );
  }
  if (typeText.isNotEmpty && c.guessed) {
    issues.add(
      ImportIssue(
        IssueSeverity.warning,
        'Tipo "$typeText" no reconocido: se clasificó por el signo',
      ),
    );
  }
  if (brokerage || typeText.isNotEmpty) {
    amount = applyDirection(kind, amount);
  }

  int? fee;
  if (m.fee != null && cell(m.fee).isNotEmpty) {
    fee = parseAmountMinor(
      cell(m.fee),
      style: m.decimalStyle,
      scale: scale,
    )?.abs();
    if (fee == null) {
      issues.add(
        ImportIssue(IssueSeverity.error, 'Comisión inválida: "${cell(m.fee)}"'),
      );
    }
  }

  String? qty;
  if (brokerage && (kind == ImportKind.purchase || kind == ImportKind.sale)) {
    qty = cell(m.quantity);
    if ((symbol ?? '').isEmpty) {
      issues.add(const ImportIssue(IssueSeverity.error, 'Falta la emisora'));
    }
    if (qty.isEmpty) {
      issues.add(const ImportIssue(IssueSeverity.error, 'Faltan los títulos'));
    }
  }

  final ref = cell(m.reference);
  final label = desc.isNotEmpty
      ? desc
      : [typeText, symbol ?? ''].where((s) => s.isNotEmpty).join(' ');
  return RowInterpretation(
    kind: kind,
    kindGuessed: c.guessed,
    description: cleanText(label.isEmpty ? 'Movimiento importado' : label),
    date: date,
    amountMinor: amount,
    reference: ref.isEmpty ? null : ref,
    symbol: (symbol ?? '').isEmpty ? null : symbol,
    quantityText: qty,
    feeMinor: fee,
    issues: issues,
  );
}
