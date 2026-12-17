import 'package:flutter/material.dart';
import '../providers/settings_provider.dart';
import '../../shared/design_system/vx_glass.dart';

// Performance notes (Dec 2026): pages are full of real glass. During a
// transition every blurred surface on screen is re-rendered each frame, so:
// * each page gets its own `BackdropGroup` (its cards share one blur pass);
// * only the incoming page animates; the previous page stays still under it
//   (no scale/fade on it, which forced a full-page layer every frame).

/// Premium slide-up + fade transition used for all pushed routes.
class VexaPageRoute<T> extends PageRouteBuilder<T> {
  VexaPageRoute({required WidgetBuilder builder, super.settings})
    : super(
        pageBuilder: (context, animation, secondaryAnimation) =>
            VxPageGroup(child: builder(context)),
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            vexaEnterTransition(animation, child),
      );
}

/// Incoming page: slides up 4% and fades in. Shared by every route type.
Widget vexaEnterTransition(Animation<double> animation, Widget child) {
  if (!AppMotion.enabled) return child;
  return SlideTransition(
    position: Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: animation,
            curve: const Cubic(0.22, 1.0, 0.36, 1.0),
          ),
        ),
    child: FadeTransition(
      opacity: CurvedAnimation(
        parent: animation,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
      ),
      child: child,
    ),
  );
}

/// PageTransitionsBuilder for MaterialApp's PageTransitionsTheme.
class VexaPageTransitionsBuilder extends PageTransitionsBuilder {
  const VexaPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => vexaEnterTransition(animation, VxPageGroup(child: child));
}
