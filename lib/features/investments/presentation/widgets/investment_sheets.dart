import 'package:flutter/material.dart';
import '../../../home/presentation/widgets/funds_guard.dart';
import '../../domain/cash_link.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/utils/id_gen.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/design_system/vx_forms.dart';
import '../../../home/domain/models/account.dart';
import '../../../home/presentation/providers/home_provider.dart';
import '../../domain/money.dart';
import '../../domain/models/investment_models.dart';
import '../providers/investments_providers.dart';
import '../utils/decimal_input.dart';
import 'investment_widgets.dart';

Future<void> showAddInvestmentAccountSheet(BuildContext context) =>
    showVxSheet(context, (_) => const _AddAccountSheet());

/// Creates a user-defined asset. Returns it, or null if cancelled.
Future<Asset?> showCustomAssetSheet(BuildContext context) =>
    showVxSheet<Asset>(context, (_) => const _CustomAssetSheet());

/// Records a manual valuation for a custom asset.
Future<void> showManualPriceSheet(
  BuildContext context,
  Asset asset,
  String currency,
) => showVxSheet(
  context,
  (_) => _ManualPriceSheet(asset: asset, currency: currency),
);

Future<void> showAddEntrySheet(
  BuildContext context,
  InvestmentAccount account, {
  InvestmentEntryType? initialType,
}) => showVxSheet(
  context,
  (_) => _AddEntrySheet(account: account, initialType: initialType),
);

// ── Shared form chrome ───────────────────────────────────────────────────────

/// Symbol for an account currency, falling back to the code.
String _symbolFor(String code) => kCurrencies[code]?.symbol ?? '$code ';

class _SheetScaffold extends StatelessWidget {
  const _SheetScaffold({
    required this.title,
    required this.children,
    required this.primaryLabel,
    required this.onPrimary,
    this.subtitle,
    this.help,
    this.busy = false,
  });

  final String title;
  final String? subtitle;
  final VxHelp? help;
  final List<Widget> children;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final bool busy;

  @override
  Widget build(BuildContext context) => VxFormSheet(
    title: title,
    subtitle: subtitle,
    help: help,
    primaryLabel: primaryLabel,
    onPrimary: onPrimary,
    busy: busy,
    children: children,
  );
}

/// Glass pills inside a form section (single choice).
class _ChoicePills<T> extends StatelessWidget {
  const _ChoicePills({
    required this.options,
    required this.selected,
    required this.onSelected,
    this.trailing,
  });

  final List<(T, String)> options;
  final T? selected;
  final ValueChanged<T> onSelected;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final (value, label) in options)
            _Pill(
              label: label,
              selected: value == selected,
              onTap: () {
                Haptics.selectionClick();
                onSelected(value);
              },
            ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = selected ? Colors.white : c.textPrimary;
    return Semantics(
      button: true,
      selected: selected,
      child: VxPressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppColors.accent : c.ink(0.06),
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(
              color: selected ? Colors.transparent : c.ink(0.08),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: fg),
                const SizedBox(width: 4),
              ],
              Text(label, style: AppTypography.labelL.copyWith(color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.sm),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: AppTypography.bodyS.copyWith(color: AppColors.negative),
    ),
  );
}

// ── New account ──────────────────────────────────────────────────────────────

class _AddAccountSheet extends ConsumerStatefulWidget {
  const _AddAccountSheet();

  @override
  ConsumerState<_AddAccountSheet> createState() => _AddAccountSheetState();
}

