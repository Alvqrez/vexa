import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_curves.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../home/domain/models/account.dart';
import '../../../home/presentation/providers/home_provider.dart';
import '../../../../shared/navigation/app_tabs.dart';
import '../pages/account_detail_page.dart';
import 'account_card.dart';

/// Vertical distance between stacked cards at rest.
const double kWalletPeek = 62;

/// Extra spacing per card when the stack is pulled fully open.
const double kWalletFanMax = 70;

/// Gap under a fully shown card.
const double kWalletGap = 12;

/// How much each card spreads for a given pull-down distance (0..1), with a
/// rubber-band feel: quick at first, then saturating.
double walletFanFraction(double overscroll) {
  if (overscroll <= 0) return 0;
  return 1 - math.exp(-overscroll / 140);
}

/// The rolodex focus for a page scrolled by [scrolled] pixels: card 0 at
/// rest, one card further every [step] pixels, up to the second-to-last
/// (the last card is always shown whole).
double walletRolodexFocus({
  required double scrolled,
  required double step,
  required int count,
}) {
  if (count < 2 || step <= 0) return 0;
  return (math.max(0.0, scrolled) / step).clamp(0.0, (count - 2).toDouble());
}

/// How far card [i] still is from the window (0 = in it, 1 = a card or
/// more away). The last card is always shown whole, so it arrives together
/// with the second-to-last, which keeps it moving like the others.
double walletUpcoming({
  required int i,
  required int count,
  required double focus,
}) {
  if (count < 2) return 0;
  final arrival = i == count - 1 ? (count - 2).toDouble() : i.toDouble();
  return (arrival - focus).clamp(0.0, 1.0);
}

/// Top of every card in the rolodex. Cards overlap by [step] except the one
/// at [focus], which gets room to show whole ([full] = card height + gap);
/// between two cards the room is shared, so the motion is continuous. The
/// sum stays constant for any focus in range, so the stack never changes
/// height while the page scrolls.
List<double> walletRolodexTops({
  required int count,
  required double focus,
  required double step,
  required double full,
}) {
  final tops = <double>[];
  var y = 0.0;
  for (var i = 0; i < count; i++) {
    tops.add(y);
    final w = math.max(0.0, 1 - (i - focus).abs());
    y += step + (full - step) * w;
  }
  return tops;
}

/// Height of the rolodex for [count] cards of [cardH].
double walletRolodexHeight({
  required int count,
  required double cardH,
  required double step,
  required double full,
}) {
  if (count <= 0) return 0;
  if (count == 1) return cardH;
  return cardH + (count - 1) * step + (full - step);
}

/// Sideways distance at which a swiped card triggers its action.
const double kWalletSwipeArm = 88;

/// How far a swiped card moves for a finger moved [dx]: one to one up to
/// [kWalletSwipeArm], then with resistance, never more than 50 px beyond.
double walletSwipeOffset(double dx) {
  final a = dx.abs();
  if (a <= kWalletSwipeArm) return dx;
  final extra = math.min(50.0, (a - kWalletSwipeArm) * 0.3);
  return dx.sign * (kWalletSwipeArm + extra);
}

/// Where a card dragged from [from] lands when its top is at [top], in a
/// closed stack whose slots are [step] apart.
int walletDropIndex({
  required double top,
  required double step,
  required int count,
}) {
  if (count <= 1) return 0;
  return (top / step).round().clamp(0, count - 1);
}

/// Rank of card [j] while the card at [from] is held over [to].
int walletRankWhileDragging(int j, {required int from, required int to}) {
  if (j == from) return to;
  if (from < to && j > from && j <= to) return j - 1;
  if (to < from && j >= to && j < from) return j + 1;
  return j;
}

/// Vertical "rolodex" of account cards.
///
/// * Scrolling the page flips through the cards: one at a time opens whole
///   in a window that stays still on screen, the rest overlap above and
///   below it.
/// * Pull the page down (overscroll at the top) and the cards fan apart.
/// * Tap a card: it flips (3D) to its back, with this month's figures and a
///   "Ver cuenta" button; that button flies the card (Hero) into the detail.
/// * Swipe a card left to transfer from it, right to add a movement to it.
/// * Long-press a card and drag it to reorder; the stack closes so every
///   slot is in reach and the other cards move out of the way.
class WalletStack extends ConsumerStatefulWidget {
  const WalletStack({
    super.key,
    required this.accounts,
    required this.pull,
    required this.scroll,
  });

