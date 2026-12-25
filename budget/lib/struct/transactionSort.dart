import 'package:budget/database/tables.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:drift/drift.dart';

enum TransactionSort {
  dateNewest,
  dateOldest,
  amountHighest,
  amountLowest,
  titleAZ,
  titleZA;

  bool get isByDate =>
      this == TransactionSort.dateNewest || this == TransactionSort.dateOldest;

  bool get isByAmount =>
      this == TransactionSort.amountHighest ||
      this == TransactionSort.amountLowest;

  /// Translation key
  String get label => switch (this) {
        TransactionSort.dateNewest => "sort-date-newest",
        TransactionSort.dateOldest => "sort-date-oldest",
        TransactionSort.amountHighest => "sort-amount-highest",
        TransactionSort.amountLowest => "sort-amount-lowest",
        TransactionSort.titleAZ => "sort-title-a-z",
        TransactionSort.titleZA => "sort-title-z-a",
      };

  /// Settings are user-editable JSON that also travels through backups, so an
  /// unknown value falls back to the default instead of throwing.
  static TransactionSort fromSetting(dynamic value) {
    return TransactionSort.values.asNameMap()[value.toString()] ??
        TransactionSort.dateNewest;
  }
}

/// The SQL ordering. This has to happen in the query, not only in Dart, because
/// lists are limited: sorting afterwards would only sort the newest entries.
List<OrderingTerm> getTransactionOrdering(
  TransactionSort sort,
  $TransactionsTable transactions,
  $CategoriesTable categories,
) {
  // Transactions without a title are displayed with their category's name
  final Expression<String> title = CaseWhenExpression<String>(
    cases: [
      CaseWhen(transactions.name.equals(""), then: categories.name),
    ],
    orElse: transactions.name,
  ).collate(Collate.noCase);

  return [
    ...switch (sort) {
      TransactionSort.dateNewest => <OrderingTerm>[],
      TransactionSort.dateOldest => [
          OrderingTerm.asc(transactions.dateCreated),
          OrderingTerm.asc(transactions.dateTimeModified),
        ],
      TransactionSort.amountHighest => [
          OrderingTerm.desc(transactions.amount.abs()),
        ],
      TransactionSort.amountLowest => [
          OrderingTerm.asc(transactions.amount.abs()),
        ],
      TransactionSort.titleAZ => [OrderingTerm.asc(title)],
      TransactionSort.titleZA => [OrderingTerm.desc(title)],
    },
    OrderingTerm.desc(transactions.dateCreated),
    OrderingTerm.desc(transactions.dateTimeModified),
  ];
}

/// The query compares raw amounts, which is wrong once accounts use different
/// currencies. Re-order by the value in the primary currency.
List<TransactionWithCategory> sortByConvertedAmount(
  List<TransactionWithCategory> transactions,
  TransactionSort sort,
  AllWallets allWallets,
) {
  if (sort.isByAmount == false || allWallets.allContainSameCurrency()) {
    return transactions;
  }
  final int direction = sort == TransactionSort.amountHighest ? -1 : 1;
  final indexed = [
    for (int i = 0; i < transactions.length; i++)
      (
        index: i,
        entry: transactions[i],
        value: (transactions[i].transaction.amount *
                amountRatioToPrimaryCurrencyGivenPk(
                    allWallets, transactions[i].transaction.walletFk))
            .abs(),
      )
  ];
  // List.sort is not stable, so fall back to the original position
  indexed.sort((a, b) {
    final int result = a.value.compareTo(b.value) * direction;
    return result != 0 ? result : a.index.compareTo(b.index);
  });
  return [for (final item in indexed) item.entry];
}