class _AddAccountSheetState extends ConsumerState<_AddAccountSheet> {
  InvestmentInstitution _institution = InvestmentInstitution.mercadoPago;
  final _name = TextEditingController(text: 'Mercado Pago');
  ValuationMethod _otherMethod = ValuationMethod.balanceSnapshot;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _pick(InvestmentInstitution i) {
    setState(() {
      _institution = i;
      _name.text = i == InvestmentInstitution.other ? '' : i.label;
      _error = null;
    });
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Ponle un nombre a la cuenta');
      return;
    }
    final currency = ref.read(currencyCodeProvider);
    if (!kCurrencies.containsKey(currency)) {
      setState(() => _error = 'Moneda $currency no soportada para inversiones');
      return;
    }
    setState(() => _busy = true);
    final method = _institution == InvestmentInstitution.other
        ? _otherMethod
        : _institution.defaultValuation;
    final account = InvestmentAccount(
      id: generateId(),
      name: name,
      institution: _institution,
      currency: currency,
      valuationMethod: method,
      tracksCash: _institution.defaultTracksCash,
      createdAt: DateTime.now().toUtc(),
    );
    try {
      await ref.read(investmentsProvider.notifier).addAccount(account);
      Haptics.mediumImpact();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      setState(() {
        _busy = false;
        _error = 'No se pudo guardar la cuenta';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(currencyCodeProvider);
    final explainer = switch (_institution) {
      InvestmentInstitution.mercadoPago =>
        'Mercado Pago no ofrece una API pública para consultar rendimientos de '
            'cuentas personales. Registra tus depósitos, retiros y, de vez en '
            'cuando, el saldo que ves en su app: Vexa calcula el rendimiento '
            'real separándolo de tus depósitos.',
      InvestmentInstitution.bitcoin =>
        'Registra cada compra y venta con su cantidad y costo. El precio se '
            'obtiene de CoinGecko; Vexa calcula costo promedio y ganancia '
            'realizada y no realizada.',
      InvestmentInstitution.gbm =>
        'GBM no ofrece una API para terceros. Da de alta tus emisoras (BMV, '
            'SIC) como activos, registra depósitos, compras y ventas, y '
            'actualiza su precio a mano cuando quieras: Vexa calcula costo '
            'promedio y ganancias, y marca esos precios como "Manual".',
      InvestmentInstitution.other =>
        _otherMethod == ValuationMethod.balanceSnapshot
            ? 'Para cuentas de rendimiento (pagarés, cuentas remuneradas): '
                  'registra movimientos y saldos.'
            : 'Para activos con precio: Bitcoin (CoinGecko) o activos que '
                  'des de alta y valúes manualmente.',
    };

    return _SheetScaffold(
      title: 'Nueva cuenta de inversión',
      help: VxHelp(
        '¿Cómo funciona?',
        '$explainer\n\n'
            'Vexa no se conecta a tu cuenta: todo lo registras tú.\n\n'
            'Si ya la tienes en Cartera como cuenta normal, no la dupliques '
            'aquí: tu patrimonio se contaría dos veces.',
      ),
      primaryLabel: 'Crear cuenta',
      busy: _busy,
      onPrimary: _save,
      children: [
        VxTypeGrid<InvestmentInstitution>(
          options: [
            for (final i in InvestmentInstitution.values)
              VxOption(i, i.label, icon: _institutionIcon(i)),
          ],
          selected: _institution,
          onChanged: _pick,
        ),
        if (_institution == InvestmentInstitution.other)
          VxFormSection(
            title: 'Cómo se valúa',
            help: const VxHelp(
              'Cómo se valúa',
              'Por saldo: cuentas de rendimiento (pagarés, cuentas '
                  'remuneradas). Registras movimientos y, de vez en cuando, '
                  'el saldo.\n\n'
                  'Precio de mercado: activos con precio, como Bitcoin '
                  '(CoinGecko) o activos que des de alta y valúes a mano.',
            ),
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: VxSegmented<ValuationMethod>(
                  segments: const [
                    (ValuationMethod.balanceSnapshot, 'Por saldo'),
                    (ValuationMethod.marketPriced, 'Precio de mercado'),
                  ],
                  selected: _otherMethod,
                  onChanged: (m) => setState(() => _otherMethod = m),
                ),
              ),
            ],
          ),
        VxFormSection(
          help: const VxHelp(
            'Moneda',
            'Se usa tu moneda principal. Vexa no convierte entre monedas '
                'automáticamente para no mostrarte valores imprecisos.',
          ),
          footer: 'No la dupliques si ya está en Cartera.',
          children: [
            VxFormTextRow(
              label: 'Nombre',
              controller: _name,
              hint: 'Ej. Mi cuenta',
              errorText: _error,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            VxInfoRow(label: 'Moneda', value: currency),
          ],
        ),
      ],
    );
  }
}

IconData _institutionIcon(InvestmentInstitution i) => switch (i) {
  InvestmentInstitution.mercadoPago => Icons.account_balance_wallet_outlined,
  InvestmentInstitution.bitcoin => Icons.currency_bitcoin_rounded,
  InvestmentInstitution.gbm => Icons.candlestick_chart_outlined,
  InvestmentInstitution.other => Icons.more_horiz_rounded,
};

// ── New entry ────────────────────────────────────────────────────────────────

class _AddEntrySheet extends ConsumerStatefulWidget {
  const _AddEntrySheet({required this.account, this.initialType});
  final InvestmentAccount account;
  final InvestmentEntryType? initialType;

