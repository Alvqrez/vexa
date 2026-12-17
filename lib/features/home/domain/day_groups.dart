import 'package:intl/intl.dart';

import '../../../core/money/cash_money.dart';
import 'models/transaction.dart';

/// Movements of one calendar day with their exact net (income − expense).
class DayGroup {
  const DayGroup({required this.day, required this.items, required this.net});

  /// Midnight of the day.
  final DateTime day;
  final List<Transaction> items;

  /// Exact to the cent (summed as integer cents).
  final double net;
}

/// Groups [transactions] by calendar day, newest day first; inside a day the
/// input order is kept. The net of each day is summed in integer cents.
List<DayGroup> groupByDay(Iterable<Transaction> transactions) {
  final byDay = <DateTime, List<Transaction>>{};
  for (final t in transactions) {
    final day = DateTime(t.date.year, t.date.month, t.date.day);
    byDay.putIfAbsent(day, () => []).add(t);
  }
  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final d in days)
      DayGroup(
        day: d,
        items: byDay[d]!,
        net: sumCash(byDay[d]!.map((t) => t.isIncome ? t.amount : -t.amount)),
      ),
  ];
}

/// Groups any dated items by calendar day (newest day first, or oldest first
/// with [newestFirst] false); inside a day the input order is kept.
List<(DateTime day, List<T> items)> groupByDayOf<T>(
  Iterable<T> items,
  DateTime Function(T) dateOf, {
  bool newestFirst = true,
}) {
  final byDay = <DateTime, List<T>>{};
  for (final item in items) {
    final d = dateOf(item);
    byDay.putIfAbsent(DateTime(d.year, d.month, d.day), () => []).add(item);
  }
  final days = byDay.keys.toList()
    ..sort((a, b) => newestFirst ? b.compareTo(a) : a.compareTo(b));
  return [for (final d in days) (d, byDay[d]!)];
}

/// Exact net of [transactions] (income − expense), summed in cents.
double netOf(Iterable<Transaction> transactions) =>
    sumCash(transactions.map((t) => t.isIncome ? t.amount : -t.amount));

/// Exact total of the income or expense movements in [transactions].
double totalOf(Iterable<Transaction> transactions, {required bool income}) =>
    sumCash(
      transactions.where((t) => t.isIncome == income).map((t) => t.amount),
    );

/// "Hoy", "Ayer", or e.g. "Lunes 8 de diciembre" (the year is added when it
/// is not the current one).
String dayGroupLabel(DateTime day, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final d = DateTime(day.year, day.month, day.day);
  if (d == today) return 'Hoy';
  if (d == today.subtract(const Duration(days: 1))) return 'Ayer';
  final pattern = d.year == now.year
      ? "EEEE d 'de' MMMM"
      : "EEEE d 'de' MMMM yyyy";
  final raw = DateFormat(pattern, 'es').format(d);
  return raw[0].toUpperCase() + raw.substring(1);
}
