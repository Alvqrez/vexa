import 'package:flutter/material.dart';

enum HomeSection {
  balanceCard,
  accounts,
  summaryCards,
  budgets,
  balanceChart,
  projection,
  insights,
  tip,
  categories,
  transactions,
  upcoming,
}

extension HomeSectionX on HomeSection {
  String get label => switch (this) {
    HomeSection.balanceCard => 'Balance total',
    HomeSection.accounts => 'Mis cuentas',
    HomeSection.summaryCards => 'Ingresos / Gastos',
    HomeSection.budgets => 'Presupuestos',
    HomeSection.balanceChart => 'Gráfica de balance',
    HomeSection.projection => 'Proyección financiera',
    HomeSection.insights => 'Para ti',
    HomeSection.tip => 'Consejo del día',
    HomeSection.categories => 'Categorías',
    HomeSection.transactions => 'Actividad reciente',
    HomeSection.upcoming => 'Próximos 7 días',
  };

  IconData get icon => switch (this) {
    HomeSection.balanceCard => Icons.account_balance_wallet_rounded,
    HomeSection.accounts => Icons.credit_card_rounded,
    HomeSection.summaryCards => Icons.swap_vert_rounded,
    HomeSection.budgets => Icons.pie_chart_rounded,
    HomeSection.balanceChart => Icons.show_chart_rounded,
    HomeSection.projection => Icons.trending_up_rounded,
    HomeSection.insights => Icons.lightbulb_outline_rounded,
    HomeSection.tip => Icons.school_rounded,
    HomeSection.categories => Icons.grid_view_rounded,
    HomeSection.transactions => Icons.list_alt_rounded,
    HomeSection.upcoming => Icons.event_note_rounded,
  };
}

class HomeSectionEntry {
  const HomeSectionEntry({required this.section, required this.visible});

  final HomeSection section;
  final bool visible;

  HomeSectionEntry copyWith({bool? visible}) =>
      HomeSectionEntry(section: section, visible: visible ?? this.visible);

  Map<String, dynamic> toJson() => {
    'section': section.name,
    'visible': visible,
  };

  factory HomeSectionEntry.fromJson(Map<String, dynamic> json) {
    final section = HomeSection.values.firstWhere(
      (s) => s.name == json['section'],
      orElse: () => HomeSection.transactions,
    );
    return HomeSectionEntry(
      section: section,
      visible: json['visible'] as bool? ?? true,
    );
  }
}

class HomeConfig {
  const HomeConfig({required this.sections});

  final List<HomeSectionEntry> sections;

  /// Stored-config version. 2: the tip joined the "Para ti" carousel and
  /// "Mis cuentas" left Inicio (the Cuentas tab covers it). 3: budgets left
  /// Inicio (they live in Plan).
  static const int version = 3;

  // Order follows the liquid-glass Inicio: hero, month, for you, week ahead,
  // activity. The hero's sparkline covers the balance trend, so the full
  // chart and the projection start hidden; the account list too (all can be
  // turned on in Personalizar Inicio).
  static const defaultConfig = HomeConfig(
    sections: [
      HomeSectionEntry(section: HomeSection.balanceCard, visible: true),
      HomeSectionEntry(section: HomeSection.summaryCards, visible: true),
      HomeSectionEntry(section: HomeSection.insights, visible: true),
      HomeSectionEntry(section: HomeSection.upcoming, visible: true),
      HomeSectionEntry(section: HomeSection.transactions, visible: true),
      HomeSectionEntry(section: HomeSection.accounts, visible: false),
      HomeSectionEntry(section: HomeSection.balanceChart, visible: false),
      HomeSectionEntry(section: HomeSection.projection, visible: false),
    ],
  );

  List<HomeSectionEntry> get visibleSections =>
      sections.where((e) => e.visible).toList();

  HomeConfig copyWithEntry(HomeSectionEntry updated) => HomeConfig(
    sections: sections
        .map((e) => e.section == updated.section ? updated : e)
        .toList(),
  );

  // newIndex is already adjusted by ReorderableListView.onReorderItem
  HomeConfig reordered(int oldIndex, int newIndex) {
    final list = List<HomeSectionEntry>.from(sections);
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    return HomeConfig(sections: list);
  }

  Map<String, dynamic> toJson() => {
    'v': version,
    'sections': sections.map((e) => e.toJson()).toList(),
  };

  factory HomeConfig.fromJson(Map<String, dynamic> json) {
    var list = (json['sections'] as List)
        .map((e) => HomeSectionEntry.fromJson(e as Map<String, dynamic>))
        // Migrations: categories left the home screen; the tip is now a
        // card of the "Para ti" carousel; budgets live in Plan.
        .where(
          (e) =>
              e.section != HomeSection.categories &&
              e.section != HomeSection.tip &&
              e.section != HomeSection.budgets,
        )
        .toList();
    // v1 → v2: hide "Mis cuentas" once; the user can turn it back on.
    if (((json['v'] as num?)?.toInt() ?? 1) < 2) {
      list = [
        for (final e in list)
          e.section == HomeSection.accounts ? e.copyWith(visible: false) : e,
      ];
    }
    // Forward compatibility: insert sections added in a newer version right
    // after their predecessor in the default order (or at the end).
    final defaults = HomeConfig.defaultConfig.sections;
    for (var i = 0; i < defaults.length; i++) {
      final def = defaults[i];
      if (list.any((e) => e.section == def.section)) continue;
      var at = list.length;
      for (var j = i - 1; j >= 0; j--) {
        final k = list.indexWhere((e) => e.section == defaults[j].section);
        if (k >= 0) {
          at = k + 1;
          break;
        }
      }
      list.insert(at, def);
    }
    return HomeConfig(sections: list);
  }
}
