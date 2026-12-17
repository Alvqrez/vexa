import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_curves.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/vexa_colors_ext.dart';
import '../../../core/utils/haptics.dart';
import '../../../shared/design_system/vx_components.dart';
import '../../../shared/widgets/drag_handle.dart';
import '../../home/presentation/providers/home_provider.dart';
import '../../investments/domain/money.dart';
import '../../investments/domain/models/investment_models.dart';
import '../../investments/presentation/providers/investments_providers.dart';
import '../../investments/presentation/widgets/investment_widgets.dart'
    show formatDate, formatDateTime;
import '../../wallet/presentation/providers/wallet_provider.dart';
import '../data/document_picker.dart';
import '../data/import_service.dart';
import '../domain/csv_parser.dart';
import '../domain/import_engine.dart';
import '../domain/import_formats.dart';
import '../domain/import_models.dart';
import '../domain/value_parsers.dart';

/// Overridable in tests.
final documentPickerProvider = Provider<DocumentPicker>(
  (_) => pickTextDocument,
);

enum _Step { start, configure, review, done }

enum _Filter { all, included, problems, skipped }

/// Local CSV import: pick → detect format → map columns → review →
/// confirm → summary (with undo). Nothing leaves the device.
class ImportPage extends ConsumerStatefulWidget {
  const ImportPage({super.key, this.initialTarget, this.initialAccountId});
  final ImportTargetKind? initialTarget;
  final String? initialAccountId;

  @override
  ConsumerState<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends ConsumerState<ImportPage> {
  _Step _step = _Step.start;
  bool _busy = false;
  String? _error;

  String _fileName = '';
  String _sha = '';
  CsvTable? _table;
  List<(ImportFormat, double)> _ranked = const [];
  ImportFormat? _format;
  ColumnMapping _mapping = const ColumnMapping();
  ImportTargetKind _target = ImportTargetKind.cash;
  String? _accountId;
  ImportBatch? _previousSameFile;

  ImportContext _context = const ImportContext();
  ImportPreview? _preview;
  _Filter _filter = _Filter.all;
  String? _incomeCat;
  String? _expenseCat;
  bool _createAssets = true;
  ImportResult? _result;

  @override
  void initState() {
    super.initState();
    _target = widget.initialTarget ?? ImportTargetKind.cash;
    _accountId = widget.initialAccountId;
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  String get _currency {
    if (_target == ImportTargetKind.investment) {
      final a = _investmentAccount;
      if (a != null) return a.currency;
    }
    return ref.read(currencyCodeProvider);
  }

  int get _scale => currencyInfo(_currency).decimals;

  InvestmentAccount? get _investmentAccount {
    final s = ref.read(investmentsProvider).valueOrNull;
    return _accountId == null ? null : s?.account(_accountId!);
  }

  double _display(int minor) {
    var d = minor.toDouble();
    for (var i = 0; i < _scale; i++) {
      d /= 10;
    }
    return d;
  }

  void _fail(String message) {
    Haptics.mediumImpact();
    setState(() {
      _busy = false;
      _error = message;
    });
  }

  // ── Step 1: load ───────────────────────────────────────────────────────────

  Future<void> _pickFile() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final doc = await ref.read(documentPickerProvider)();
      if (!mounted) return;
      if (doc == null) {
        setState(() => _busy = false);
        return;
      }
      await _load(doc.name, doc.bytes);
    } on DocumentPickException catch (e) {
      _fail(e.userMessage);
    }
  }