  @override
  ConsumerState<_AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends ConsumerState<_AddEntrySheet> {
  late InvestmentEntryType _type;
  final _amount = TextEditingController();
  final _quantity = TextEditingController();
  final _fee = TextEditingController();
  final _note = TextEditingController();
  DateTime _date = DateTime.now();
  String? _linkedCashId;
  String? _assetId;
  String? _amountError;
  String? _quantityError;
  String? _feeError;
  String? _formError;
  bool _busy = false;

  InvestmentAccount get _acct => widget.account;
  bool get _isSnapshot =>
      _acct.valuationMethod == ValuationMethod.balanceSnapshot;
  bool get _isTrade =>
      _type == InvestmentEntryType.buy || _type == InvestmentEntryType.sell;

  List<InvestmentEntryType> get _types => _isSnapshot
      ? const [
          InvestmentEntryType.balanceSnapshot,
          InvestmentEntryType.deposit,
          InvestmentEntryType.withdrawal,
        ]
      : [
          InvestmentEntryType.buy,
          InvestmentEntryType.sell,
          if (_acct.tracksCash) ...[
            InvestmentEntryType.deposit,
            InvestmentEntryType.withdrawal,
          ],
          InvestmentEntryType.income,
          InvestmentEntryType.fee,
        ];

  /// Assets this account can trade: BTC wallets trade BTC; brokerages
  /// (GBM / other) trade user-defined assets (and BTC for "other").
  List<Asset> _assetOptions(List<Asset> custom) => switch (_acct.institution) {
    InvestmentInstitution.bitcoin => const [Assets.btc],
    InvestmentInstitution.gbm => custom,
    _ => [Assets.btc, ...custom],
  };

  Asset? _selectedAsset(List<Asset> custom) {
    final options = _assetOptions(custom);
    for (final a in options) {
      if (a.id == _assetId) return a;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _type = widget.initialType != null && _types.contains(widget.initialType)
        ? widget.initialType!
        : _types.first;
    final custom =
        ref.read(investmentsProvider).valueOrNull?.customAssets ?? const [];
    final options = _assetOptions(custom);
    _assetId = options.isEmpty ? null : options.first.id;
  }

  Future<void> _createAsset() async {
    final created = await showCustomAssetSheet(context);
    if (created != null && mounted) {
      setState(() {
        _assetId = created.id;
        _formError = null;
      });
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _quantity.dispose();
    _fee.dispose();
    _note.dispose();
    super.dispose();
  }

  String get _amountLabel => switch (_type) {
    InvestmentEntryType.balanceSnapshot => 'Saldo actual en la app',
    InvestmentEntryType.buy => 'Costo total (sin comisión)',
    InvestmentEntryType.sell => 'Total recibido (sin comisión)',
    InvestmentEntryType.income => 'Monto recibido',
    InvestmentEntryType.fee => 'Comisión',
    _ => 'Monto',
  };

  bool get _canLink => _type != InvestmentEntryType.balanceSnapshot;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2009),
      lastDate: now,
    );
    if (d == null || !mounted) return;
    final isToday =
        d.year == now.year && d.month == now.month && d.day == now.day;
    // Today keeps the current time (so it sorts after earlier entries);
    // past days use noon local, away from DST/midnight edges.
    setState(
      () => _date = isToday ? now : DateTime(d.year, d.month, d.day, 12),
    );
  }

