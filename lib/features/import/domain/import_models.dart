import 'value_parsers.dart';

/// What a CSV row represents. Mapped to the ledger by [importableAs].
enum ImportKind {
  income,
  expense,
  deposit,
  withdrawal,
  transferIn,
  transferOut,
  purchase,
  sale,
  dividend,
  interest,
  yieldReturn,
  fee,
  refund,
  adjustment,

  /// Statement summary line (opening/closing balance, totals). Never a
  /// movement.
  summary,
}

extension ImportKindX on ImportKind {
  String get label => switch (this) {
    ImportKind.income => 'Ingreso',
    ImportKind.expense => 'Gasto',
    ImportKind.deposit => 'Depósito',
    ImportKind.withdrawal => 'Retiro',
    ImportKind.transferIn => 'Transferencia recibida',
    ImportKind.transferOut => 'Transferencia enviada',
    ImportKind.purchase => 'Compra',
    ImportKind.sale => 'Venta',
    ImportKind.dividend => 'Dividendo',
    ImportKind.interest => 'Interés',
    ImportKind.yieldReturn => 'Rendimiento',
    ImportKind.fee => 'Comisión / impuesto',
    ImportKind.refund => 'Reembolso',
    ImportKind.adjustment => 'Ajuste',
    ImportKind.summary => 'Resumen (no es movimiento)',
  };

  /// Intrinsic cash direction (+1 in, −1 out) or null when the sign of the
  /// source amount decides.
  int? get direction => switch (this) {
    ImportKind.deposit ||
    ImportKind.transferIn ||
    ImportKind.sale ||
    ImportKind.dividend ||
    ImportKind.interest ||
    ImportKind.yieldReturn ||
    ImportKind.income => 1,
    ImportKind.withdrawal ||
    ImportKind.transferOut ||
    ImportKind.purchase ||
    ImportKind.fee ||
    ImportKind.expense => -1,
    _ => null,
  };

  bool get isTransferLike =>
      this == ImportKind.deposit ||
      this == ImportKind.withdrawal ||
      this == ImportKind.transferIn ||
      this == ImportKind.transferOut;
}

enum ImportTargetKind { cash, investment }

/// How a kind lands in each target ledger.
enum LedgerEffect {
  cashIncome,
  cashExpense,
  invDeposit,
  invWithdrawal,
  invBuy,
  invSell,
  invIncome,
  invFee,
}

/// Returns the ledger effect, or the reason it cannot be imported there.
/// Transfers are never income/expense in Cartera (no double counting);
/// deposits/withdrawals into an investment account are contributions, never
/// returns (FINANCIAL_RULES R1).
({LedgerEffect? effect, String? reason}) importableAs(
  ImportKind kind,
  ImportTargetKind target,
  int signedMinor,
) {
  if (kind == ImportKind.summary) {
    return (effect: null, reason: 'Línea de resumen del estado de cuenta');
  }
  if (kind == ImportKind.adjustment) {
    return (
      effect: null,
      reason: 'Ajuste o retención: revísalo y cámbiale el tipo si corresponde',
    );
  }
  if (target == ImportTargetKind.cash) {
    if (kind.isTransferLike) {
      return (
        effect: null,
        reason:
            'Transferencia: no es ingreso ni gasto. Regístrala como '
            'transferencia entre tus cuentas si aplica.',
      );
    }
    return (
      effect: signedMinor >= 0
          ? LedgerEffect.cashIncome
          : LedgerEffect.cashExpense,
      reason: null,
    );
  }
  return switch (kind) {
    ImportKind.deposit ||
    ImportKind.transferIn => (effect: LedgerEffect.invDeposit, reason: null),
    ImportKind.withdrawal || ImportKind.transferOut => (
      effect: LedgerEffect.invWithdrawal,
      reason: null,
    ),
    ImportKind.purchase => (effect: LedgerEffect.invBuy, reason: null),
    ImportKind.sale => (effect: LedgerEffect.invSell, reason: null),
    ImportKind.dividend ||
    ImportKind.interest ||
    ImportKind.yieldReturn => (effect: LedgerEffect.invIncome, reason: null),
    ImportKind.fee => (effect: LedgerEffect.invFee, reason: null),
    _ => (
      effect: null,
      reason:
          'En una cuenta de inversión usa depósito, retiro, compra, '
          'venta, dividendo/interés o comisión',
    ),
  };
}

enum IssueSeverity { error, warning }

class ImportIssue {
  const ImportIssue(this.severity, this.message);
  final IssueSeverity severity;
  final String message;
  bool get isError => severity == IssueSeverity.error;
}