  Future<void> _paste() async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => const _PasteDialog(),
    );
    if (text == null || text.trim().isEmpty || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    await _load('texto pegado', Uint8List.fromList(utf8.encode(text)));
  }

  Future<void> _load(String name, Uint8List bytes) async {
    try {
      final text = decodeCsvBytes(bytes);
      final table = parseCsv(text);
      if (table.rows.isEmpty) {
        throw const CsvFormatException('El archivo no tiene filas de datos');
      }
      final ranked = rankFormats(table.headers);
      final sha = sha256Of(bytes);
      final previous = await ref
          .read(importServiceProvider)
          .previousImportOf(sha);
      if (!mounted) return;
      final format = ranked.first.$1;
      setState(() {
        _fileName = name;
        _sha = sha;
        _table = table;
        _ranked = ranked;
        _previousSameFile = previous;
        _busy = false;
        _step = _Step.configure;
      });
      _selectFormat(format, keepTarget: widget.initialTarget != null);
    } on CsvFormatException catch (e) {
      _fail(e.userMessage);
    }
  }

  void _selectFormat(ImportFormat f, {bool keepTarget = false}) {
    final target = keepTarget ? _target : f.preferredTarget;
    setState(() {
      _format = f;
      _mapping = f.proposeMapping(_table!);
      if (target != _target) _accountId = null;
      _target = target;
    });
    _ensureAccount();
  }

  void _ensureAccount() {
    if (_target == ImportTargetKind.cash) {
      final accounts = ref.read(accountsProvider);
      if (_accountId == null || !accounts.any((a) => a.id == _accountId)) {
        setState(
          () => _accountId = accounts.isEmpty ? null : accounts.first.id,
        );
      }
    } else {
      final inv =
          (ref.read(investmentsProvider).valueOrNull?.accounts ?? const [])
              .where((a) => !a.archived)
              .toList();
      if (_accountId == null || !inv.any((a) => a.id == _accountId)) {
        setState(() => _accountId = inv.isEmpty ? null : inv.first.id);
      }
    }
  }

  // ── Step 2 → 3 ─────────────────────────────────────────────────────────────

  Future<void> _buildPreview() async {
    final missing = _mapping.missingRequired;
    if (missing != null) return _fail(missing);
    if (_accountId == null) return _fail('Elige la cuenta de destino');
    setState(() {
      _busy = true;
      _error = null;
    });
    final ctx = await ref
        .read(importServiceProvider)
        .contextFor(_target, _accountId!);
    if (!mounted) return;
    final preview = buildPreview(
      table: _table!,
      format: _format!,
      mapping: _mapping,
      target: _target,
      scale: _scale,
      context: ctx,
    );
    final income = ref.read(incomeCategoriesProvider);
    final expense = ref.read(expenseCategoriesProvider);
    setState(() {
      _context = ctx;
      _preview = preview;
      _incomeCat ??= income.isEmpty ? null : income.first.id;
      _expenseCat ??= expense.isEmpty ? null : expense.last.id;
      _filter = _Filter.all;
      _busy = false;
      _step = _Step.review;
    });
  }

  // ── Step 3 → 4 ─────────────────────────────────────────────────────────────

  Future<void> _confirm() async {
    final p = _preview!;
    if (p.includedCount == 0) return _fail('No hay movimientos seleccionados');
    if (_target == ImportTargetKind.cash &&
        (_incomeCat == null || _expenseCat == null)) {
      return _fail('Elige las categorías para ingresos y gastos');
    }
    final accountName = _target == ImportTargetKind.cash
        ? ref.read(accountsProvider).firstWhere((a) => a.id == _accountId).name
        : _investmentAccount?.name ?? '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar importación'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Se crearán ${p.includedCount} movimientos en "$accountName".',
            ),
            const SizedBox(height: AppSpacing.md),
            _kv(
              ctx,
              'Entradas',
              VxAmount(_display(p.inflowMinor), signed: true),
            ),
            _kv(
              ctx,
              'Salidas',
              VxAmount(_display(p.outflowMinor), signed: true),
            ),
            if (_target == ImportTargetKind.cash)
              _kv(
                ctx,
                'Cambio en el saldo',
                VxAmount(_display(p.netMinor), signed: true),
              ),
            const SizedBox(height: AppSpacing.md),
            const Text('Podrás deshacer esta importación desde el historial.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('import-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Importar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final svc = ref.read(importServiceProvider);
    try {
      final ImportResult result;
      if (_target == ImportTargetKind.cash) {
        result = await svc.commitCash(
          preview: p,
          accountId: _accountId!,
          incomeCategoryId: _incomeCat!,
          expenseCategoryId: _expenseCat!,
          fileName: _fileName,
          fileSha256: _sha,
        );
      } else {
        result = await svc.commitInvestment(
          preview: p,
          account: _investmentAccount!,
          fileName: _fileName,
          fileSha256: _sha,
          createMissingAssets: _createAssets,
        );
      }
      if (!mounted) return;
      Haptics.mediumImpact();
      ref.invalidate(importBatchesProvider);
      setState(() {
        _result = result;
        _busy = false;
        _step = _Step.done;
      });
    } catch (e) {
      _fail(
        'No se pudo completar la importación. No se guardó nada en '
        'Cartera; revisa el historial antes de reintentar.',
      );
    }
  }

  Widget _kv(BuildContext context, String k, Widget v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(child: Text(k)),
        v,
      ],
    ),
  );

  Future<void> _undo(ImportBatch batch) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Deshacer importación'),
        content: Text(
          'Se eliminarán los ${batch.importedCount} movimientos creados por '
          '"${batch.fileName}" y se revertirá su efecto en los saldos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            key: const Key('undo-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.negative),
            child: const Text('Deshacer'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final err = await ref.read(importServiceProvider).undo(batch);
    if (!mounted) return;
    ref.invalidate(importBatchesProvider);
    setState(() {
      _busy = false;
      _error = err;
      if (err == null && _step == _Step.done) {
        _result = ImportResult(batch: batch.markUndone());
      }
    });
    if (err == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Importación deshecha')));
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final title = switch (_step) {
      _Step.start => 'Importar movimientos',
      _Step.configure => 'Configurar importación',
      _Step.review => 'Revisar',
      _Step.done => 'Importación terminada',
    };
    return PopScope(
      canPop: _step == _Step.start || _step == _Step.done,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _busy) return;
        setState(() {
          _error = null;
          _step = _step == _Step.review ? _Step.configure : _Step.start;
        });
      },
      child: Scaffold(
        backgroundColor: context.colors.background,
        body: Stack(
          children: [
            const VxPageBackground(),
            SafeArea(
              child: Column(
                children: [
                  VxPageHeader(
                    title: title,
                    onBack: () => Navigator.of(context).maybePop(),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenPadding,
                      0,
                      AppSpacing.screenPadding,
                      AppSpacing.sm,
                    ),
                    child: _StepProgress(current: _step.index),
                  ),
                  Expanded(
                    child: switch (_step) {
                      _Step.start => _buildStart(context),
                      _Step.configure => _buildConfigure(context),
                      _Step.review => _buildReview(context),
                      _Step.done => _buildDone(context),
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorBanner() => _error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          child: VxErrorState(
            key: const Key('import-error'),
            title: 'No se pudo continuar',
            message: _error,
          ),
        );

  // ── Start ──────────────────────────────────────────────────────────────────

  Widget _buildStart(BuildContext context) {
    final c = context.colors;
    final batches = ref.watch(importBatchesProvider);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: [
        _errorBanner(),
        VxSurface(
          elevated: true,
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              VxGlyph(
                Icons.upload_file_rounded,
                color: AppColors.accent,
                size: 52,
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Trae tus movimientos desde un CSV',
                style: AppTypography.headingM.copyWith(color: c.textPrimary),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Revisarás cada fila antes de guardar. Las transferencias entre tus '
                'cuentas no se cuentan como ingreso ni gasto.',
                style: AppTypography.bodyM.copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: AppSpacing.xl),
              _PillButton(
                key: const Key('pick-file'),
                primary: true,
                busy: _busy,
                icon: Icons.upload_file_rounded,
                label: 'Elegir archivo CSV',
                onTap: _busy ? null : _pickFile,
              ),
              const SizedBox(height: AppSpacing.sm),
              _PillButton(
                key: const Key('paste-csv'),
                icon: Icons.content_paste_rounded,
                label: 'Pegar contenido',
                onTap: _busy ? null : _paste,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const VxNote(
          'El archivo se procesa solo en este teléfono: no se sube a ningún '
          'servidor y no se guarda una copia. Vexa conserva las filas '
          'importadas para que puedas rastrear o deshacer cada importación.',
          icon: Icons.lock_outline_rounded,
        ),
        const SizedBox(height: AppSpacing.xxl),
        const VxSectionHeader(title: 'Formatos'),
        VxSurface(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Column(
            children: [
              for (var i = 0; i < kImportFormats.length; i++) ...[
                if (i > 0) Divider(color: c.glassBorder, height: 1),
                _FormatRow(format: kImportFormats[i]),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        const VxSectionHeader(title: 'Historial'),
        batches.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          ),
          error: (e, _) => const VxErrorState(
            title: 'No se pudo leer el historial de importaciones',
          ),
          data: (list) => list.isEmpty
              ? Text(
                  'Aún no has importado archivos.',
                  style: AppTypography.bodyS.copyWith(color: c.textTertiary),
                )
              : VxSurface(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < list.length; i++) ...[
                        if (i > 0) Divider(color: c.glassBorder, height: 1),
                        _BatchRow(
                          batch: list[i],
                          onUndo: _busy || list[i].undone
                              ? null
                              : () => _undo(list[i]),
                        ),
                      ],
                    ],
                  ),
                ),
        ),
        const SizedBox(height: AppSpacing.huge),
      ],
    );
  }

  // ── Configure ──────────────────────────────────────────────────────────────

  Widget _buildConfigure(BuildContext context) {
    final c = context.colors;
    final t = _table!;
    final f = _format!;
    final cashAccounts = ref.watch(accountsProvider);
    final invAccounts =
        (ref.watch(investmentsProvider).valueOrNull?.accounts ??
                const <InvestmentAccount>[])
            .where((a) => !a.archived)
            .toList();
    final headers = t.headers;

    Widget column(
      String label,
      String? value,
      ValueChanged<String?> onChanged, {
      bool required = false,
      Key? key,
    }) => _Labeled(
      label: required ? '$label *' : label,
      child: DropdownButtonFormField<String?>(
        key: key,
        initialValue: value,
        isExpanded: true,
        items: [
          DropdownMenuItem<String?>(
            value: null,
            child: Text(required ? 'Elegir…' : 'No usar'),
          ),
          for (final h in headers)
            DropdownMenuItem(
              value: h,
              child: Text(h, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: f.mappingEditable ? onChanged : null,
      ),
    );

    final sample = _sampleInterpretation();

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            children: [
              _errorBanner(),
              VxSurface(
                child: Row(
                  children: [
                    const Icon(Icons.description_outlined, size: 22),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _fileName,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelL.copyWith(
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${t.rows.length} filas · ${t.headers.length} columnas · '
                            'separador "${t.delimiter == '\t' ? 'tab' : t.delimiter}"'
                            '${t.preamble.isEmpty ? '' : ' · ${t.preamble.length} líneas de encabezado omitidas'}',
                            style: AppTypography.labelS.copyWith(
                              color: c.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_previousSameFile != null) ...[
                const SizedBox(height: AppSpacing.md),
                VxNote(
                  'Este mismo archivo ya se importó el '
                  '${formatDateTime(_previousSameFile!.createdAt)}. Las filas '
                  'ya importadas se marcarán como duplicadas.',
                  icon: Icons.warning_amber_rounded,
                ),
              ],
              if (t.raggedRows > 0) ...[
                const SizedBox(height: AppSpacing.md),
                VxNote(
                  '${t.raggedRows} filas tienen un número de columnas distinto '
                  'al encabezado; revisa la vista previa.',
                  icon: Icons.warning_amber_rounded,
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              _Labeled(
                label: 'Formato',
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final (format, _) in _ranked)
                      ChoiceChip(
                        key: Key('format-${format.id}'),
                        label: Text(format.name),
                        selected: format.id == f.id,
                        onSelected: (_) => _selectFormat(format),
                      ),
                  ],
                ),
              ),
              Text(
                f.summary,
                style: AppTypography.bodyS.copyWith(color: c.textSecondary),
              ),
              if (f.documented) ...[
                const SizedBox(height: AppSpacing.sm),
                const VxNote(
                  'Columnas según la documentación pública de Mercado Pago '
                  '(reporte de dinero liberado). NET_CREDIT suma y NET_DEBIT '
                  'resta al saldo disponible.',
                  icon: Icons.verified_outlined,
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              _Labeled(
                label: 'Destino',
                child: VxSegmented<ImportTargetKind>(
                  segments: const [
                    (ImportTargetKind.cash, 'Cuenta de Cartera'),
                    (ImportTargetKind.investment, 'Inversión'),
                  ],
                  selected: _target,
                  onChanged: (v) {
                    setState(() {
                      _target = v;
                      _accountId = null;
                    });
                    _ensureAccount();
                  },
                ),
              ),
              _Labeled(
                label: 'Cuenta',
                child:
                    (_target == ImportTargetKind.cash
                        ? cashAccounts.isEmpty
                        : invAccounts.isEmpty)
                    ? Text(
                        _target == ImportTargetKind.cash
                            ? 'No tienes cuentas en Cartera.'
                            : 'Crea primero una cuenta de inversión.',
                        style: AppTypography.bodyS.copyWith(
                          color: c.textTertiary,
                        ),
                      )
                    : DropdownButtonFormField<String>(
                        key: const Key('target-account'),
                        initialValue: _accountId,
                        isExpanded: true,
                        items: _target == ImportTargetKind.cash
                            ? [
                                for (final a in cashAccounts)
                                  DropdownMenuItem(
                                    value: a.id,
                                    child: Text(a.name),
                                  ),
                              ]
                            : [
                                for (final a in invAccounts)
                                  DropdownMenuItem(
                                    value: a.id,
                                    child: Text('${a.name} · ${a.currency}'),
                                  ),
                              ],
                        onChanged: (v) => setState(() => _accountId = v),
                      ),
              ),
              const SizedBox(height: AppSpacing.md),
              VxSectionHeader(
                title: 'Columnas',
                subtitle: f.mappingEditable
                    ? 'Revisa qué significa cada columna'
                    : 'Definidas por el formato',
              ),
              column(
                'Fecha',
                _mapping.date,
                (v) => setState(() => _mapping = _mapping.copyWith(date: v)),
                required: true,
                key: const Key('map-date'),
              ),
              column(
                'Descripción',
                _mapping.description,
                (v) => setState(
                  () => _mapping = _mapping.copyWith(description: v),
                ),
              ),
              if (f.mappingEditable)
                _Labeled(
                  label: 'Montos',
                  child: VxSegmented<bool>(
                    segments: const [
                      (true, 'Una columna'),
                      (false, 'Cargo y abono'),
                    ],
                    selected: _mapping.credit == null && _mapping.debit == null,
                    onChanged: (single) => setState(
                      () => _mapping = single
                          ? _mapping.copyWith(
                              amount: _mapping.amount ?? _mapping.credit,
                              credit: null,
                              debit: null,
                            )
                          : _mapping.copyWith(amount: null),
                    ),
                  ),
                ),
              if (_mapping.credit == null && _mapping.debit == null) ...[
                column(
                  'Monto',
                  _mapping.amount,
                  (v) =>
                      setState(() => _mapping = _mapping.copyWith(amount: v)),
                  required: true,
                  key: const Key('map-amount'),
                ),
                if (f.mappingEditable && _mapping.type == null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Positivo = dinero que entra'),
                    subtitle: const Text(
                      'Desactívalo si tu banco muestra los gastos en positivo',
                    ),
                    value: _mapping.positiveIsInflow,
                    onChanged: (v) => setState(
                      () => _mapping = _mapping.copyWith(positiveIsInflow: v),
                    ),
                  ),
              ] else ...[
                column(
                  'Abono (entra)',
                  _mapping.credit,
                  (v) =>
                      setState(() => _mapping = _mapping.copyWith(credit: v)),
                ),
                column(
                  'Cargo (sale)',
                  _mapping.debit,
                  (v) => setState(() => _mapping = _mapping.copyWith(debit: v)),
                ),
              ],
              column(
                'Tipo de movimiento',
                _mapping.type,
                (v) => setState(() => _mapping = _mapping.copyWith(type: v)),
              ),
              column(
                'Referencia / folio',
                _mapping.reference,
                (v) =>
                    setState(() => _mapping = _mapping.copyWith(reference: v)),
              ),
              if (f is GenericBrokerageFormat) ...[
                column(
                  'Emisora',
                  _mapping.symbol,
                  (v) =>
                      setState(() => _mapping = _mapping.copyWith(symbol: v)),
                ),
                column(
                  'Títulos',
                  _mapping.quantity,
                  (v) =>
                      setState(() => _mapping = _mapping.copyWith(quantity: v)),
                ),
                column(
                  'Comisión',
                  _mapping.fee,
                  (v) => setState(() => _mapping = _mapping.copyWith(fee: v)),
                ),
                const VxNote(
                  'En compras y ventas el monto debe ser el importe sin '
                  'comisión; la comisión va en su propia columna.',
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              if (f.mappingEditable) ...[
                _Labeled(
                  label: 'Formato de fecha',
                  child: VxSegmented<DateOrder>(
                    segments: const [
                      (DateOrder.dmy, 'DD/MM/AAAA'),
                      (DateOrder.mdy, 'MM/DD/AAAA'),
                      (DateOrder.ymd, 'AAAA-MM-DD'),
                    ],
                    selected: _mapping.dateOrder,
                    onChanged: (v) => setState(
                      () => _mapping = _mapping.copyWith(dateOrder: v),
                    ),
                  ),
                ),
                _Labeled(
                  label: 'Separador decimal',
                  child: VxSegmented<DecimalStyle>(
                    segments: const [
                      (DecimalStyle.dot, '1,234.56'),
                      (DecimalStyle.comma, '1.234,56'),
                    ],
                    selected: _mapping.decimalStyle,
                    onChanged: (v) => setState(
                      () => _mapping = _mapping.copyWith(decimalStyle: v),
                    ),
                  ),
                ),
              ],
              if (sample.isNotEmpty) ...[
                const VxSectionHeader(title: 'Así se leen las primeras filas'),
                VxSurface(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < sample.length; i++) ...[
                        if (i > 0) Divider(color: c.glassBorder, height: 1),
                        _SampleRow(r: sample[i], display: _display),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
        _BottomBar(
          child: FilledButton(
            key: const Key('to-review'),
            onPressed: _busy ? null : _buildPreview,
            child: const Text('Revisar movimientos'),
          ),
        ),
      ],
    );
  }

  List<RowInterpretation> _sampleInterpretation() {
    final t = _table;
    final f = _format;
    if (t == null || f == null || _mapping.missingRequired != null) {
      return const [];
    }
    return [
      for (var i = 0; i < t.rows.length && i < 3; i++)
        f.interpret(t.rowAsMap(i), _mapping, _scale),
    ];
  }

  // ── Review ─────────────────────────────────────────────────────────────────

  Widget _buildReview(BuildContext context) {
    final c = context.colors;
    final p = _preview!;
    final rows = p.records
        .where(
          (r) => switch (_filter) {
            _Filter.all => true,
            _Filter.included => r.include,
            _Filter.problems =>
              r.hasErrors || r.duplicate != DuplicateStatus.none,
            _Filter.skipped => !r.include,
          },
        )
        .toList();
    final missing = _target == ImportTargetKind.investment
        ? ref.read(importServiceProvider).missingSymbols(p)
        : const <String>{};

    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenPadding,
                  AppSpacing.screenPadding,
                  AppSpacing.screenPadding,
                  0,
                ),
                sliver: SliverList.list(
                  children: [
                    _errorBanner(),
                    VxSurface(
                      key: const Key('review-summary'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${p.includedCount} de ${p.records.length} filas se importarán',
                            style: AppTypography.labelL.copyWith(
                              color: c.textPrimary,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Row(
                            children: [
                              Expanded(
                                child: VxMetric(
                                  label: 'Entradas',
                                  value: VxAmount(
                                    _display(p.inflowMinor),
                                    signed: true,
                                    colorBySign: true,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: VxMetric(
                                  label: 'Salidas',
                                  value: VxAmount(
                                    _display(p.outflowMinor),
                                    signed: true,
                                    colorBySign: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Wrap(
                            spacing: AppSpacing.lg,
                            runSpacing: 4,
                            children: [
                              _Count(
                                'Con errores',
                                p.errorCount,
                                AppColors.negative,
                              ),
                              _Count(
                                'Duplicados',
                                p.duplicateCount,
                                AppColors.warning,
                              ),
                              _Count(
                                'No aplican',
                                p.notImportableCount + p.summaryCount,
                                c.textTertiary,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Toca un tipo para cambiarlo en todas sus filas',
                      style: AppTypography.labelS.copyWith(
                        color: c.textTertiary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (final e in p.kindCounts.entries)
                          ActionChip(
                            key: Key('kind-${e.key.name}'),
                            label: Text('${e.key.label} · ${e.value}'),
                            onPressed: e.key == ImportKind.summary
                                ? null
                                : () => _bulkChange(e.key),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    if (_target == ImportTargetKind.cash) ..._categoryPickers(),
                    if (missing.isNotEmpty)
                      SwitchListTile(
                        key: const Key('create-assets'),
                        contentPadding: EdgeInsets.zero,
                        title: Text('Crear activos: ${missing.join(', ')}'),
                        subtitle: const Text(
                          'Se darán de alta como activos con precio manual',
                        ),
                        value: _createAssets,
                        onChanged: (v) => setState(() => _createAssets = v),
                      ),
                    VxSegmented<_Filter>(
                      segments: const [
                        (_Filter.all, 'Todas'),
                        (_Filter.included, 'A importar'),
                        (_Filter.problems, 'Problemas'),
                        (_Filter.skipped, 'Omitidas'),
                      ],
                      selected: _filter,
                      onChanged: (v) => setState(() => _filter = v),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (rows.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Center(
                          child: Text(
                            'Nada en este filtro',
                            style: AppTypography.bodyS.copyWith(
                              color: c.textTertiary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenPadding,
                ),
                sliver: SliverList.separated(
                  itemCount: rows.length,
                  separatorBuilder: (_, _) =>
                      Divider(color: c.glassBorder, height: 1),
                  itemBuilder: (_, i) => _RecordTile(
                    record: rows[i],
                    target: _target,
                    display: _display,
                    onToggle: (v) => setState(
                      () => _preview = setIncluded(_preview!, rows[i].index, v),
                    ),
                    onTap: () => _openRecord(rows[i]),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),
            ],
          ),
        ),
        _BottomBar(
          child: FilledButton(
            key: const Key('import-run'),
            onPressed: _busy || p.includedCount == 0 ? null : _confirm,
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    p.includedCount == 0
                        ? 'Nada que importar'
                        : 'Importar ${p.includedCount} movimientos',
                  ),
          ),
        ),
      ],
    );
  }

  List<Widget> _categoryPickers() {
    final income = ref.watch(incomeCategoriesProvider);
    final expense = ref.watch(expenseCategoriesProvider);
    return [
      Row(
        children: [
          Expanded(
            child: _Labeled(
              label: 'Categoría de ingresos',
              child: DropdownButtonFormField<String>(
                initialValue: _incomeCat,
                isExpanded: true,
                items: [
                  for (final c in income)
                    DropdownMenuItem(value: c.id, child: Text(c.name)),
                ],
                onChanged: (v) => setState(() => _incomeCat = v),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: _Labeled(
              label: 'Categoría de gastos',
              child: DropdownButtonFormField<String>(
                initialValue: _expenseCat,
                isExpanded: true,
                items: [
                  for (final c in expense)
                    DropdownMenuItem(value: c.id, child: Text(c.name)),
                ],
                onChanged: (v) => setState(() => _expenseCat = v),
              ),
            ),
          ),
        ],
      ),
    ];
  }

  List<ImportKind> get _selectableKinds =>
      ImportKind.values.where((k) => k != ImportKind.summary).toList();

  Future<void> _bulkChange(ImportKind from) async {
    final to = await _pickKind(context, 'Cambiar "${from.label}" por…', from);
    if (to == null || to == from || !mounted) return;
    setState(
      () => _preview = changeAllKinds(_preview!, from, to, context: _context),
    );
  }

  Future<ImportKind?> _pickKind(
    BuildContext context,
    String title,
    ImportKind current,
  ) => showModalBottomSheet<ImportKind>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      builder: (_, scroll) => ListView(
        controller: scroll,
        children: [
          const DragHandle(),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Text(title, style: AppTypography.headingS),
          ),
          for (final k in _selectableKinds)
            ListTile(
              title: Text(k.label),
              subtitle: Text(
                importableAs(k, _target, k.direction ?? 1).reason ??
                    'Se importa',
              ),
              trailing: k == current ? const Icon(Icons.check_rounded) : null,
              onTap: () => Navigator.pop(ctx, k),
            ),
        ],
      ),
    ),
  );

  Future<void> _openRecord(ImportRecord r) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => _RecordSheet(
        record: r,
        display: _display,
        onChangeKind: () async {
          final k = await _pickKind(ctx, 'Tipo de la fila ${r.line}', r.kind);
          if (k == null || !mounted) return;
          setState(
            () =>
                _preview = changeKind(_preview!, r.index, k, context: _context),
          );
          if (ctx.mounted) Navigator.pop(ctx);
        },
      ),
    );
  }

  // ── Done ───────────────────────────────────────────────────────────────────

  Widget _buildDone(BuildContext context) {
    final c = context.colors;
    final b = _result!.batch;
    final rejected = b.records
        .where((r) => r.outcome == RecordOutcome.rejected)
        .toList();
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: [
        _errorBanner(),
        VxGlyph(
          b.undone ? Icons.undo_rounded : Icons.check_circle_rounded,
          color: b.undone ? c.textTertiary : AppColors.positive,
          size: 48,
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          b.undone
              ? 'Importación deshecha'
              : '${b.importedCount} movimientos importados',
          key: const Key('done-title'),
          style: AppTypography.headingM.copyWith(color: c.textPrimary),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          '${b.skippedCount} omitidos · ${b.rejectedCount} rechazados · '
          'archivo "${b.fileName}"',
          style: AppTypography.bodyM.copyWith(color: c.textSecondary),
        ),
        if (_result!.warning != null) ...[
          const SizedBox(height: AppSpacing.md),
          VxNote(_result!.warning!, icon: Icons.warning_amber_rounded),
        ],
        if (rejected.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xl),
          const VxSectionHeader(title: 'Rechazados'),
          VxSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final r in rejected.take(20))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      'Línea ${r.line}: ${r.message ?? ''}',
                      style: AppTypography.bodyS.copyWith(
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                if (rejected.length > 20)
                  Text(
                    '… y ${rejected.length - 20} más',
                    style: AppTypography.labelS.copyWith(color: c.textTertiary),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xxl),
        FilledButton(
          key: const Key('done-close'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Listo'),
        ),
        if (!b.undone && b.importedCount > 0) ...[
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            key: const Key('done-undo'),
            onPressed: _busy ? null : () => _undo(b),
            child: const Text('Deshacer esta importación'),
          ),
        ],
      ],
    );
  }
}

// ── Small widgets ────────────────────────────────────────────────────────────

class _Labeled extends StatelessWidget {
  const _Labeled({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: AppTypography.labelM.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        child,
      ],
    ),
  );
}

/// Numbered steps (Archivo → Ajustes → Revisar) with a filling bar.
class _StepProgress extends StatelessWidget {
  const _StepProgress({required this.current});

  /// 0 start, 1 configure, 2 review, 3 done (all complete).
  final int current;

  static const _labels = ['Archivo', 'Ajustes', 'Revisar'];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dur = AppMotion.enabled
        ? const Duration(milliseconds: 320)
        : Duration.zero;
    return Semantics(
      label: current >= _labels.length
          ? 'Importación completa'
          : 'Paso ${current + 1} de ${_labels.length}: ${_labels[current]}',
      excludeSemantics: true,
      child: Column(
        children: [
          Row(
            children: [
              for (var i = 0; i < _labels.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: Stack(
                      children: [
                        Container(height: 4, color: c.ink(0.10)),
                        AnimatedFractionallySizedBox(
                          duration: dur,
                          curve: AppCurves.spring,
                          widthFactor: i < current
                              ? 1
                              : (i == current ? 0.5 : 0),
                          child: Container(
                            height: 4,
                            color: i < current
                                ? AppColors.positive
                                : AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              for (var i = 0; i < _labels.length; i++)
                Expanded(
                  child: Row(
                    children: [
                      AnimatedContainer(
                        duration: dur,
                        width: 18,
                        height: 18,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < current
                              ? AppColors.positive
                              : (i == current
                                    ? AppColors.accent
                                    : Colors.transparent),
                          border: i > current
                              ? Border.all(color: c.ink(0.25))
                              : null,
                        ),
                        child: i < current
                            ? const Icon(
                                Icons.check_rounded,
                                size: 12,
                                color: Colors.white,
                              )
                            : Text(
                                '${i + 1}',
                                style: AppTypography.labelS.copyWith(
                                  color: i == current
                                      ? Colors.white
                                      : c.textTertiary,
                                  fontWeight: FontWeight.w700,
                                  height: 1,
                                ),
                              ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          _labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelM.copyWith(
                            color: i == current
                                ? c.textPrimary
                                : c.textTertiary,
                            fontWeight: i == current
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Full-width pill: white (primary) or glass.
class _PillButton extends StatelessWidget {
  const _PillButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = context.isDark;
    final fg = primary ? (dark ? Colors.black : Colors.white) : c.textPrimary;
    final content = SizedBox(
      height: 50,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (busy)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: fg),
            )
          else
            Icon(icon, size: 18, color: fg),
          const SizedBox(width: AppSpacing.sm),
          Text(
            label,
            style: AppTypography.labelL.copyWith(
              color: fg,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
    return Opacity(
      opacity: onTap == null && !busy ? 0.5 : 1,
      child: VxPressable(
        onTap: onTap,
        semanticLabel: label,
        child: primary
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: dark ? Colors.white : AppColors.lightTextPrimary,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
                child: content,
              )
            : VxGlass(
                role: VxGlassRole.control,
                radius: AppRadii.pill,
                shadow: false,
                child: content,
              ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.background.withValues(alpha: 0.88),
      border: Border(top: BorderSide(color: context.colors.glassBorder)),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        AppSpacing.md,
        AppSpacing.screenPadding,
        AppSpacing.md,
      ),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

class _Count extends StatelessWidget {
  const _Count(this.label, this.value, this.color);
  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(
        '$label: $value',
        style: AppTypography.labelM.copyWith(
          color: context.colors.textSecondary,
        ),
      ),
    ],
  );
}

class _FormatRow extends StatelessWidget {
  const _FormatRow({required this.format});
  final ImportFormat format;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  format.name,
                  style: AppTypography.labelL.copyWith(color: c.textPrimary),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                format.documented ? 'Documentado' : 'Mapeo manual',
                style: AppTypography.labelS.copyWith(
                  color: format.documented
                      ? AppColors.positive
                      : c.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            format.summary,
            style: AppTypography.bodyS.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _BatchRow extends ConsumerWidget {
  const _BatchRow({required this.batch, required this.onUndo});
  final ImportBatch batch;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final account = batch.target == ImportTargetKind.cash
        ? ref
              .watch(accountsProvider)
              .where((a) => a.id == batch.targetAccountId)
              .map((a) => a.name)
              .firstOrNull
        : ref
              .watch(investmentsProvider)
              .valueOrNull
              ?.account(batch.targetAccountId)
              ?.name;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  batch.fileName,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelL.copyWith(color: c.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatDate(batch.createdAt)} · ${batch.importedCount} importados'
                  '${account == null ? '' : ' · $account'}'
                  '${batch.undone ? ' · deshecha' : ''}',
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelS.copyWith(color: c.textTertiary),
                ),
              ],
            ),
          ),
          if (!batch.undone)
            TextButton(onPressed: onUndo, child: const Text('Deshacer')),
        ],
      ),
    );
  }
}

class _SampleRow extends StatelessWidget {
  const _SampleRow({required this.r, required this.display});
  final RowInterpretation r;
  final double Function(int) display;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.description,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelM.copyWith(color: c.textPrimary),
                ),
                Text(
                  '${r.date == null ? 'Fecha inválida' : formatDate(r.date!)} · ${r.kind.label}',
                  style: AppTypography.labelS.copyWith(color: c.textTertiary),
                ),
              ],
            ),
          ),
          r.amountMinor == null
              ? Text(
                  '—',
                  style: AppTypography.labelM.copyWith(color: c.textTertiary),
                )
              : VxAmount(
                  display(r.amountMinor!),
                  signed: true,
                  colorBySign: true,
                ),
        ],
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({
    required this.record,
    required this.target,
    required this.display,
    required this.onToggle,
    required this.onTap,
  });

  final ImportRecord record;
  final ImportTargetKind target;
  final double Function(int) display;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = record;
    final issue = r.issues.isEmpty ? null : r.issues.first;
    final dupLabel = switch (r.duplicate) {
      DuplicateStatus.none => null,
      DuplicateStatus.inFile => 'Repetida en el archivo',
      DuplicateStatus.previousImport => 'Ya importada',
      DuplicateStatus.possibleExisting => 'Posible duplicado',
    };
    return InkWell(
      key: Key('record-${r.line}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              key: Key('include-${r.line}'),
              value: r.include,
              onChanged: canInclude(r, target)
                  ? (v) => onToggle(v ?? false)
                  : null,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          r.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelL.copyWith(
                            color: r.include ? c.textPrimary : c.textTertiary,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      r.amountMinor == null
                          ? Text(
                              '—',
                              style: AppTypography.labelM.copyWith(
                                color: c.textTertiary,
                              ),
                            )
                          : VxAmount(
                              display(r.amountMinor!),
                              signed: true,
                              colorBySign: r.include,
                              style: AppTypography.amountS,
                            ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${r.date == null ? 'Sin fecha' : formatDate(r.date!)} · '
                    '${r.kind.label}${r.kindGuessed ? ' (estimado)' : ''} · línea ${r.line}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelS.copyWith(color: c.textTertiary),
                  ),
                  if (dupLabel != null || issue != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      dupLabel ?? issue!.message.replaceFirst('· ', ''),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelS.copyWith(
                        color: (issue?.isError ?? false)
                            ? AppColors.negative
                            : AppColors.warning,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecordSheet extends StatelessWidget {
  const _RecordSheet({
    required this.record,
    required this.display,
    required this.onChangeKind,
  });

  final ImportRecord record;
  final double Function(int) display;
  final VoidCallback onChangeKind;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = record;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      builder: (_, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.xl,
        ),
        children: [
          const DragHandle(),
          const SizedBox(height: AppSpacing.md),
          Text(
            r.description,
            style: AppTypography.headingS.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${r.kind.label} · línea ${r.line}',
                  style: AppTypography.bodyS.copyWith(color: c.textSecondary),
                ),
              ),
              if (r.amountMinor != null)
                VxAmount(
                  display(r.amountMinor!),
                  signed: true,
                  colorBySign: true,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (r.kind != ImportKind.summary)
            OutlinedButton.icon(
              key: const Key('change-kind'),
              onPressed: onChangeKind,
              icon: const Icon(Icons.swap_horiz_rounded, size: 18),
              label: const Text('Cambiar tipo'),
            ),
          if (r.issues.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            for (final i in r.issues)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  i.message.replaceFirst('· ', ''),
                  style: AppTypography.bodyS.copyWith(
                    color: i.isError ? AppColors.negative : AppColors.warning,
                  ),
                ),
              ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Fila original',
            style: AppTypography.labelM.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: AppSpacing.sm),
          VxSurface(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              children: [
                for (final e in r.raw.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 120,
                          child: Text(
                            e.key,
                            style: AppTypography.labelS.copyWith(
                              color: c.textTertiary,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            e.value.isEmpty ? '—' : e.value,
                            style: AppTypography.monoS.copyWith(
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Owns its controller so it is disposed only after the route is gone
/// (disposing it right after `showDialog` returns crashes the exit
/// animation).
class _PasteDialog extends StatefulWidget {
  const _PasteDialog();

  @override
  State<_PasteDialog> createState() => _PasteDialogState();
}

class _PasteDialogState extends State<_PasteDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Pegar CSV'),
    content: SizedBox(
      width: double.maxFinite,
      child: TextField(
        key: const Key('paste-field'),
        controller: _controller,
        maxLines: 10,
        minLines: 6,
        decoration: const InputDecoration(
          hintText: 'Fecha,Concepto,Monto\n01/03/2026,Café,-45.50',
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        key: const Key('paste-confirm'),
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text('Continuar'),
      ),
    ],
  );
}
