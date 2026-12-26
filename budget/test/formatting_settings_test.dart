import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/importCSV.dart';
import 'package:flutter/material.dart' hide DateUtils;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  group('formatDayMonth', () {
    final date = DateTime(2026, 3, 5);
    setUpAll(() => initializeDateFormatting());

    String format(DateFormatOption option,
            {bool long = false,
            bool weekday = false,
            bool year = false,
            String locale = 'en'}) =>
        formatDayMonth(date,
            option: option,
            longMonth: long,
            includeWeekday: weekday,
            includeYear: year,
            locale: locale);

    test('the default follows the language, as before', () {
      expect(format(DateFormatOption.system), 'Mar 5');
      expect(format(DateFormatOption.system, year: true), 'Mar 5, 2026');
      expect(format(DateFormatOption.system, long: true, year: true),
          'March 5, 2026');
      expect(
          format(DateFormatOption.system,
              long: true, weekday: true, year: true),
          'Thursday, March 5, 2026');
    });

    test('day first, month first and ISO', () {
      expect(format(DateFormatOption.dayFirst), '5 Mar');
      expect(
          format(DateFormatOption.dayFirst,
              long: true, weekday: true, year: true),
          'Thursday, 5 March 2026');
      expect(format(DateFormatOption.monthFirst, long: true, year: true),
          'March 5, 2026');
      expect(format(DateFormatOption.iso), '2026-03-05');
    });

    test('month names stay translated', () {
      expect(format(DateFormatOption.dayFirst, long: true, locale: 'fr'),
          '5 mars');
    });

    test('an unknown setting falls back to the default', () {
      expect(DateFormatOption.fromSetting(null), DateFormatOption.system);
      expect(DateFormatOption.fromSetting('x'), DateFormatOption.system);
    });
  });

  group('FontScale', () {
    Future<double> scaleWith(WidgetTester tester, dynamic setting,
        {double system = 1}) async {
      appStateSettings = {'fontScale': setting};
      late double result;
      await tester.pumpWidget(MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(system)),
        child: FontScale(
          child: Builder(builder: (context) {
            result = MediaQuery.textScalerOf(context).scale(10) / 10;
            return const SizedBox.shrink();
          }),
        ),
      ));
      return result;
    }

    testWidgets('multiplies the system text size', (tester) async {
      expect(await scaleWith(tester, 1.2), closeTo(1.2, 1e-9));
      expect(await scaleWith(tester, 1.2, system: 1.5), closeTo(1.8, 1e-9));
    });

    testWidgets('ignores a missing or invalid value', (tester) async {
      expect(await scaleWith(tester, null), 1);
      expect(await scaleWith(tester, 50), 1);
    });
  });

  group('detectCsvDelimiter', () {
    test('comma is the default', () {
      expect(detectCsvDelimiter('date,amount\n1,2'), ',');
      expect(detectCsvDelimiter('amount\n5'), ',');
      expect(detectCsvDelimiter(''), ',');
    });

    test('semicolons, with decimal commas in the amounts', () {
      expect(
          detectCsvDelimiter('date;title;amount\n1;a;2,50\n2;b;3,10'), ';');
    });

    test('tabs and pipes', () {
      expect(detectCsvDelimiter('date\tamount\n1\t2'), '\t');
      expect(detectCsvDelimiter('date|amount\n1|2'), '|');
    });

    test('ignores separators and line breaks inside quotes', () {
      expect(
          detectCsvDelimiter('date,note\n1,"a;b;c;d\n;;"\n2,"x;y"'), ',');
    });

    test('text that mentions another separator does not win', () {
      expect(
          detectCsvDelimiter('date,title,amount\n1,a; b,2\n2,c; d,3'), ',');
    });
  });
}