enum DuplicateStatus {
  none,

  /// Same reference earlier in this file.
  inFile,

  /// Reference already imported in a previous batch / existing record.
  previousImport,

  /// Same day, amount and direction as an existing movement (no reference
  /// to be sure) — excluded by default, user can include it.
  possibleExisting,
}

/// Column roles a mapping can assign.
class ColumnMapping {
  const ColumnMapping({
    this.date,
    this.description,
    this.amount,
    this.credit,
    this.debit,
    this.type,
    this.reference,
    this.symbol,
    this.quantity,
    this.price,
    this.fee,
    this.dateOrder = DateOrder.dmy,
    this.decimalStyle = DecimalStyle.dot,
    this.positiveIsInflow = true,
  });

  final String? date;
  final String? description;

  /// Single signed amount column…
  final String? amount;

  /// …or separate credit (in) / debit (out) columns.
  final String? credit;
  final String? debit;
  final String? type;
  final String? reference;
  final String? symbol;
  final String? quantity;
  final String? price;
  final String? fee;
  final DateOrder dateOrder;
  final DecimalStyle decimalStyle;

  /// For a single amount column: true when positive = money in.
  final bool positiveIsInflow;

  bool get hasAmount => amount != null || credit != null || debit != null;

  /// First missing required role, or null.
  String? get missingRequired {
    if (date == null) return 'Elige la columna de fecha';
    if (!hasAmount) return 'Elige la columna de monto (o cargo/abono)';
    return null;
  }

  ColumnMapping copyWith({
    Object? date = _keep,
    Object? description = _keep,
    Object? amount = _keep,
    Object? credit = _keep,
    Object? debit = _keep,
    Object? type = _keep,
    Object? reference = _keep,
    Object? symbol = _keep,
    Object? quantity = _keep,
    Object? price = _keep,
    Object? fee = _keep,
    DateOrder? dateOrder,
    DecimalStyle? decimalStyle,
    bool? positiveIsInflow,
  }) {
    String? pick(Object? v, String? cur) =>
        identical(v, _keep) ? cur : v as String?;
    return ColumnMapping(
      date: pick(date, this.date),
      description: pick(description, this.description),
      amount: pick(amount, this.amount),
      credit: pick(credit, this.credit),
      debit: pick(debit, this.debit),
      type: pick(type, this.type),
      reference: pick(reference, this.reference),
      symbol: pick(symbol, this.symbol),
      quantity: pick(quantity, this.quantity),
      price: pick(price, this.price),
      fee: pick(fee, this.fee),
      dateOrder: dateOrder ?? this.dateOrder,
      decimalStyle: decimalStyle ?? this.decimalStyle,
      positiveIsInflow: positiveIsInflow ?? this.positiveIsInflow,
    );
  }
}

const Object _keep = Object();

/// One interpreted CSV row. Immutable; user edits produce copies.
class ImportRecord {
  const ImportRecord({
    required this.index,
    required this.line,
    required this.raw,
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
    this.duplicate = DuplicateStatus.none,
    this.include = true,
  });

  final int index;

  /// 1-based source line in the file.
  final int line;

  /// Original cells, unmodified (traceability).
  final Map<String, String> raw;
  final DateTime? date;

  /// Signed minor units: + money into the target account, − out.
  final int? amountMinor;
  final ImportKind kind;

  /// True when the kind came from the amount sign / a keyword fallback
  /// rather than an explicit, recognised type value.
  final bool kindGuessed;
  final String description;
  final String? reference;
  final String? symbol;
  final String? quantityText;
  final int? feeMinor;
  final List<ImportIssue> issues;
  final DuplicateStatus duplicate;

  /// Whether the user wants it imported (defaults computed by the engine).
  final bool include;

  bool get hasErrors => issues.any((i) => i.isError);

  ImportRecord copyWith({
    ImportKind? kind,
    bool? kindGuessed,
    List<ImportIssue>? issues,
    DuplicateStatus? duplicate,
    bool? include,
    int? amountMinor,
  }) => ImportRecord(
    index: index,
    line: line,
    raw: raw,
    date: date,
    amountMinor: amountMinor ?? this.amountMinor,
    kind: kind ?? this.kind,
    kindGuessed: kindGuessed ?? this.kindGuessed,
    description: description,
    reference: reference,
    symbol: symbol,
    quantityText: quantityText,
    feeMinor: feeMinor,
    issues: issues ?? this.issues,
    duplicate: duplicate ?? this.duplicate,
    include: include ?? this.include,
  );
}
