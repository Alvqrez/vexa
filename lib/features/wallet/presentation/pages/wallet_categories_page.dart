import 'package:vexa_finance/shared/design_system/vx_components.dart';
import '../../../../shared/design_system/vx_forms.dart';
import 'package:flutter/material.dart';
import 'package:vexa_finance/core/providers/settings_provider.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_curves.dart';
import '../../../../shared/widgets/success_creation_overlay.dart';
import '../../../../shared/widgets/icon_picker_sheet.dart';
import '../../../../core/icons/vexa_icons.dart';
import '../../domain/models/wallet_category.dart';
import '../../domain/models/subcategory.dart';
import '../providers/wallet_provider.dart';
import '../providers/subcategories_provider.dart';
import '../widgets/subcategory_form_sheet.dart';
import '../../../../shared/widgets/drag_handle.dart';
import '../../../../core/utils/id_gen.dart';

final _kColorOptions = [
  AppColors.catFood,
  AppColors.catTransport,
  AppColors.catShopping,
  AppColors.catEntertainment,
  AppColors.catHealth,
  AppColors.emerald,
  AppColors.petroleum,
  AppColors.negative,
  AppColors.warning,
  Color(0xFFE91E63),
  Color(0xFF00897B),
  Color(0xFF8D6E63),
  AppColors.catOther,
];

class WalletCategoriesPage extends ConsumerStatefulWidget {
  const WalletCategoriesPage({super.key});

  @override
  ConsumerState<WalletCategoriesPage> createState() =>
      _WalletCategoriesPageState();
}

