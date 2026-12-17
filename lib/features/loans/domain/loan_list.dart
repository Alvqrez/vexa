import '../../../core/utils/due_label.dart';
import 'models/loan.dart';

/// Order for a Préstamos list: overdue first, then by due date (soonest
/// first), then loans without a due date by name.
List<Loan> sortLoansForList(Iterable<Loan> loans) {
  int rank(Loan l) => l.dueDate == null ? 1 : 0;
  return loans.toList()..sort((a, b) {
    final r = rank(a).compareTo(rank(b));
    if (r != 0) return r;
    if (a.dueDate != null && b.dueDate != null) {
      final d = a.dueDate!.compareTo(b.dueDate!);
      if (d != 0) return d;
    }
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
}

/// The active loan with the nearest due date (overdue ones count first),
/// or null when no active loan has a due date.
Loan? nextDueLoan(Iterable<Loan> loans) {
  final dated = loans.where((l) => !l.isSettled && l.dueDate != null);
  if (dated.isEmpty) return null;
  return sortLoansForList(dated).first;
}

/// Due text for a loan row: "Vencido hace 3 días", "Vence hoy",
/// "Vence mañana", "Vence en 4 días", "Vence 12 ene"; null when it has no
/// due date or is settled.
String? loanDueText(Loan l, DateTime now) {
  if (l.isSettled || l.dueDate == null) return null;
  final days = calendarDaysBetween(now, l.dueDate!);
  if (days < 0) {
    final n = -days;
    return 'Vencido hace $n día${n == 1 ? '' : 's'}';
  }
  if (days == 0) return 'Vence hoy';
  if (days == 1) return 'Vence mañana';
  if (days < 7) return 'Vence en $days días';
  return 'Vence ${dueLabel(l.dueDate!, now)}';
}