  final List<Account> accounts;

  /// Current pull-down distance of the page (positive while overscrolling).
  final ValueListenable<double> pull;

  /// Current scroll offset of the page (0 at the top).
  final ValueListenable<double> scroll;

  @override
  ConsumerState<WalletStack> createState() => _WalletStackState();
}

class _WalletStackState extends ConsumerState<WalletStack>
    with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final AnimationController _exit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );
  late final AnimationController _flip = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  String? _opening;
  bool _fannedHaptic = false;

  /// The card showing its back (one at a time).
  String? _flippedId;

  // Swipe-for-actions state.
  String? _swipeId;
  double _swipeDx = 0;
  bool _swipeArmed = false;
  bool _swiping = false;
  int _lastFocus = 0;

  // Drag-to-reorder state.
  String? _dragId;
  int _dragFrom = 0;
  int _dragTo = 0;
  double _dragStartTop = 0;
  double _dragDy = 0;

  /// True for a moment after a drop so the cards glide to their new slots.
  bool _settling = false;

  @override
  void initState() {
    super.initState();
    _intro.revealForward();
    widget.pull.addListener(_onPull);
  }

  @override
  void didUpdateWidget(WalletStack old) {
    super.didUpdateWidget(old);
    if (old.pull != widget.pull) {
      old.pull.removeListener(_onPull);
      widget.pull.addListener(_onPull);
    }
  }

  @override
  void dispose() {
    widget.pull.removeListener(_onPull);
    _intro.dispose();
    _exit.dispose();
    _flip.dispose();
    super.dispose();
  }

  void _onPull() {
    final f = walletFanFraction(widget.pull.value);
    if (f > 0.6 && !_fannedHaptic) {
      _fannedHaptic = true;
      Haptics.lightImpact();
    } else if (f < 0.2) {
      _fannedHaptic = false;
    }
  }

  Future<void> _open(Account a) async {
    if (_opening != null || _dragId != null) return;
    setState(() => _opening = a.id);
    if (AppMotion.enabled) await _exit.forward();
    if (!mounted) return;
    await Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: Duration(milliseconds: AppMotion.enabled ? 520 : 0),
        reverseTransitionDuration: Duration(
          milliseconds: AppMotion.enabled ? 420 : 0,
        ),
        pageBuilder: (_, _, _) => AccountDetailPage(accountId: a.id),
        transitionsBuilder: (_, anim, _, child) => FadeTransition(
          opacity: CurvedAnimation(
            parent: anim,
            curve: const Interval(0.25, 1),
          ),
          child: child,
        ),
      ),
    );
    if (!mounted) return;
    if (AppMotion.enabled) await _exit.reverse();
    if (mounted) setState(() => _opening = null);
  }

  // ── Flip ───────────────────────────────────────────────────────────────────

  Future<void> _setFlip(double target) async {
    if (!AppMotion.enabled) {
      _flip.value = target;
      return;
    }
    if (target == 1) {
      await _flip.forward();
    } else {
      await _flip.reverse();
    }
  }

  Future<void> _toggleFlip(Account a) async {
    if (_dragId != null || _opening != null || _swiping) return;
    Haptics.lightImpact();
    if (_flippedId == a.id) {
      await _setFlip(0);
      if (mounted) setState(() => _flippedId = null);
      return;
    }
    if (_flippedId != null) await _setFlip(0);
    if (!mounted) return;
    setState(() => _flippedId = a.id);
    await _setFlip(1);
  }

  /// "Ver cuenta" on the back: turn the card to its face, then fly it.
  Future<void> _openFromBack(Account a) async {
    await _setFlip(0);
    if (!mounted) return;
    setState(() => _flippedId = null);
    await _open(a);
  }

  // ── Swipe actions ──────────────────────────────────────────────────────────

  void _swipeStart(Account a) {
    if (_dragId != null || _opening != null || _flippedId == a.id) return;
    setState(() {
      _swipeId = a.id;
      _swipeDx = 0;
      _swipeArmed = false;
      _swiping = true;
    });
  }

  void _swipeUpdate(double delta) {
    if (!_swiping) return;
    final dx = _swipeDx + delta;
    final armed = dx.abs() >= kWalletSwipeArm;
    if (armed != _swipeArmed) {
      armed ? Haptics.mediumImpact() : Haptics.selectionClick();
    }
    setState(() {
      _swipeDx = dx;
      _swipeArmed = armed;
    });
  }

  void _swipeEnd(Account a) {
    if (!_swiping) return;
    final dx = _swipeDx;
    final armed = _swipeArmed;
    setState(() {
      _swiping = false;
      _swipeDx = 0; // springs back
      _swipeArmed = false;
    });
    if (!armed) return;
    if (dx < 0) {
      _transferFrom(a);
    } else {
      _addTo(a);
    }
  }

  void _transferFrom(Account a) =>
      requestShell(ref, ShellRequest.transfer, accountId: a.id);

  void _addTo(Account a) =>
      requestShell(ref, ShellRequest.quickAdd, accountId: a.id);

  // ── Reorder ────────────────────────────────────────────────────────────────

  void _dragStart(int index, double top) {
    if (_opening != null || _swiping) return;
    Haptics.mediumImpact();
    if (_flippedId != null) _flip.value = 0;
    setState(() {
      _flippedId = null;
      _dragId = widget.accounts[index].id;
      _dragFrom = index;
      _dragTo = index;
      _dragStartTop = top;
      _dragDy = 0;
    });
  }

  void _dragUpdate(double dy) {
    if (_dragId == null) return;
    final to = walletDropIndex(
      top: _dragStartTop + dy,
      step: kWalletPeek,
      count: widget.accounts.length,
    );
    if (to != _dragTo) Haptics.selectionClick();
    setState(() {
      _dragDy = dy;
      _dragTo = to;
    });
  }

  Future<void> _dragEnd() async {
    if (_dragId == null) return;
    final from = _dragFrom, to = _dragTo;
    setState(() {
      _dragId = null;
      _settling = true;
    });
    Haptics.lightImpact();
    if (from != to) {
      await ref.read(accountsProvider.notifier).reorder(from, to);
    }
    await Future<void>.delayed(const Duration(milliseconds: 320));
    if (mounted) setState(() => _settling = false);
  }

  void _moveBy(int index, int delta) {
    final to = index + delta;
    if (to < 0 || to >= widget.accounts.length) return;
    Haptics.selectionClick();
    ref.read(accountsProvider.notifier).reorder(index, to);
  }

  // ── Layout ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final accounts = widget.accounts;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final cardH = w / kAccountCardAspect;
        final full = cardH + kWalletGap;
        return AnimatedBuilder(
          animation: Listenable.merge([
            widget.pull,
            widget.scroll,
            _intro,
            _exit,
            _flip,
          ]),
          builder: (context, _) {
            final n = accounts.length;
            final fan = walletFanFraction(widget.pull.value) * kWalletFanMax;
            final step = kWalletPeek + fan;
            final focus = walletRolodexFocus(
              scrolled: widget.scroll.value,
              step: kWalletPeek,
              count: n,
            );
            final f = focus.round();
            if (f != _lastFocus && _dragId == null) {
              _lastFocus = f;
              // A soft tick as each card settles into the window.
              if (AppMotion.enabled) Haptics.selectionClick();
            }
            final tops = walletRolodexTops(
              count: n,
              focus: focus,
              step: step,
              full: math.max(full, step),
            );
            final height = walletRolodexHeight(
              count: n,
              cardH: cardH,
              step: step,
              full: math.max(full, step),
            );
            final exitT = AppCurves.spring.transform(_exit.value);
            final onTab = ref.watch(selectedNavIndexProvider) == AppTab.wallet;
            final dragging = _dragId != null;

            final order = List<int>.generate(n, (i) => i);
            if (dragging) {
              order.sort(
                (a, b) =>
                    walletRankWhileDragging(
                      a,
                      from: _dragFrom,
                      to: _dragTo,
                    ).compareTo(
                      walletRankWhileDragging(b, from: _dragFrom, to: _dragTo),
                    ),
              );
              order
                ..remove(_dragFrom)
                ..add(_dragFrom); // held card on top
            }

            return HeroMode(
              // Tabs stay mounted offstage: never fly from a hidden stack.
              enabled: onTab,
              child: SizedBox(
                height: height,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final i in order)
                      _positioned(
                        i: i,
                        n: n,
                        top: dragging
                            ? (i == _dragFrom
                                  ? _dragStartTop + _dragDy
                                  : walletRankWhileDragging(
                                          i,
                                          from: _dragFrom,
                                          to: _dragTo,
                                        ) *
                                        kWalletPeek)
                            : tops[i],
                        passed: dragging ? 0 : (focus - i).clamp(0.0, 1.0),
                        upcoming: dragging
                            ? 0
                            : walletUpcoming(i: i, count: n, focus: focus),
                        width: w,
                        exitT: exitT,
                        account: accounts[i],
                        held: dragging && i == _dragFrom,
                        restTop: tops[i],
                        band: i == n - 1
                            ? cardH
                            : math.min(cardH, tops[i + 1] - tops[i]),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _positioned({
    required int i,
    required int n,
    required double top,
    required double passed,
    required double upcoming,
    required double width,
    required double exitT,
    required Account account,
    required bool held,
    required double restTop,
    required double band,
  }) {
    // Intro: cards deal in from below, back card first.
    final start = (i / math.max(1, n)) * 0.45;
    final t = AppCurves.spring.transform(
      ((_intro.value - start) / (1 - start)).clamp(0.0, 1.0),
    );
    final introDy = (1 - t) * (90 + i * 14);

    final selected = account.id == _opening;
    final dropDy = _opening != null && !selected ? exitT * (160 + i * 24) : 0.0;
    final opacity = (_opening != null && !selected)
        ? (1 - exitT * 0.9)
        : t.clamp(0.0, 1.0);

    final motion = AppMotion.enabled;
    // Glide only while reordering (or just after a drop); scrolling and the
    // held card follow the finger exactly.
    final glide = motion && (_dragId != null || _settling) && !held;

    // Rolodex: a passed card tips back at its top; a card still to come
    // leans away at its bottom. Both straighten in the window.
    final back = motion ? passed : 0.0;
    final ahead = motion ? upcoming : 0.0;
    final transform = Matrix4.identity()..setEntry(3, 2, 0.0012);
    if (back > 0) {
      transform.rotateX(-0.22 * back);
    } else if (ahead > 0) {
      transform.rotateX(0.16 * ahead);
    }
    final scale = held ? 1.04 : 1 - 0.035 * back - 0.04 * ahead;

    return AnimatedPositioned(
      key: ValueKey(account.id),
      duration: glide ? const Duration(milliseconds: 240) : Duration.zero,
      curve: Curves.easeOutCubic,
      top: top + introDy + dropDy,
      left: 0,
      width: width,
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Semantics(
          customSemanticsActions: {
            if (i > 0)
              const CustomSemanticsAction(label: 'Mover arriba'): () =>
                  _moveBy(i, -1),
            if (i < n - 1)
              const CustomSemanticsAction(label: 'Mover abajo'): () =>
                  _moveBy(i, 1),
            const CustomSemanticsAction(label: 'Ver cuenta'): () =>
                _open(account),
            const CustomSemanticsAction(
              label: 'Transferir desde esta cuenta',
            ): () =>
                _transferFrom(account),
            const CustomSemanticsAction(label: 'Agregar movimiento'): () =>
                _addTo(account),
          },
          child: GestureDetector(
            onLongPressStart: (_) => _dragStart(i, restTop),
            onLongPressMoveUpdate: (d) => _dragUpdate(d.offsetFromOrigin.dy),
            onLongPressEnd: (_) => _dragEnd(),
            onLongPressCancel: _dragEnd,
            onHorizontalDragStart: (_) => _swipeStart(account),
            onHorizontalDragUpdate: (d) => _swipeUpdate(d.delta.dx),
            onHorizontalDragEnd: (_) => _swipeEnd(account),
            onHorizontalDragCancel: () => _swipeEnd(account),
            child: _swipeLayer(
              account: account,
              band: band,
              child: AnimatedScale(
                scale: scale,
                duration: motion && (held || _settling)
                    ? const Duration(milliseconds: 180)
                    : Duration.zero,
                child: Transform(
                  alignment: back > 0
                      ? Alignment.bottomCenter
                      : Alignment.topCenter,
                  transform: transform,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(kAccountCardRadius),
                      boxShadow: held
                          ? const [
                              BoxShadow(
                                color: Color(0x66000000),
                                blurRadius: 28,
                                offset: Offset(0, 14),
                              ),
                            ]
                          : null,
                    ),
                    child: RepaintBoundary(
                      child: VxPressable(
                        scale: 0.985,
                        semanticLabel: account.id == _flippedId
                            ? 'Volver al frente de ${account.name}'
                            : 'Ver resumen de ${account.name}',
                        onTap: () => _toggleFlip(account),
                        child: _flipFace(account),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Front (with the Hero) or back of the card, turning around its
  /// vertical axis while [_flip] runs.
  Widget _flipFace(Account account) {
    final front = Hero(
      tag: accountHeroTag(account.id),
      child: Material(
        type: MaterialType.transparency,
        child: AccountCard(account: account),
      ),
    );
    if (account.id != _flippedId) return front;
    final t = Curves.easeInOutCubic.transform(_flip.value);
    final showBack = t > 0.5;
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0015)
        ..rotateY(math.pi * t),
      child: showBack
          ? Transform(
              alignment: Alignment.center,
              transform: Matrix4.rotationY(math.pi), // un-mirror the back
              child: AccountCardBack(
                account: account,
                onOpen: () => _openFromBack(account),
              ),
            )
          : front,
    );
  }

  /// The card sliding sideways over its two actions.
  Widget _swipeLayer({
    required Account account,
    required double band,
    required Widget child,
  }) {
    final target = account.id == _swipeId ? walletSwipeOffset(_swipeDx) : 0.0;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: target),
      duration: _swiping || !AppMotion.enabled
          ? Duration.zero
          : const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, dx, child) => Stack(
        clipBehavior: Clip.none,
        children: [
          if (dx.abs() > 0.5)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: band,
              child: _SwipeActions(
                dx: dx,
                armed: account.id == _swipeId && _swipeArmed,
              ),
            ),
          Transform.translate(offset: Offset(dx, 0), child: child),
        ],
      ),
    );
  }
}

/// What a swiped card uncovers: "Agregar" on the left (card moved right),
/// "Transferir" on the right (card moved left).
class _SwipeActions extends StatelessWidget {
  const _SwipeActions({required this.dx, required this.armed});

  final double dx;
  final bool armed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final add = dx > 0;
    final progress = (dx.abs() / kWalletSwipeArm).clamp(0.0, 1.0);
    final glyph = AnimatedContainer(
      duration: AppMotion.enabled
          ? const Duration(milliseconds: 160)
          : Duration.zero,
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: armed ? AppColors.accent : c.ink(0.12),
      ),
      child: Icon(
        add ? Icons.add_rounded : Icons.swap_horiz_rounded,
        size: 20,
        color: armed ? Colors.white : c.textPrimary,
      ),
    );
    final label = Text(
      add ? 'Agregar' : 'Transferir',
      style: AppTypography.labelM.copyWith(color: c.textPrimary),
    );
    return Opacity(
      opacity: progress,
      child: VxGlass(
        role: VxGlassRole.control,
        radius: kAccountCardRadius,
        shadow: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Align(
            alignment: add ? Alignment.centerLeft : Alignment.centerRight,
            child: Transform.scale(
              scale: 0.8 + 0.2 * progress,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: add
                    ? [glyph, const SizedBox(width: 8), label]
                    : [label, const SizedBox(width: 8), glyph],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
