import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/pages/calendarPage.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/settings.dart';
import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> testCalendar(
    WidgetTester tester, {
    required double width,
    required double fontScale,
  }) async {
    tester.view.physicalSize = Size(width, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final DateTime now = DateTime.now();
    // A day of this month that is not today
    final DateTime other = DateTime(now.year, now.month, now.day == 10 ? 11 : 10);

    late AllWallets allWallets;
    await tester.runAsync(() async {
      // The default test font is far wider than any real one, which would
      // report text that does not fit
      for (final (family, file) in [
        ('Avenir', 'AvenirLTStd-Roman.otf'),
        ('Avenir', 'AvenirLTStd-Black.otf'),
        ('Inter', 'Inter-Regular.ttf'),
      ]) {
        final Uint8List bytes = File('assets/fonts/$file').readAsBytesSync();
        await (FontLoader(family)
              ..addFont(Future.value(ByteData.sublistView(bytes))))
            .load();
      }
      SharedPreferences.setMockInitialValues({});
      sharedPreferences = await SharedPreferences.getInstance();
      appStateSettings = await getDefaultPreferences();
      appStateSettings['materialYou'] = false;
      appStateSettings['fontScale'] = fontScale;
      appStateSettings['cachedCurrencyExchange'] = {'usd': 1};
      currenciesJSON = {
        'usd': {'Symbol': '\$', 'CountryName': 'United States', 'Code': 'USD'}
      };
      database = FinanceDatabase(DatabaseConnection(
        NativeDatabase.memory(),
        // Otherwise closing waits for a timer that never fires in a widget test
        closeStreamsSynchronously: true,
      ));
      await database.into(database.wallets).insertOnConflictUpdate(
          WalletsCompanion.insert(
              walletPk: Value('0'),
              name: 'Bank',
              order: 0,
              currency: Value('usd')));
      await database.into(database.categories).insert(
          CategoriesCompanion.insert(
              categoryPk: Value('food'), name: 'Food', order: 0));
      for (final (name, amount, date) in [
        ('Groceries', -30.0, other),
        ('Lunch', -12.0, other),
        ('Salary', 500.0, now),
      ]) {
        await database.into(database.transactions).insert(
            TransactionsCompanion.insert(
                name: name,
                amount: amount,
                note: '',
                categoryFk: 'food',
                dateCreated: Value(date),
                income: Value(amount > 0),
                paid: Value(true)));
      }
      allWallets = await database.watchAllWalletsIndexed().first;
    });

    await tester.pumpWidget(
      Provider<AllWallets>.value(
        value: allWallets,
        child: MaterialApp(
          builder: (context, child) => FontScale(child: child!),
          home: CalendarPage(),
        ),
      ),
    );
    Future<void> settle() async {
      for (int i = 0; i < 5; i++) {
        await tester
            .runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    await settle();
    expect(tester.takeException(), isNull);
    expect(find.text('Salary'), findsOneWidget, reason: 'opens on today');
    expect(find.textContaining('42'), findsWidgets, reason: 'total of a day');
    expect(find.text('Groceries'), findsNothing);

    await tester.tap(find.text(other.day.toString()).first);
    await settle();
    expect(tester.takeException(), isNull);
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Lunch'), findsOneWidget);
    expect(find.text('Salary'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => database.close());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('shows the total of a day and lists its transactions',
      (tester) => testCalendar(tester, width: 1080, fontScale: 1));

  // Layout errors, such as text that does not fit, fail the test
  testWidgets('fits a small screen with the largest font size',
      (tester) => testCalendar(tester, width: 860, fontScale: 1.3));
}
