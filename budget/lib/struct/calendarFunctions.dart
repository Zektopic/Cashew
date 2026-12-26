import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/currencyFunctions.dart';

/// The days shown for [month], padded with nulls so that the first entry falls
/// on [firstDayOfWeek] (0 is Sunday, 1 is Monday) and every week is complete.
List<DateTime?> getCalendarMonthDays(DateTime month, int firstDayOfWeek) {
  final DateTime firstDay = DateTime(month.year, month.month, 1);
  final int daysInMonth = DateTime(month.year, month.month + 1, 0).day;
  // DateTime.weekday is 1 (Monday) to 7 (Sunday)
  final int leading = (firstDay.weekday - firstDayOfWeek) % 7;
  final int trailing = (7 - (leading + daysInMonth) % 7) % 7;
  return [
    for (int i = 0; i < leading; i++) null,
    for (int day = 1; day <= daysInMonth; day++)
      DateTime(month.year, month.month, day),
    for (int i = 0; i < trailing; i++) null,
  ];
}

class CalendarDayTotal {
  double income = 0;
  double expense = 0;
  int count = 0;
  bool hasUnpaid = false;

  double get net => income + expense;
}

/// Totals per day in the primary currency.
///
/// Follows the same rules as the monthly transactions list: unpaid transactions
/// and balance corrections (category "0") are listed, but not added up.
Map<DateTime, CalendarDayTotal> getCalendarDayTotals(
  List<Transaction> transactions,
  AllWallets allWallets,
) {
  final Map<DateTime, CalendarDayTotal> totals = {};
  for (final Transaction transaction in transactions) {
    final CalendarDayTotal day = totals.putIfAbsent(
        transaction.dateCreated.justDay(), () => CalendarDayTotal());
    day.count++;
    if (transaction.paid == false) {
      if (transaction.skipPaid == false) day.hasUnpaid = true;
      continue;
    }
    if (transaction.categoryFk == "0") continue;
    final double amount = transaction.amount *
        amountRatioToPrimaryCurrencyGivenPk(allWallets, transaction.walletFk);
    if (amount < 0) {
      day.expense += amount;
    } else {
      day.income += amount;
    }
  }
  return totals;
}
