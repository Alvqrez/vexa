import 'package:intl/intl.dart';

/// Whole calendar days from [from] to [to] (date parts only, DST-safe).
int calendarDaysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

/// Short, human label for a due date relative to [now]:
/// "Hoy", "Mañana", "En 3 días", "12 ene", "12 ene 2028",
/// and for past dates "Ayer" / "Hace 4 días".
String dueLabel(DateTime due, DateTime now) {
  final days = calendarDaysBetween(now, due);
  if (days < 0) return days == -1 ? 'Ayer' : 'Hace ${-days} días';
  if (days == 0) return 'Hoy';
  if (days == 1) return 'Mañana';
  if (days < 7) return 'En $days días';
  final pattern = due.year == now.year ? 'd MMM' : 'd MMM yyyy';
  return DateFormat(pattern, 'es').format(due).replaceAll('.', '');
}