  Future<void> _save() async {
    setState(() {
      _amountError = _quantityError = _feeError = _formError = null;
    });
    final cur = _acct.currency;
    Money? amount;
    Quantity? quantity;
    Money? fee;

    final a = normalizeDecimalInput(_amount.text);
    try {
      if (a == null) throw const FormatException();
      amount = Money.parse(a, cur);
    } on FormatException {
      _amountError =
          'Monto inválido (máx. ${currencyInfo(cur).decimals} decimales)';
    }
    final custom =
        ref.read(investmentsProvider).valueOrNull?.customAssets ?? const [];
    final asset = _selectedAsset(custom);
    if (_isTrade && asset == null) {
      setState(() => _formError = 'Elige o da de alta el activo');
      return;
    }
    if (_isTrade) {
      final q = normalizeDecimalInput(_quantity.text, isQuantity: true);
      try {
        if (q == null) throw const FormatException();
        quantity = Quantity.parse(q, asset!.quantityScale);
      } on FormatException {
        _quantityError = asset!.quantityScale == 0
            ? 'Cantidad inválida (solo enteros)'
            : 'Cantidad inválida (máx. ${asset.quantityScale} decimales)';
      }
      if (_fee.text.trim().isNotEmpty) {
        final f = normalizeDecimalInput(_fee.text);
        try {
          if (f == null) throw const FormatException();
          fee = Money.parse(f, cur);
        } on FormatException {
          _feeError = 'Comisión inválida';
        }
      }
    }
    if (_amountError != null || _quantityError != null || _feeError != null) {
      setState(() {});
      return;
    }

    final entry = InvestmentEntry(
      id: generateId(),
      accountId: _acct.id,
      type: _type,
      timestamp: _date.toUtc(),
      amount: amount!,
      assetId: _isTrade ? asset!.id : null,
      quantity: quantity,
      fee: fee,
      linkedCashAccountId: _canLink ? _linkedCashId : null,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
    );

    // Money leaving the linked Cartera account must fit in its balance.
    final eff = cashLinkEffect(entry);
    if (eff != null && eff.isNegative) {
      final cash = ref
          .read(accountsProvider)
          .where((a) => a.id == entry.linkedCashAccountId)
          .firstOrNull;
      if (cash != null &&
          !await ensureFunds(
            context,
            ref,
            account: cash,
            outflow: -eff.toDouble(),
            action: 'mover',
          )) {
        return;
      }
      if (!mounted) return;
    }

    setState(() => _busy = true);
    try {
      final err = await ref.read(investmentsProvider.notifier).addEntry(entry);
      if (!mounted) return;
      if (err != null) {
        setState(() {
          _busy = false;
          _formError = err;
        });
        return;
      }
      Haptics.mediumImpact();
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _formError = 'No se pudo guardar. Inténtalo de nuevo.';
        });
      }
    }
  }

  static const _kNoLink = '__none__';

  Future<void> _pickLinked(List<Account> cashAccounts) async {
    final picked = await showVxOptions<String>(
      context,
      title: 'Cuenta de Cartera',
      selected: _linkedCashId ?? _kNoLink,
      options: [
        const VxOption(_kNoLink, 'No vincular', icon: Icons.link_off_rounded),
        for (final a in cashAccounts)
          VxOption(a.id, a.name, icon: a.icon.iconData, color: a.color),
      ],
    );
    if (picked == null || !mounted) return;
    setState(() => _linkedCashId = picked == _kNoLink ? null : picked);
  }

  @override
  Widget build(BuildContext context) {
    final appCurrency = ref.watch(currencyCodeProvider);
    final cashAccounts = ref.watch(accountsProvider);
    final linkable = appCurrency == _acct.currency;
    final custom = ref.watch(
      investmentsProvider.select(
        (s) => s.valueOrNull?.customAssets ?? const <Asset>[],
      ),
    );
    final assetOptions = _assetOptions(custom);
    final asset = _selectedAsset(custom);

    String? linkedName;
    for (final a in cashAccounts) {
      if (a.id == _linkedCashId) linkedName = a.name;
    }
    final canLinkCash = _canLink && linkable && cashAccounts.isNotEmpty;
    final more = [if (_isTrade) 'comisión', if (canLinkCash) 'cuenta', 'nota'];
    final moreSummary =
        '${more.first[0].toUpperCase()}${more.join(', ').substring(1)}';

    return _SheetScaffold(
      title: 'Nuevo movimiento',
      subtitle: _acct.name,
      help: _entryHelp(),
      primaryLabel: 'Guardar',
      busy: _busy,
      onPrimary: _save,
      children: [
        VxTypeGrid<InvestmentEntryType>(
          options: [
            for (final t in _types)
              VxOption(t, _entryShortLabel(t), icon: _entryIcon(t)),
          ],
          selected: _type,
          onChanged: (t) => setState(() {
            _type = t;
            _formError = null;
          }),
        ),
        const SizedBox(height: AppSpacing.md),
        VxAmountInput(
          fieldKey: const Key('entry-amount'),
          controller: _amount,
          currency: _symbolFor(_acct.currency),
          label: '$_amountLabel (${_acct.currency})',
        ),
        if (_amountError != null) _ErrorText(_amountError!),
        if (_isTrade && _acct.institution != InvestmentInstitution.bitcoin)
          VxFormSection(
            title: 'Activo',
            footer: assetOptions.isEmpty
                ? 'Da de alta la emisora para registrar compras y ventas.'
                : null,
            children: [
              _ChoicePills<String>(
                options: [for (final a in assetOptions) (a.id, a.symbol)],
                selected: _assetId,
                onSelected: (id) => setState(() => _assetId = id),
                trailing: _Pill(
                  key: const Key('new-asset'),
                  label: 'Nuevo activo',
                  icon: Icons.add_rounded,
                  selected: false,
                  onTap: _createAsset,
                ),
              ),
            ],
          ),
        VxFormSection(
          children: [
            if (_isTrade && asset != null)
              VxFormTextRow(
                fieldKey: const Key('entry-quantity'),
                label: 'Cantidad de ${asset.symbol}',
                controller: _quantity,
                keyboardType: TextInputType.numberWithOptions(
                  decimal: asset.quantityScale > 0,
                ),
                hint: asset.quantityScale == 0
                    ? '0'
                    : '0.${'0' * asset.quantityScale}',
                errorText: _quantityError,
              ),
            VxSettingsRow(
              icon: Icons.calendar_today_rounded,
              label: 'Fecha',
              value: formatDate(_date),
              onTap: _pickDate,
            ),
          ],
        ),
        VxMoreOptions(
          // Re-mount opened when a hidden field has an error.
          key: ValueKey(_feeError != null),
          initiallyExpanded: _feeError != null,
          summary: moreSummary,
          children: [
            if (_isTrade || canLinkCash)
              VxFormSection(
                help: canLinkCash
                    ? const VxHelp(
                        'Cuenta de Cartera',
                        'Al vincular una cuenta, Vexa mueve su saldo como una '
                            'transferencia hacia o desde esta inversión. No se '
                            'registra como gasto ni como ingreso.',
                      )
                    : null,
                children: [
                  if (_isTrade)
                    VxFormTextRow(
                      label: 'Comisión',
                      controller: _fee,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      hint: '0.00',
                      errorText: _feeError,
                    ),
                  if (canLinkCash)
                    VxSettingsRow(
                      icon: Icons.link_rounded,
                      label: 'Cuenta de Cartera',
                      value: linkedName ?? 'No vincular',
                      onTap: () => _pickLinked(cashAccounts),
                    ),
                ],
              ),
            VxFormSection(
              children: [
                VxFormTextRow(
                  label: 'Nota',
                  controller: _note,
                  maxLength: 140,
                  stacked: true,
                  maxLines: 3,
                ),
              ],
            ),
          ],
        ),
        if (_formError != null) _ErrorText(_formError!),
      ],
    );
  }

  VxHelp _entryHelp() => VxHelp(
    'Tipos de movimiento',
    _isSnapshot
        ? 'Saldo: el total que ves hoy en la app de la institución, con '
              'rendimientos incluidos. Vexa calcula tu rendimiento '
              'comparándolo con lo que depositaste y retiraste.\n\n'
              'Depósito y Retiro: dinero que metes o sacas de la cuenta.'
        : 'Compra y Venta: el total que pagaste o recibiste, sin la comisión, '
              'y la cantidad. Con eso Vexa calcula tu costo promedio y tu '
              'ganancia.\n\n'
              'Rendimiento: dividendos o intereses que recibiste.\n\n'
              'Comisión: cobros sueltos de la plataforma.'
              '${_acct.tracksCash ? '\n\nDepósito y Retiro: efectivo que entra o sale de la cuenta.' : ''}',
  );
}

