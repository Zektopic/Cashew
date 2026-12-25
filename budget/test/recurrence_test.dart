import 'package:budget/database/tables.dart';
import 'package:budget/struct/recurrence.dart';
import 'package:budget/struct/upcomingTransactionsFunctions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  DateTime next(DateTime date, BudgetReoccurence reoccurrence, [int n = 1]) =>
      getNextRepeatDate(date, reoccurrence, n);

  group('getNextRepeatDate', () {
    test('a monthly transaction on the 31st does not skip a short month', () {
      expect(next(DateTime(2026, 1, 31), BudgetReoccurence.monthly),
          DateTime(2026, 2, 28));
      expect(next(DateTime(2028, 1, 31), BudgetReoccurence.monthly),
          DateTime(2028, 2, 29));
      expect(next(DateTime(2026, 3, 31), BudgetReoccurence.monthly),
          DateTime(2026, 4, 30));
    });

    test('a yearly transaction on 29 February stays in February', () {
      expect(next(DateTime(2028, 2, 29), BudgetReoccurence.yearly),
          DateTime(2029, 2, 28));
      expect(next(DateTime(2028, 2, 29), BudgetReoccurence.yearly, 4),
          DateTime(2032, 2, 29));
    });

    test('ordinary dates keep their day and roll over the year', () {
      expect(next(DateTime(2026, 12, 15), BudgetReoccurence.monthly),
          DateTime(2027, 1, 15));
      expect(next(DateTime(2026, 11, 30), BudgetReoccurence.monthly, 3),
          DateTime(2027, 2, 28));
    });

    test('days and weeks are counted, not clamped', () {
      expect(next(DateTime(2026, 1, 31), BudgetReoccurence.daily),
          DateTime(2026, 2, 1));
      expect(next(DateTime(2026, 1, 31), BudgetReoccurence.weekly, 2),
          DateTime(2026, 2, 14));
    });

    test('keeps the time of day', () {
      expect(
          next(DateTime(2026, 1, 31, 13, 45, 7, 8), BudgetReoccurence.monthly),
          DateTime(2026, 2, 28, 13, 45, 7, 8));
    });
  });

  group('countTransactionOccurrences', () {
    int? count(DateTime from, DateTime? to, [int periodLength = 1]) =>
        countTransactionOccurrences(
          type: TransactionSpecialType.repetitive,
          reoccurrence: BudgetReoccurence.monthly,
          periodLength: periodLength,
          dateCreated: from,
          endDate: to,
        );

    test('counts February for a transaction on the 31st', () {
      // 31 Jan, 28 Feb, 28 Mar, 28 Apr
      expect(count(DateTime(2026, 1, 31), DateTime(2026, 4, 30)), 4);
    });

    test('a period length of zero terminates', () {
      expect(count(DateTime(2026, 1, 1), DateTime(2026, 4, 30), 0), isNull);
    });

    test('no end date has no count', () {
      expect(count(DateTime(2026, 1, 1), null), isNull);
    });
  });

  group('repeat presets', () {
    test('are recognised from the stored recurrence', () {
      expect(getSelectedRepeatOption("Weekly", 2), "Biweekly");
      expect(getSelectedRepeatOption("Monthly", 3), "Quarterly");
      expect(getSelectedRepeatOption("Monthly", 2), "Monthly");
    });

    test('set the recurrence and period length', () {
      expect(
        resolveRepeatOption(
            option: "Quarterly",
            currentRecurrence: "Daily",
            currentPeriodLength: 9),
        (recurrence: "Monthly", periodLength: 3),
      );
    });

    test('leaving a preset goes back to a period length of 1', () {
      expect(
        resolveRepeatOption(
            option: "Weekly",
            currentRecurrence: "Weekly",
            currentPeriodLength: 2),
        (recurrence: "Weekly", periodLength: 1),
      );
    });

    test('a custom period length survives a change of recurrence', () {
      expect(
        resolveRepeatOption(
            option: "Monthly",
            currentRecurrence: "Weekly",
            currentPeriodLength: 5),
        (recurrence: "Monthly", periodLength: 5),
      );
    });
  });
}
