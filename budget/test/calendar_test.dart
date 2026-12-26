import 'package:budget/database/tables.dart';
import 'package:budget/struct/calendarFunctions.dart';
import 'package:budget/struct/settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('getCalendarMonthDays', () {
    test('starts on the chosen weekday', () {
      // 1 February 2026 is a Sunday
      final month = DateTime(2026, 2);
      expect(getCalendarMonthDays(month, 0).first, DateTime(2026, 2, 1));
      expect(getCalendarMonthDays(month, 0).length, 28);
      final monday = getCalendarMonthDays(month, 1);
      expect(monday.take(6), everyElement(isNull));
      expect(monday[6], DateTime(2026, 2, 1));
    });

    test('always contains whole weeks and every day once', () {
      for (int month = 1; month <= 24; month++) {
        for (final int firstDay in [0, 1, 6]) {
          final days = getCalendarMonthDays(DateTime(2027, month), firstDay);
          expect(days.length % 7, 0);
          expect(days.first != null || days[6] != null, isTrue,
              reason: 'no empty first week');
          final real = days.whereType<DateTime>().toList();
          expect(real.length, DateTime(2027, month + 1, 0).day);
          for (int i = 0; i < days.length; i++) {
            if (days[i] != null) {
              expect((days[i]!.weekday - firstDay) % 7, i % 7);
            }
          }
        }
      }
    });
  });

  group('getCalendarDayTotals', () {
    setUp(() {
      appStateSettings = {
        'selectedWalletPk': 'usd',
        'cachedCurrencyExchange': {'usd': 1, 'jpy': 150},
        'customCurrencyAmounts': {},
      };
    });

    TransactionWallet wallet(String currency) => TransactionWallet(
          walletPk: currency,
          name: currency,
          order: 0,
          dateCreated: DateTime(2024),
          currency: currency,
          decimals: 2,
        );
    final usd = wallet('usd');
    final jpy = wallet('jpy');
    final allWallets =
        AllWallets(list: [usd, jpy], indexedByPk: {'usd': usd, 'jpy': jpy});

    Transaction transaction(double amount,
            {int hour = 12,
            bool paid = true,
            bool skipPaid = false,
            String category = '5',
            String walletFk = 'usd'}) =>
        Transaction(
          transactionPk: '$amount$hour$category$walletFk',
          name: '',
          amount: amount,
          note: '',
          categoryFk: category,
          walletFk: walletFk,
          dateCreated: DateTime(2026, 5, 9, hour),
          income: amount > 0,
          paid: paid,
          skipPaid: skipPaid,
        );

    test('adds up a day in the primary currency', () {
      final totals = getCalendarDayTotals([
        transaction(-5, hour: 0),
        transaction(-1500, hour: 23, walletFk: 'jpy'),
        transaction(40),
      ], allWallets);
      expect(totals.keys, [DateTime(2026, 5, 9)]);
      final day = totals.values.single;
      expect(day.income, closeTo(40, 1e-9));
      expect(day.expense, closeTo(-15, 1e-9));
      expect(day.net, closeTo(25, 1e-9));
      expect(day.count, 3);
      expect(day.hasUnpaid, isFalse);
    });

    test('unpaid and balance corrections are marked but not added', () {
      final day = getCalendarDayTotals([
        transaction(-5, paid: false),
        transaction(-100, category: '0'),
      ], allWallets)
          .values
          .single;
      expect(day.net, 0);
      expect(day.count, 2);
      expect(day.hasUnpaid, isTrue);
    });

    test('a skipped transaction is not shown as unpaid', () {
      final day = getCalendarDayTotals(
              [transaction(-5, paid: false, skipPaid: true)], allWallets)
          .values
          .single;
      expect(day.hasUnpaid, isFalse);
    });
  });
}
