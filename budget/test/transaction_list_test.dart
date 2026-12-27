import 'package:budget/database/tables.dart';
import 'package:budget/pages/transactionFilters.dart';
import 'package:budget/struct/containsFilter.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/struct/transactionSort.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseContainsFilter', () {
    test('empty input matches everything', () {
      expect(parseContainsFilter(null), isEmpty);
      expect(parseContainsFilter("  "), isEmpty);
      expect(parseContainsFilter(" || && "), isEmpty);
    });

    test('&& binds tighter than ||', () {
      expect(parseContainsFilter("coffee && milk || tea"), [
        ["coffee", "milk"],
        ["tea"],
      ]);
    });

    test('a comma means "or" for titles only', () {
      expect(parseContainsFilter("a, b,", commaMeansOr: true), [
        ["a"],
        ["b"],
      ]);
      expect(parseContainsFilter("a, b"), [
        ["a, b"],
      ]);
    });
  });

  group('transactions list', () {
    late FinanceDatabase db;

    setUp(() async {
      appStateSettings = {
        'selectedWalletPk': '0',
        'cachedCurrencyExchange': {'usd': 1, 'jpy': 150},
        'customCurrencyAmounts': {},
      };
      db = FinanceDatabase(NativeDatabase.memory());
      for (final (pk, currency) in [('0', 'usd'), ('1', 'jpy')]) {
        await db.into(db.wallets).insertOnConflictUpdate(
              WalletsCompanion.insert(
                walletPk: Value(pk),
                name: currency,
                order: int.parse(pk),
                currency: Value(currency),
              ),
            );
      }
      await db.into(db.categories).insert(CategoriesCompanion.insert(
          categoryPk: Value('food'), name: 'Food', order: 0));

      Future<void> add(String pk, String name, double amount, int day,
          {String wallet = '0', String note = '', bool paid = true}) {
        return db.into(db.transactions).insert(TransactionsCompanion.insert(
              transactionPk: Value(pk),
              name: name,
              amount: amount,
              note: note,
              categoryFk: 'food',
              walletFk: Value(wallet),
              dateCreated: Value(DateTime(2026, 5, day)),
              income: Value(amount > 0),
              paid: Value(paid),
            ));
      }

      await add('coffee', 'coffee with milk', -5, 1, note: 'cash, tip');
      await add('salary', 'Salary', 900, 2);
      await add('blank', '', -20, 3);
      // 1500 JPY is 10 USD
      await add('ramen', 'Ramen', -1500, 4, wallet: '1');
      await add('tea', 'Green tea', -7, 5, note: 'card', paid: false);
    });

    tearDown(() => db.close());

    Future<List<TransactionWithCategory>> query({
      TransactionSort sort = TransactionSort.dateNewest,
      SearchFilters? filters,
      int? limit,
    }) {
      return db
          .getTransactionCategoryWithDay(
            null,
            null,
            budgetTransactionFilters: null,
            memberTransactionFilters: null,
            searchFilters: filters,
            sort: sort,
            limit: limit,
          )
          .first;
    }

    List<String> keys(List<TransactionWithCategory> list) =>
        [for (final item in list) item.transaction.transactionPk];

    test('category filters give the same result for empty and missing lists',
        () async {
      Future<int> count(List<String>? include, List<String>? exclude) async =>
          (await (db.select(db.transactions)
                    ..where((t) => db.isInCategory(t, include, exclude)))
                  .get())
              .length;
      final int all = await count(null, null);
      expect(all, greaterThan(0));
      expect(await count([], []), all);
      expect(await count(['food'], null), all);
      expect(await count(['food'], ['food']), 0);
      expect(await count(null, ['food']), 0);
      expect(await count(['missing'], []), 0);
    });

    test('deleting or loading an empty list touches nothing', () async {
      expect(await db.getTransactionsFromPk([]), isEmpty);
      await db.forceDeleteBudgets([]);
      await db.forceDeleteObjectives([]);
      // drift and SQLite both accept an empty list
      expect(
          await (db.select(db.transactions)
                ..where((t) => t.transactionPk.isIn(const [])))
              .get(),
          isEmpty);
    });

    test('sorts by date', () async {
      expect(keys(await query()), ['tea', 'ramen', 'blank', 'salary', 'coffee']);
      expect(keys(await query(sort: TransactionSort.dateOldest)),
          ['coffee', 'salary', 'blank', 'ramen', 'tea']);
    });

    test('sorts by title, using the category name when there is none',
        () async {
      // coffee, (Food), Green tea, Ramen, Salary; ignoring case
      const expected = ['coffee', 'blank', 'tea', 'ramen', 'salary'];
      expect(keys(await query(sort: TransactionSort.titleAZ)), expected);
      expect(keys(await query(sort: TransactionSort.titleZA)),
          expected.reversed.toList());
    });

    test('sorts by amount across currencies, ignoring the sign', () async {
      final AllWallets allWallets = await db.watchAllWalletsIndexed().first;
      List<String> sorted(
              List<TransactionWithCategory> list, TransactionSort sort) =>
          keys(sortByConvertedAmount(list, sort, allWallets));

      expect(
        sorted(await query(sort: TransactionSort.amountHighest),
            TransactionSort.amountHighest),
        ['salary', 'blank', 'ramen', 'tea', 'coffee'],
      );
      expect(
        sorted(await query(sort: TransactionSort.amountLowest),
            TransactionSort.amountLowest),
        ['coffee', 'tea', 'ramen', 'blank', 'salary'],
      );
    });

    test('a limited list is sorted before it is cut off', () async {
      expect(keys(await query(sort: TransactionSort.dateOldest, limit: 2)),
          ['coffee', 'salary']);
    });

    test('title filter supports and / or', () async {
      Future<List<String>> titles(String filter) async =>
          keys(await query(filters: SearchFilters(titleContains: filter)));
      expect(await titles('milk && coffee'), ['coffee']);
      expect(await titles('milk && tea'), isEmpty);
      expect(await titles('ramen || TEA'), ['tea', 'ramen']);
      expect(await titles('ramen, tea,'), ['tea', 'ramen']);
    });

    test('notes filter treats a comma as text', () async {
      Future<List<String>> notes(String filter) async =>
          keys(await query(filters: SearchFilters(noteContains: filter)));
      expect(await notes('cash, tip'), ['coffee']);
      expect(await notes('cash || card'), ['tea', 'coffee']);
    });

    test('exporting search results matches the list', () async {
      final SearchFilters filters =
          SearchFilters(titleContains: 'tea || coffee || ramen');
      final exported = await db
          .getAllTransactionsWithCategoryWalletBudgetObjectiveSubCategory(
        (tbl) => Constant(true),
        searchFilters: filters,
        sort: TransactionSort.titleAZ,
      );
      expect(keys(exported), ['coffee', 'tea', 'ramen']);
      expect(keys(exported),
          keys(await query(filters: filters, sort: TransactionSort.titleAZ)));
      expect(exported.last.wallet?.currency, 'jpy');
    });
  });

  test('an unknown saved sort falls back to newest first', () {
    expect(TransactionSort.fromSetting(null), TransactionSort.dateNewest);
    expect(TransactionSort.fromSetting('nope'), TransactionSort.dateNewest);
    expect(TransactionSort.fromSetting('titleZA'), TransactionSort.titleZA);
  });
}
