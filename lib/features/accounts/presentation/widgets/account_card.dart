import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../home/domain/models/account.dart';
import '../providers/account_summary_provider.dart';

/// Card proportions (350 × 212 in the approved concept).
const double kAccountCardAspect = 350 / 212;
const double kAccountCardRadius = 22;

/// Hero tag shared by the Wallet stack and the account detail header.
String accountHeroTag(String accountId) => 'account-card-$accountId';

/// The card's two gradient stops, derived from the account colour: the
/// colour itself (slightly lifted) and a deep shade of it.
(Color, Color) accountSkin(Color base) {
  final hsl = HSLColor.fromColor(base);
  final light = hsl
      .withLightness((hsl.lightness * 1.05).clamp(0.30, 0.62))
      .withSaturation((hsl.saturation * 1.05).clamp(0.0, 0.92))
      .toColor();
  final dark = hsl
      .withLightness((hsl.lightness * 0.34).clamp(0.08, 0.22))
      .withSaturation((hsl.saturation * 0.95).clamp(0.0, 0.85))
      .toColor();
  return (light, dark);
}

/// "Tinted glass with art" account card: gradient skin, a soft highlight
/// top-right, thin concentric rings, film grain and a bright inner rim.
class AccountCard extends StatelessWidget {
  const AccountCard({super.key, required this.account, this.compact = false});

  final Account account;

  /// Smaller type for the reorder list.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (c1, c2) = accountSkin(account.color);
    final onCard = Colors.white;
    return AspectRatio(
      aspectRatio: kAccountCardAspect,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(kAccountCardRadius),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 30,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(kAccountCardRadius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _SkinPainter(c1, c2)),
              const VxGrain(opacity: 0.10),
              // Inner rim: bright top edge, faint elsewhere.
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(kAccountCardRadius),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                    width: 1,
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: const Alignment(0, -0.92),
                    colors: [
                      Colors.white.withValues(alpha: 0.35),
                      Colors.white.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(compact ? 14 : 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: compact ? 26 : 30,
                          height: compact ? 26 : 30,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            account.icon.iconData,
                            size: compact ? 14 : 16,
                            color: onCard,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            account.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelL.copyWith(
                              color: onCard,
                              fontSize: compact ? 13 : 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (account.isSavings)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              'Ahorro',
                              style: AppTypography.labelS.copyWith(
                                color: onCard,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const Spacer(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Saldo',
                                style: AppTypography.labelM.copyWith(
                                  color: onCard.withValues(alpha: 0.72),
                                ),
                              ),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: VxAmount(
                                  account.balance,
                                  style:
                                      (compact
                                              ? AppTypography.headingM
                                              : AppTypography.displayM)
                                          .copyWith(color: onCard),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.contactless_outlined,
                          size: 22,
                          color: onCard.withValues(alpha: 0.55),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The back of an account card (Cuentas: tap flips the card): this month's
/// income and expenses, the last movement and a "Ver cuenta" button.
class AccountCardBack extends ConsumerWidget {
  const AccountCardBack({super.key, required this.account, this.onOpen});

  final Account account;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (c1, c2) = accountSkin(account.color);
    final s = ref.watch(accountMonthSummaryProvider(account.id));
    const onCard = Colors.white;
    final soft = onCard.withValues(alpha: 0.72);
    final month = toBeginningOfSentenceCase(
      DateFormat.MMMM('es').format(DateTime.now()),
    );
    final last = s.last;

    Widget figure(String label, double value, String sign) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: AppTypography.labelM.copyWith(color: soft)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  sign,
                  style: AppTypography.headingM.copyWith(color: onCard),
                ),
                VxAmount(
                  value,
                  style: AppTypography.headingM.copyWith(color: onCard),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return AspectRatio(
      aspectRatio: kAccountCardAspect,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(kAccountCardRadius),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 30,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(kAccountCardRadius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Mirrored skin, darkened, so the back reads as the reverse.
              CustomPaint(painter: _SkinPainter(c2, c1)),
              ColoredBox(color: Colors.black.withValues(alpha: 0.22)),
              const VxGrain(opacity: 0.10),
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(kAccountCardRadius),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                    width: 1,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            account.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelL.copyWith(
                              color: onCard,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          s.count == 1
                              ? '$month · 1 movimiento'
                              : '$month · ${s.count} movimientos',
                          style: AppTypography.labelS.copyWith(color: soft),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        figure('Ingresos', s.income, '+'),
                        const SizedBox(width: 12),
                        figure('Gastos', s.expenses, '−'),
                      ],
                    ),
                    const Spacer(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: last == null
                              ? Text(
                                  'Sin movimientos todavía',
                                  style: AppTypography.labelM.copyWith(
                                    color: soft,
                                  ),
                                )
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Último · ${DateFormat('d MMM', 'es').format(last.date)}',
                                      style: AppTypography.labelS.copyWith(
                                        color: soft,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            last.merchant,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.labelM
                                                .copyWith(color: onCard),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          last.isIncome ? '+' : '−',
                                          style: AppTypography.labelM.copyWith(
                                            color: onCard,
                                          ),
                                        ),
                                        VxAmount(
                                          last.amount,
                                          style: AppTypography.labelM.copyWith(
                                            color: onCard,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                        ),
                        const SizedBox(width: 10),
                        if (onOpen != null)
                          Semantics(
                            button: true,
                            label: 'Ver cuenta ${account.name}',
                            excludeSemantics: true,
                            child: GestureDetector(
                              key: ValueKey('card-open-${account.id}'),
                              behavior: HitTestBehavior.opaque,
                              onTap: onOpen,
                              child: Container(
                                constraints: const BoxConstraints(
                                  minHeight: 44,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(100),
                                ),
                                child: Text(
                                  'Ver cuenta',
                                  style: AppTypography.labelL.copyWith(
                                    color: Colors.black,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SkinPainter extends CustomPainter {
  _SkinPainter(this.c1, this.c2);
  final Color c1;
  final Color c2;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c1, c2],
        ).createShader(rect),
    );
    // Soft highlight, top-right.
    final hc = Offset(size.width * 0.92, size.height * 0.02);
    final hr = size.width * 0.75;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.30),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: hc, radius: hr)),
    );
    // Thin concentric rings, bottom-right.
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.08);
    final rc = Offset(size.width * 1.02, size.height * 1.1);
    for (var i = 1; i <= 6; i++) {
      canvas.drawCircle(rc, math.max(size.width, size.height) * 0.14 * i, ring);
    }
  }

  @override
  bool shouldRepaint(_SkinPainter old) => old.c1 != c1 || old.c2 != c2;
}
