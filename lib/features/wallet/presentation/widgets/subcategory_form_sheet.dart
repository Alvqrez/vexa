import 'package:flutter/material.dart';
import 'package:vexa_finance/shared/design_system/vx_dialogs.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/icons/vexa_icons.dart';
import '../../../../core/utils/id_gen.dart';
import '../../../../shared/widgets/icon_picker_sheet.dart';
import '../../domain/models/subcategory.dart';
import '../../domain/models/wallet_category.dart';
import '../providers/subcategories_provider.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/design_system/vx_forms.dart';

final _kSubColorOptions = [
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
];

/// Formulario para crear o editar una subcategoría.
/// Devuelve la [Subcategory] guardada vía `Navigator.pop` para que los flujos
/// de transacción puedan seleccionarla inmediatamente.
class SubcategoryFormSheet extends ConsumerStatefulWidget {
  const SubcategoryFormSheet({
    super.key,
    required this.category,
    this.existing,
    this.initialName,
  });

  final WalletCategory category;
  final Subcategory? existing;

  /// Pre-rellena el nombre (creación rápida desde el flujo de transacción).
  final String? initialName;

  /// Abre el formulario y devuelve la subcategoría creada/actualizada.
  static Future<Subcategory?> show(
    BuildContext context, {
    required WalletCategory category,
    Subcategory? existing,
    String? initialName,
  }) {
    return showModalBottomSheet<Subcategory>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (_) => SubcategoryFormSheet(
        category: category,
        existing: existing,
        initialName: initialName,
      ),
    );
  }

  @override
  ConsumerState<SubcategoryFormSheet> createState() =>
      _SubcategoryFormSheetState();
}

class _SubcategoryFormSheetState extends ConsumerState<SubcategoryFormSheet> {
  late final TextEditingController _nameCtrl;
  late IconData _icon;
  Color? _color; // null → hereda el color de la categoría
  bool _iconPickedManually = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(
      text: widget.existing?.name ?? widget.initialName ?? '',
    );
    _icon =
        widget.existing?.icon ??
        suggestIconFor(widget.initialName ?? '') ??
        widget.category.icon;
    _color = widget.existing?.color;
    _iconPickedManually = widget.existing != null;
    _nameCtrl.addListener(_maybeSuggestIcon);
  }

  void _maybeSuggestIcon() {
    if (_iconPickedManually) {
      setState(() {});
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

  Color get _effectiveColor => _color ?? widget.category.color;

  Future<void> _showIconPicker() async {
    final picked = await IconPickerSheet.show(
      context,
      selected: _icon,
      color: _effectiveColor,
    );
    if (picked != null && mounted) {
      setState(() {
        _icon = picked;
        _iconPickedManually = true;
      });
    }
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      Haptics.heavyImpact();
      await showVxCannot(
        context,
        title: 'Falta el nombre',
        message: 'Escribe un nombre para la subcategoría.',
      );
      return;
    }
    final notifier = ref.read(subcategoriesProvider.notifier);
    final navigator = Navigator.of(context);

    Subcategory saved;
    if (widget.existing != null) {
      saved = widget.existing!.copyWith(
        name: name,
        icon: _icon,
        color: _color,
        clearColor: _color == null,
      );
      await notifier.update(saved);
    } else {
      final sortOrder = ref
          .read(subcategoriesByCategoryProvider(widget.category.id))
          .length;
      saved = Subcategory(
        id: generateId(),
        categoryId: widget.category.id,
        name: name,
        icon: _icon,
        color: _color,
        sortOrder: sortOrder,
        createdAt: DateTime.now(),
      );
      await notifier.add(saved);
    }
    Haptics.mediumImpact();
    if (mounted) navigator.pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isEdit = widget.existing != null;
    final cat = widget.category;
    final own = _color;
    final colors = [
      if (own != null &&
          !_kSubColorOptions.any((x) => x.toARGB32() == own.toARGB32()))
        own,
      ..._kSubColorOptions,
    ];

    return VxFormSheet(
      title: isEdit ? 'Editar subcategoría' : 'Nueva subcategoría',
      subtitle: cat.name,
      primaryLabel: isEdit ? 'Guardar cambios' : 'Crear subcategoría',
      onPrimary: _submit,
      children: [
        Center(
          child: VxPressable(
            semanticLabel: 'Cambiar ícono',
            onTap: _showIconPicker,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                VxGlyph(_icon, color: _effectiveColor, size: 72),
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
          _nameCtrl.text.isEmpty ? 'Subcategoría' : _nameCtrl.text,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.headingM.copyWith(color: c.textPrimary),
        ),
        VxFormSection(
          children: [
            VxFormTextRow(
              label: 'Nombre',
              controller: _nameCtrl,
              hint: 'ej. Café, Gasolina, Cine…',
              autofocus: !isEdit,
            ),
          ],
        ),
        VxFormSection(
          title: 'Color',
          children: [
            VxSettingsRow(
              icon: Icons.auto_awesome_rounded,
              color: cat.color,
              label: 'Igual que ${cat.name}',
              trailing: _color == null
                  ? Icon(
                      Icons.check_rounded,
                      size: 20,
                      color: AppColors.accent,
                    )
                  : const SizedBox(width: 20),
              onTap: () => setState(() => _color = null),
            ),
            VxColorChoices(
              colors: colors,
              selected: _color ?? const Color(0x00000000),
              onChanged: (col) => setState(() => _color = col),
            ),
          ],
        ),
      ],
    );
  }
}