class _WalletCategoriesPageState extends ConsumerState<WalletCategoriesPage>
    with TickerProviderStateMixin {
  late AnimationController _stagger;
  WalletCategoryType _type = WalletCategoryType.expense;
  bool _ordering = false;
  late final List<CurvedAnimation> _fadeAnims;
  late final List<CurvedAnimation> _slideParents;
  late final List<Animation<Offset>> _slideAnims;

  @override
  void initState() {
    super.initState();
    _stagger = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..revealForward();

    _fadeAnims = List.generate(3, (i) {
      final start = (i / 3 * 0.5).clamp(0.0, 1.0);
      final end = (start + 0.5).clamp(0.0, 1.0);
      return CurvedAnimation(
        parent: _stagger,
        curve: Interval(start, end, curve: AppCurves.gentle),
      );
    });
    _slideParents = List.generate(3, (i) {
      final start = (i / 3 * 0.5).clamp(0.0, 1.0);
      final end = (start + 0.5).clamp(0.0, 1.0);
      return CurvedAnimation(
        parent: _stagger,
        curve: Interval(start, end, curve: AppCurves.spring),
      );
    });
    _slideAnims = List.generate(
      3,
      (i) => Tween<Offset>(
        begin: const Offset(0, 0.08),
        end: Offset.zero,
      ).animate(_slideParents[i]),
    );
  }

  @override
  void dispose() {
    _stagger.dispose();
    for (final a in _fadeAnims) {
      a.dispose();
    }
    for (final a in _slideParents) {
      a.dispose();
    }
    super.dispose();
  }

  Widget _reveal(int i, Widget child) {
    return FadeTransition(
      opacity: _fadeAnims[i],
      child: SlideTransition(position: _slideAnims[i], child: child),
    );
  }

  void _showAddSheet(WalletCategoryType type) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CategoryFormSheet(
        type: type,
        onSave: (cat) async {
          await ref.read(walletCategoriesProvider.notifier).add(cat);
          if (mounted) {
            SuccessCreationOverlay.show(
              context,
              title: 'Categoría creada',
              subtitle: cat.name,
              icon: Icons.check_circle_rounded,
            );
            Navigator.pop(context);
          }
        },
      ),
    );
  }

  void _showEditSheet(WalletCategory category) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CategoryFormSheet(
        type: category.type,
        existing: category,
        onSave: (cat) async =>
            await ref.read(walletCategoriesProvider.notifier).update(cat),
      ),
    );
  }

  void _confirmDelete(WalletCategory cat) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: context.colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        ),
        title: Text(
          'Eliminar categoría',
          style: AppTypography.headingS.copyWith(
            color: context.colors.textPrimary,
          ),
        ),
        content: Text(
          '¿Eliminar "${cat.name}"? Sus subcategorías también se eliminarán.',
          style: AppTypography.bodyM.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancelar',
              style: AppTypography.labelM.copyWith(
                color: context.colors.textTertiary,
              ),
            ),
          ),
          TextButton(
            onPressed: () async {
              await ref.read(walletCategoriesProvider.notifier).delete(cat.id);
              if (mounted) {
                Navigator.pop(context);
              }
            },
            child: Text(
              'Eliminar',
              style: AppTypography.labelM.copyWith(color: AppColors.negative),
            ),
          ),
        ],
      ),
    );
  }

  void _openCategory(WalletCategory cat) {
    Haptics.selectionClick();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (_) => _CategorySheet(
        categoryId: cat.id,
        onEdit: _showEditSheet,
        onDelete: _confirmDelete,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          _CatBg(),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _reveal(
                  0,
                  VxPageHeader(
                    title: 'Categorías',
                    trailing: VxCircleButton(
                      icon: _ordering
                          ? Icons.check_rounded
                          : Icons.swap_vert_rounded,
                      label: _ordering ? 'Listo' : 'Ordenar',
                      onTap: () {
                        Haptics.selectionClick();
                        setState(() => _ordering = !_ordering);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenPadding,
                  ),
                  child: _reveal(
                    1,
                    VxSegmented<WalletCategoryType>(
                      segments: const [
                        (WalletCategoryType.expense, 'Gastos'),
                        (WalletCategoryType.income, 'Ingresos'),
                      ],
                      selected: _type,
                      onChanged: (t) => setState(() => _type = t),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Expanded(
                  child: _reveal(
                    2,
                    AnimatedSwitcher(
                      duration: AppMotion.enabled
                          ? const Duration(milliseconds: 220)
                          : Duration.zero,
                      child: _ordering
                          ? _CategoryOrderList(
                              key: ValueKey('order-${_type.name}'),
                              type: _type,
                            )
                          : _CategoryGrid(
                              key: ValueKey('grid-${_type.name}'),
                              type: _type,
                              onOpen: _openCategory,
                              onAdd: () => _showAddSheet(_type),
                            ),
                    ),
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

// ── Background ────────────────────────────────────────────────────────────────

class _CatBg extends StatelessWidget {
  const _CatBg();

  @override
  Widget build(BuildContext context) => const VxPageBackground();
}

// ── Grid ──────────────────────────────────────────────────────────────────────

class _CategoryGrid extends ConsumerWidget {
  const _CategoryGrid({
    super.key,
    required this.type,
    required this.onOpen,
    required this.onAdd,
  });
  final WalletCategoryType type;
  final ValueChanged<WalletCategory> onOpen;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = type == WalletCategoryType.expense
        ? ref.watch(expenseCategoriesProvider)
        : ref.watch(incomeCategoriesProvider);
    final subs = ref.watch(subcategoriesProvider);
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        AppSpacing.sm,
        AppSpacing.screenPadding,
        AppSpacing.xxxl,
      ),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: AppSpacing.lg,
        crossAxisSpacing: AppSpacing.sm,
        childAspectRatio: 0.92,
      ),
      itemCount: cats.length + 1,
      itemBuilder: (context, i) {
        if (i == cats.length) {
          return _GridCell(
            icon: Icons.add_rounded,
            color: AppColors.accent,
            label: 'Nueva',
            caption: 'categoría',
            onTap: onAdd,
          );
        }
        final cat = cats[i];
        final n = subs.where((s) => s.categoryId == cat.id).length;
        return _GridCell(
          icon: cat.icon,
          color: cat.color,
          label: cat.name,
          caption: n == 0
              ? 'Sin subcategorías'
              : '$n subcategoría${n == 1 ? '' : 's'}',
          onTap: () => onOpen(cat),
        );
      },
    );
  }
}

class _GridCell extends StatelessWidget {
  const _GridCell({
    required this.icon,
    required this.color,
    required this.label,
    required this.caption,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final String label;
  final String caption;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxPressable(
      onTap: onTap,
      scale: 0.93,
      semanticLabel: label,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          VxGlyph(icon, color: color, size: 62),
          const SizedBox(height: AppSpacing.sm),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTypography.labelL.copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTypography.labelS.copyWith(color: c.textTertiary),
          ),
        ],
      ),
    );
  }
}

// ── Order mode ────────────────────────────────────────────────────────────────

/// Drag to reorder (the grid's "Ordenar" mode).
class _CategoryOrderList extends ConsumerWidget {
  const _CategoryOrderList({super.key, required this.type});
  final WalletCategoryType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final cats = type == WalletCategoryType.expense
        ? ref.watch(expenseCategoriesProvider)
        : ref.watch(incomeCategoriesProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        0,
        AppSpacing.screenPadding,
        AppSpacing.xxxl,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.lg,
            bottom: AppSpacing.sm,
          ),
          child: Text(
            'Arrastra para cambiar el orden',
            style: AppTypography.labelM.copyWith(color: c.textTertiary),
          ),
        ),
        VxGlass(
          child: ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: (oldIndex, newIndex) {
              Haptics.mediumImpact();
              ref
                  .read(walletCategoriesProvider.notifier)
                  .reorder(oldIndex, newIndex, type);
            },
            itemCount: cats.length,
            itemBuilder: (context, i) {
              final cat = cats[i];
              return Column(
                key: ValueKey(cat.id),
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (i > 0)
                    const VxRowDivider(
                      indent: AppSpacing.lg + 32 + AppSpacing.md,
                    ),
                  ReorderableDragStartListener(
                    index: i,
                    child: VxSettingsRow(
                      icon: cat.icon,
                      color: cat.color,
                      label: cat.name,
                      trailing: Icon(
                        Icons.drag_indicator_rounded,
                        color: c.textTertiary,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

// ── Category sheet (details + subcategories) ──────────────────────────────────

class _CategorySheet extends ConsumerStatefulWidget {
  const _CategorySheet({
    required this.categoryId,
    required this.onEdit,
    required this.onDelete,
  });
  final String categoryId;
  final ValueChanged<WalletCategory> onEdit;
  final ValueChanged<WalletCategory> onDelete;

  @override
  ConsumerState<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends ConsumerState<_CategorySheet> {
  void _showAddSubcategory(WalletCategory category) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SubcategoryFormSheet(category: category),
    );
  }

  void _showEditSubcategory(WalletCategory category, Subcategory sub) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SubcategoryFormSheet(category: category, existing: sub),
    );
  }

  void _confirmDeleteSubcategory(Subcategory sub) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: dialogCtx.colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        ),
        title: Text(
          'Eliminar subcategoría',
          style: AppTypography.headingS.copyWith(
            color: dialogCtx.colors.textPrimary,
          ),
        ),
        content: Text(
          '¿Eliminar "${sub.name}"? Las transacciones existentes conservarán su categoría.',
          style: AppTypography.bodyM.copyWith(
            color: dialogCtx.colors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(
              'Cancelar',
              style: AppTypography.labelM.copyWith(
                color: dialogCtx.colors.textTertiary,
              ),
            ),
          ),
          TextButton(
            onPressed: () async {
              await ref.read(subcategoriesProvider.notifier).delete(sub.id);
              if (dialogCtx.mounted) Navigator.pop(dialogCtx);
            },
            child: Text(
              'Eliminar',
              style: AppTypography.labelM.copyWith(color: AppColors.negative),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final category = ref
        .watch(walletCategoriesProvider)
        .where((x) => x.id == widget.categoryId)
        .firstOrNull;
    if (category == null) return const SizedBox.shrink();
    final subs = ref.watch(subcategoriesByCategoryProvider(category.id));
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: VxSheetSurface(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: DragHandle()),
                const SizedBox(height: AppSpacing.lg),
                Center(
                  child: VxGlyph(
                    category.icon,
                    color: category.color,
                    size: 72,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  category.name,
                  textAlign: TextAlign.center,
                  style: AppTypography.headingM.copyWith(color: c.textPrimary),
                ),
                Text(
                  category.type.label,
                  textAlign: TextAlign.center,
                  style: AppTypography.labelM.copyWith(color: c.textTertiary),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: _SheetAction(
                        icon: Icons.edit_rounded,
                        label: 'Editar',
                        color: c.textPrimary,
                        onTap: () {
                          Navigator.pop(context);
                          widget.onEdit(category);
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: _SheetAction(
                        icon: Icons.delete_outline_rounded,
                        label: 'Eliminar',
                        color: AppColors.negative,
                        onTap: () {
                          Navigator.pop(context);
                          widget.onDelete(category);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                Padding(
                  padding: const EdgeInsets.only(
                    left: AppSpacing.lg,
                    bottom: AppSpacing.sm,
                  ),
                  child: Text(
                    'Subcategorías',
                    style: AppTypography.labelM.copyWith(
                      color: c.textTertiary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                VxGlass(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  child: Column(
                    children: [
                      if (subs.isNotEmpty)
                        ReorderableListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          buildDefaultDragHandles: false,
                          onReorderItem: (oldIndex, newIndex) {
                            Haptics.mediumImpact();
                            ref
                                .read(subcategoriesProvider.notifier)
                                .reorder(category.id, oldIndex, newIndex);
                          },
                          itemCount: subs.length,
                          itemBuilder: (context, i) {
                            final sub = subs[i];
                            return _SubcategoryRow(
                              key: ValueKey(sub.id),
                              index: i,
                              subcategory: sub,
                              parentColor: category.color,
                              onEdit: () => _showEditSubcategory(category, sub),
                              onDelete: () => _confirmDeleteSubcategory(sub),
                            );
                          },
                        ),
                      _AddSubcategoryButton(
                        color: category.color,
                        onTap: () => _showAddSubcategory(category),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetAction extends StatelessWidget {
  const _SheetAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return VxPressable(
      onTap: () {
        Haptics.selectionClick();
        onTap();
      },
      scale: 0.96,
      semanticLabel: label,
      child: VxGlass(
        role: VxGlassRole.control,
        radius: AppRadii.pill,
        shadow: false,
        child: SizedBox(
          height: 46,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: AppSpacing.sm),
              Text(
                label,
                style: AppTypography.labelL.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Subcategory row ───────────────────────────────────────────────────────────

class _SubcategoryRow extends StatelessWidget {
  const _SubcategoryRow({
    super.key,
    required this.index,
    required this.subcategory,
    required this.parentColor,
    required this.onEdit,
    required this.onDelete,
  });

  final int index;
  final Subcategory subcategory;
  final Color parentColor;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final color = subcategory.effectiveColor(parentColor);
    return GestureDetector(
      onTap: () {
        Haptics.selectionClick();
        onEdit();
      },
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            const SizedBox(width: AppSpacing.sm),
            VxGlyph(subcategory.icon, color: color, size: 32),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                subcategory.name,
                style: AppTypography.labelM.copyWith(
                  color: context.colors.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            GestureDetector(
              onTap: () {
                Haptics.selectionClick();
                onDelete();
              },
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  Icons.delete_outline_rounded,
                  size: 15,
                  color: context.colors.textTertiary,
                ),
              ),
            ),
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  Icons.drag_indicator_rounded,
                  size: 16,
                  color: context.colors.textTertiary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Add subcategory button ────────────────────────────────────────────────────

class _AddSubcategoryButton extends StatelessWidget {
  const _AddSubcategoryButton({required this.color, required this.onTap});
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Haptics.selectionClick();
        onTap();
      },
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            const SizedBox(width: AppSpacing.sm),
            VxGlyph(Icons.add_rounded, color: color, size: 32),
            const SizedBox(width: AppSpacing.md),
            Text(
              'Nueva subcategoría',
              style: AppTypography.labelM.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Category form sheet ───────────────────────────────────────────────────────

class _CategoryFormSheet extends ConsumerStatefulWidget {
  const _CategoryFormSheet({
    required this.type,
    required this.onSave,
    this.existing,
  });
  final WalletCategoryType type;
  final WalletCategory? existing;
  final ValueChanged<WalletCategory> onSave;

  @override
  ConsumerState<_CategoryFormSheet> createState() => _CategoryFormSheetState();
}

class _CategoryFormSheetState extends ConsumerState<_CategoryFormSheet> {
  late final TextEditingController _nameCtrl;
  late IconData _icon;
  late Color _color;
  late WalletCategoryType _type;

  /// true cuando el usuario eligió un icono manualmente; desactiva sugerencias.
  bool _iconPickedManually = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _icon = widget.existing?.icon ?? Icons.category_rounded;
    _color = widget.existing?.color ?? _kColorOptions.first;
    _type = widget.existing?.type ?? widget.type;
    _iconPickedManually = widget.existing != null;
    _nameCtrl.addListener(_maybeSuggestIcon);
  }

  /// Sugerencia automática de icono mientras se escribe el nombre.
  void _maybeSuggestIcon() {
    if (_iconPickedManually) {
      setState(() {}); // refresca la vista previa con el nuevo nombre
      return;
    }
    final suggestion = suggestIconFor(_nameCtrl.text);
    setState(() {
      if (suggestion != null) _icon = suggestion;
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      Haptics.heavyImpact();
      return;
    }
    final cats = ref.read(walletCategoriesProvider);
    final sortOrder =
        widget.existing?.sortOrder ?? cats.where((c) => c.type == _type).length;

    widget.onSave(
      WalletCategory(
        id: widget.existing?.id ?? generateId(),
        name: name,
        color: _color,
        icon: _icon,
        type: _type,
        sortOrder: sortOrder,
        isDefault: widget.existing?.isDefault ?? false,
      ),
    );
    Haptics.mediumImpact();
    Navigator.pop(context);
  }

  Future<void> _showIconPicker() async {
    final picked = await IconPickerSheet.show(
      context,
      selected: _icon,
      color: _color,
    );
    if (picked != null && mounted) {
      setState(() {
        _icon = picked;
        _iconPickedManually = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isEdit = widget.existing != null;
    final colors = [
      if (!_kColorOptions.any((x) => x.toARGB32() == _color.toARGB32())) _color,
      ..._kColorOptions,
    ];

    return VxFormSheet(
      title: isEdit ? 'Editar categoría' : 'Nueva categoría',
      primaryLabel: isEdit ? 'Guardar cambios' : 'Crear categoría',
      onPrimary: _submit,
      children: [
        Center(
          child: VxPressable(
            semanticLabel: 'Cambiar ícono',
            onTap: _showIconPicker,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                VxGlyph(_icon, color: _color, size: 76),
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: VxGlass(
                    role: VxGlassRole.control,
                    shape: BoxShape.circle,
                    shadow: false,
                    child: SizedBox.square(
                      dimension: 28,
                      child: Icon(
                        Icons.edit_rounded,
                        size: 14,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          _nameCtrl.text.isEmpty ? 'Categoría' : _nameCtrl.text,
          textAlign: TextAlign.center,
          style: AppTypography.headingM.copyWith(color: c.textPrimary),
        ),
        Text(
          _type.label,
          textAlign: TextAlign.center,
          style: AppTypography.labelM.copyWith(
            color: _type == WalletCategoryType.expense
                ? AppColors.negative
                : AppColors.positive,
          ),
        ),
        VxFormSection(
          children: [
            VxFormTextRow(
              label: 'Nombre',
              controller: _nameCtrl,
              hint: 'ej. Gimnasio, Suscripciones…',
              autofocus: true,
            ),
          ],
        ),
        VxFormSection(
          title: 'Tipo',
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: VxSegmented<WalletCategoryType>(
                segments: [
                  for (final t in WalletCategoryType.values) (t, t.label),
                ],
                selected: _type,
                onChanged: (t) => setState(() => _type = t),
              ),
            ),
          ],
        ),
        VxFormSection(
          title: 'Color',
          children: [
            VxColorChoices(
              colors: colors,
              selected: _color,
              onChanged: (col) => setState(() => _color = col),
            ),
          ],
        ),
      ],
    );
  }
}

// ── Form shared widgets ───────────────────────────────────────────────────────
