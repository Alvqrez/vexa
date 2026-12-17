import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/settings_provider.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/design_system/vx_dialogs.dart';
import '../../domain/funds_check.dart';
import '../../domain/models/account.dart';

/// Checks that [outflow] fits in [account]'s balance. If not, shows a
/// blocking window explaining why (accounts never go below zero) and
/// returns false. [action] completes "No puedes … $X desde Cuenta",
/// e.g. 'transferir', 'registrar un gasto de'.
Future<bool> ensureFunds(
  BuildContext context,
  WidgetRef ref, {
  required Account account,
  required double outflow,
  required String action,
}) async {
  final short = fundsShortfall(available: account.balance, outflow: outflow);
  if (short == null) return true;
  final sym = ref.read(currencySymbolProvider);
  final hide = ref.read(hideAmountsProvider);
  String money(double v) => maskMoney(hide, formatAmount(v, symbol: sym));
  final message = short.available <= 0
      ? 'No puedes $action ${money(short.requested)} desde ${account.name}: '
            'no tiene saldo disponible.'
      : 'No puedes $action ${money(short.requested)} desde ${account.name}: '
            'solo tiene ${money(short.available)}.';
  await showVxNotice(
    context,
    kind: VxNoticeKind.blocked,
    title: 'Saldo insuficiente',
    message: message,
    details: [
      ('Disponible', money(short.available)),
      ('Necesitas', money(short.requested)),
      ('Te faltan', money(short.missing)),
    ],
  );
  return false;
}
