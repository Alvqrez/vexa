import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_spacing.dart';

/// Indices of the main shell tabs. `selectedNavIndexProvider` (home_provider)
/// holds one of these. Always navigate through these constants — never through
/// literal integers — so reordering tabs stays a one-file change.
abstract final class AppTab {
  static const int home = 0;
  static const int wallet = 1;
  static const int investments = 2;
  static const int plan = 3;
  static const int coach = 4;

  static const int count = 5;
}

/// The sections of the "Plan" tab: budget, goals and commitments
/// (subscriptions, loans, recurring movements and the financial calendar).
enum PlanSection { budget, goals, commitments }

final planSectionProvider = StateProvider<PlanSection>(
  (ref) => PlanSection.budget,
);

/// Distance from the screen bottom to the floating bar's bottom edge.
double navBarBottom(BuildContext context) =>
    AppSpacing.bottomNavBottomPadding +
    MediaQuery.viewPaddingOf(context).bottom;

/// Vertical room scroll content must leave so its last item clears the
/// floating navigation bar, including the system gesture/navigation inset.
double navBarClearance(BuildContext context) =>
    AppSpacing.bottomNavHeight + navBarBottom(context) + AppSpacing.lg;

/// Horizontal centre of tab [index] inside the capsule, for a screen of
/// [width] whose quick-add circle is visible. Shared by the bar and the
/// tutorial spotlight so they never disagree.
double navTabCenterX(double width, int index) {
  const side = AppSpacing.bottomNavSide;
  final capsule =
      width - 2 * side - AppSpacing.bottomNavHeight - AppSpacing.bottomNavGap;
  final tabW = (capsule - 8) / AppTab.count;
  return side + 4 + tabW * (index + 0.5);
}

/// Spacer placed at the end of a tab's scroll content.
class NavBarClearance extends StatelessWidget {
  const NavBarClearance({super.key, this.extra = 0});
  final double extra;

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: navBarClearance(context) + extra);
}

/// Actions owned by the shell (its sheets are private to it) that other
/// screens can ask for, e.g. Inicio's quick-action buttons.
enum ShellRequest { quickAdd, transfer }

/// Last request, with a serial so repeating the same request still fires.
final shellRequestProvider = StateProvider<(ShellRequest, int)?>((ref) => null);

/// Account the last request is about (transfer from it / add to it).
/// Read and cleared by the shell.
final shellRequestAccountProvider = StateProvider<String?>((ref) => null);

/// Asks the shell to perform [request], optionally for [accountId].
void requestShell(WidgetRef ref, ShellRequest request, {String? accountId}) {
  ref.read(shellRequestAccountProvider.notifier).state = accountId;
  final prev = ref.read(shellRequestProvider);
  ref.read(shellRequestProvider.notifier).state = (
    request,
    (prev?.$2 ?? 0) + 1,
  );
}