String _entryShortLabel(InvestmentEntryType t) => switch (t) {
  InvestmentEntryType.income => 'Rendimiento',
  InvestmentEntryType.balanceSnapshot => 'Saldo',
  _ => t.label,
};

IconData _entryIcon(InvestmentEntryType t) => switch (t) {
  InvestmentEntryType.buy => Icons.add_shopping_cart_rounded,
  InvestmentEntryType.sell => Icons.sell_outlined,
  InvestmentEntryType.deposit => Icons.south_rounded,
  InvestmentEntryType.withdrawal => Icons.north_rounded,
  InvestmentEntryType.income => Icons.auto_graph_rounded,
  InvestmentEntryType.fee => Icons.percent_rounded,
  InvestmentEntryType.balanceSnapshot => Icons.account_balance_wallet_outlined,
};

// ── Custom asset ─────────────────────────────────────────────────────────────

class _CustomAssetSheet extends ConsumerStatefulWidget {
  const _CustomAssetSheet();

  @override
  ConsumerState<_CustomAssetSheet> createState() => _CustomAssetSheetState();
}

class _CustomAssetSheetState extends ConsumerState<_CustomAssetSheet> {
  final _symbol = TextEditingController();
  final _name = TextEditingController();
  AssetClass _class = AssetClass.stock;
  AssetVenue _venue = AssetVenue.bmv;
  int _scale = 0;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _symbol.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final asset = Asset(
      id: '$kCustomAssetPrefix${generateId()}',
      symbol: _symbol.text,
      name: _name.text,
      assetClass: _class,
      quantityScale: _scale,
      venue: _venue,
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await ref
        .read(investmentsProvider.notifier)
        .putCustomAsset(asset);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _busy = false;
        _error = err;
      });
      return;
    }
    Haptics.mediumImpact();
    final saved = ref
        .read(investmentsProvider)
        .valueOrNull
        ?.customAssets
        .firstWhere((a) => a.id == asset.id);
    Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    return _SheetScaffold(
      title: 'Nuevo activo',
      help: const VxHelp(
        'Precios manuales',
        'Vexa no tiene una fuente de precios con licencia para la BMV, BIVA '
            'o el SIC. Este activo se valúa con los precios que registres, '
            'marcados como "Manual" y con su fecha.',
      ),
      primaryLabel: 'Guardar activo',
      busy: _busy,
      onPrimary: _save,
      children: [
        VxTypeGrid<AssetClass>(
          options: const [
            VxOption(
              AssetClass.stock,
              'Acción',
              icon: Icons.show_chart_rounded,
            ),
            VxOption(AssetClass.etf, 'ETF', icon: Icons.pie_chart_outline),
            VxOption(
              AssetClass.fund,
              'Fondo',
              icon: Icons.account_balance_outlined,
            ),
          ],
          selected: _class,
          onChanged: (v) => setState(() => _class = v),
        ),
        VxFormSection(
          children: [
            VxFormTextRow(
              fieldKey: const Key('asset-symbol'),
              label: 'Clave (ticker)',
              controller: _symbol,
              textCapitalization: TextCapitalization.characters,
              hint: 'AMXB, VOO *',
            ),
            VxFormTextRow(
              fieldKey: const Key('asset-name'),
              label: 'Nombre',
              controller: _name,
              hint: 'América Móvil B',
            ),
          ],
        ),
        VxMoreOptions(
          summary:
              'Mercado: ${_venue.label} · '
              '${_scale == 0 ? 'títulos enteros' : '$_scale decimales'}',
          children: [
            VxFormSection(
              title: 'Mercado',
              children: [
                _ChoicePills<AssetVenue>(
                  options: [for (final v in AssetVenue.values) (v, v.label)],
                  selected: _venue,
                  onSelected: (v) => setState(() => _venue = v),
                ),
              ],
            ),
            VxFormSection(
              title: 'Decimales de cantidad',
              help: const VxHelp(
                'Decimales de cantidad',
                'Usa 0 para títulos enteros. Algunas casas de bolsa permiten '
                    'comprar fracciones en el SIC; en ese caso elige cuántos '
                    'decimales acepta.',
              ),
              children: [
                _ChoicePills<int>(
                  options: const [
                    (0, '0'),
                    (2, '2'),
                    (4, '4'),
                    (6, '6'),
                    (8, '8'),
                  ],
                  selected: _scale,
                  onSelected: (v) => setState(() => _scale = v),
                ),
              ],
            ),
          ],
        ),
        if (_error != null) _ErrorText(_error!),
      ],
    );
  }
}

