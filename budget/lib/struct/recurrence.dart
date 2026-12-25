import 'package:budget/database/tables.dart';

/// The date one period after [date].
///
/// Months have different lengths, and `DateTime(2026, 2, 31)` silently becomes
/// 3 March. A monthly transaction dated the 31st would therefore skip February
/// completely, so a day that does not exist in the target month is moved back
/// to that month's last day.
DateTime getNextRepeatDate(
  DateTime date,
  BudgetReoccurence? reoccurrence,
  int periodLength,
) {
  int year = date.year;
  int month = date.month;
  int day = date.day;

  if (reoccurrence == BudgetReoccurence.yearly ||
      reoccurrence == BudgetReoccurence.monthly) {
    if (reoccurrence == BudgetReoccurence.yearly) {
      year += periodLength;
    } else {
      month += periodLength;
    }
    // Day 0 of the following month is the last day of the target month
    final int lastDay = DateTime(year, month + 1, 0).day;
    if (day > lastDay) day = lastDay;
  } else if (reoccurrence == BudgetReoccurence.weekly) {
    day += periodLength * 7;
  } else if (reoccurrence == BudgetReoccurence.daily) {
    day += periodLength;
  }

  return DateTime(
    year,
    month,
    day,
    date.hour,
    date.minute,
    date.second,
    date.millisecond,
  );
}

/// Shortcuts in the repeat picker. They are stored as an ordinary recurrence
/// plus a period length, so they need no database or sync changes.
const Map<String, ({String recurrence, int periodLength})> repeatPresets = {
  "Biweekly": (recurrence: "Weekly", periodLength: 2),
  "Quarterly": (recurrence: "Monthly", periodLength: 3),
};

const List<String> repeatOptionsWithPresets = [
  "Daily",
  "Weekly",
  "Biweekly",
  "Monthly",
  "Quarterly",
  "Yearly",
];

/// The picker entry that matches the current selection.
String getSelectedRepeatOption(String recurrence, int periodLength) {
  for (final preset in repeatPresets.entries) {
    if (preset.value.recurrence == recurrence &&
        preset.value.periodLength == periodLength) return preset.key;
  }
  return recurrence;
}

/// Resolves a tapped picker entry to a recurrence and period length.
///
/// A custom period length is kept when switching between the plain options
/// ("every 5 weeks" to "every 5 months"), but the length that belonged to a
/// preset is not: going from Biweekly to Weekly has to mean every week.
({String recurrence, int periodLength}) resolveRepeatOption({
  required String option,
  required String currentRecurrence,
  required int currentPeriodLength,
}) {
  final preset = repeatPresets[option];
  if (preset != null) return preset;
  final bool leavingPreset = repeatPresets.containsKey(
      getSelectedRepeatOption(currentRecurrence, currentPeriodLength));
  return (
    recurrence: option,
    periodLength: leavingPreset ? 1 : currentPeriodLength,
  );
}
