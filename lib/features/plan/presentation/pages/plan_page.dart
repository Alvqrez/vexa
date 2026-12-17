import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/navigation/app_tabs.dart';
import '../../../budget/presentation/pages/budget_page.dart';
import '../../../goals/presentation/pages/goals_page.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import 'commitments_page.dart';

/// "Plan" tab: budget, goals and commitments (subscriptions, loans,
/// recurring movements) behind one glass segmented control. Both pages are kept alive (IndexedStack) so
/// switching preserves scroll position, and they are embedded unchanged — the
/// top safe-area inset is consumed here so they do not pad twice.
class PlanPage extends ConsumerWidget {
  const PlanPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final section = ref.watch(planSectionProvider);

    return Stack(
      children: [
        const VxPageBackground(),
        Column(
          children: [
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenPadding,
                  AppSpacing.md,
                  AppSpacing.screenPadding,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Plan',
                      style: AppTypography.titleL.copyWith(
                        color: context.colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    VxSegmented<PlanSection>(
                      height: 42,
                      segments: const [
                        (PlanSection.budget, 'Presupuesto'),
                        (PlanSection.goals, 'Metas'),
                        (PlanSection.commitments, 'Compromisos'),
                      ],
                      selected: section,
                      onChanged: (s) =>
                          ref.read(planSectionProvider.notifier).state = s,
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: IndexedStack(
                  index: section.index,
                  children: const [
                    BudgetPage(),
                    GoalsPage(),
                    CommitmentsPage(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