// ── Manual price ─────────────────────────────────────────────────────────────

final _manualHistoryProvider = FutureProvider.autoDispose
    .family<List<PriceQuote>, ({String assetId, String currency})>((
      ref,
      k,
    ) async {
      final all = await ref
          .watch(priceStoreProvider)
          .history(k.assetId, k.currency);
      return all
          .where((q) => q.source == kManualPriceSource)
          .toList()
          .reversed
          .take(5)
          .toList();
    });

class _ManualPriceSheet extends ConsumerStatefulWidget {
  const _ManualPriceSheet({required this.asset, required this.currency});
  final Asset asset;
  final String currency;

  @override
  ConsumerState<_ManualPriceSheet> createState() => _ManualPriceSheetState();
}

class _ManualPriceSheetState extends ConsumerState<_ManualPriceSheet> {
  final _price = TextEditingController();
  DateTime _date = DateTime.now();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: now,
    );
    if (d == null || !mounted) return;
    final isToday =
        d.year == now.year && d.month == now.month && d.day == now.day;
    setState(
      () => _date = isToday ? now : DateTime(d.year, d.month, d.day, 12),
    );
  }

  Future<void> _save() async {
    Money price;
    try {
      final v = normalizeDecimalInput(_price.text);
      if (v == null) throw const FormatException();
      price = Money.parse(v, widget.currency);
    } on FormatException {
      setState(
        () => _error =
            'Precio inválido (máx. ${currencyInfo(widget.currency).decimals} decimales)',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await recordManualPrice(
      ref,
      asset: widget.asset,
      price: price,
      asOf: _date,
    );
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _busy = false;
        _error = err;
      });
      return;
    }
    Haptics.mediumImpact();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final history = ref.watch(
      _manualHistoryProvider((
        assetId: widget.asset.id,
        currency: widget.currency,
      )),
    );
    return _SheetScaffold(
      title: 'Precio de ${widget.asset.symbol}',
      subtitle: widget.asset.name,
      help: const VxHelp(
        'Precio manual',
        'Registra el último precio que ves en tu casa de bolsa. Es un precio '
            'que tú registras, no una cotización en vivo: se mostrará con la '
            'etiqueta "Manual" y su fecha.',
      ),
      primaryLabel: 'Guardar precio',
      busy: _busy,
      onPrimary: _save,
      children: [
        VxAmountInput(
          fieldKey: const Key('manual-price'),
          controller: _price,
          currency: _symbolFor(widget.currency),
          label: 'Precio por título (${widget.currency})',
          autofocus: true,
        ),
        if (_error != null) _ErrorText(_error!),
        VxFormSection(
          children: [
            VxSettingsRow(
              icon: Icons.calendar_today_rounded,
              label: 'Fecha del precio',
              value: formatDate(_date),
              onTap: _pickDate,
            ),
          ],
        ),
        history.maybeWhen(
          data: (h) => h.isEmpty
              ? const SizedBox.shrink()
              : VxFormSection(
                  title: 'Valuaciones anteriores',
                  children: [
                    for (final q in h)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                formatDate(q.asOf.toLocal()),
                                style: AppTypography.bodyM.copyWith(
                                  color: c.textSecondary,
                                ),
                              ),
                            ),
                            MoneyText(
                              q.price,
                              style: AppTypography.bodyM.copyWith(
                                color: c.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
          orElse: () => const SizedBox.shrink(),
        ),
      ],
    );
  }
}
