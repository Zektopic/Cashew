import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addBudgetPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:budget/widgets/statusBox.dart';
import 'package:budget/widgets/util/saveFile.dart';
import 'package:budget/widgets/util/showDatePicker.dart';
import 'package:drift/drift.dart' hide Column, Table;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:csv/csv.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:provider/provider.dart';

Future saveCSV(
    {required BuildContext boxContext,
    required String csv,
    required String fileName}) async {
  return await saveFile(
    boxContext: boxContext,
    dataStore: null,
    dataString: csv,
    fileName: fileName,
    successMessage: "csv-saved-success".tr(),
    errorMessage: "error-exporting".tr(),
  );
}

/// Guards against CSV formula injection.
///
/// Spreadsheet applications execute a cell whose text begins with one of these
/// characters, so a transaction titled "=HYPERLINK(...)" would run when the
/// exported file is opened. Prefixing with a single quote forces the value to
/// be read as text.
// Spreadsheets run cells starting with these as formulas
final RegExp _csvFormulaStart = RegExp(r'^(?:[\t\r\n]|\s*[=+\-@])');
// ...except plain negative numbers, which are just numbers
final RegExp _csvPlainNumber = RegExp(r'^-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?$');
final RegExp _leadingApostrophes = RegExp("^'+");

bool _looksLikeCsvFormula(String entry) =>
    _csvFormulaStart.hasMatch(entry.replaceFirst(_leadingApostrophes, ""));

/// Stops spreadsheets from running [entry] as a formula, by starting it with an
/// apostrophe. Plain numbers are left alone so that negative amounts stay
/// numbers. [unsanitizeCsvField] reverses this exactly.
String sanitizeCsvField(String entry) {
  if (_csvPlainNumber.hasMatch(entry)) return entry;
  return _looksLikeCsvFormula(entry) ? "'" + entry : entry;
}

/// Removes the apostrophe added by [sanitizeCsvField] when importing. Other
/// apostrophes, such as in "'90s party", are kept.
String unsanitizeCsvField(String entry) {
  return entry.startsWith("'") && _looksLikeCsvFormula(entry)
      ? entry.substring(1)
      : entry;
}

Map<String, String> createRowOutput(
  TransactionWithCategory transactionWithCategory,
  Map<String, String Function(TransactionWithCategory)> lookups,
) {
  Map<String, String> output = {};
  for (String key in lookups.keys) {
    output[key] = sanitizeCsvField(lookups[key]!(transactionWithCategory));
  }
  return output;
}

String cleanFileNameString(String inputString) {
  final invalidChars = [
    ' ',
    '\\',
    '/',
    '?',
    '%',
    '*',
    ':',
    '|',
    '"',
    '<',
    '>',
    '.'
  ];

  for (var char in invalidChars) {
    inputString = inputString.replaceAll(char, '-');
  }

  // Trim any leading or trailing hyphens
  inputString = inputString.trim().replaceAll(RegExp('^-+|-+\$'), '');

  return inputString;
}

/// Writes the transactions returned by [getTransactions] to a CSV file, in the
/// order they are returned. [dateTimeRange] is only used to name the file.
Future<void> exportTransactionsToCSV({
  required BuildContext boxContext,
  required DateTimeRange? dateTimeRange,
  required Future<List<TransactionWithCategory>> Function() getTransactions,
}) async {
  await openLoadingPopupTryCatch(() async {
    List<Map<String, String>> output = [];
    List<TransactionWithCategory> transactions = await getTransactions();
    if (transactions.length <= 0) {
      openSnackbar(SnackbarMessage(
        title: "no-transactions-within-time-range".tr().capitalizeFirstofEach,
        icon: appStateSettings["outlinedIcons"]
            ? Icons.warning_outlined
            : Icons.warning_rounded,
      ));
      return;
    }
    for (TransactionWithCategory transactionWithCategory in transactions) {
      Map<
          String,
          String Function(
              TransactionWithCategory transactionWithCategory)> lookups = {
        "account": (transactionWithCategory) =>
            transactionWithCategory.wallet?.name ?? "",
        "amount": (transactionWithCategory) =>
            transactionWithCategory.transaction.amount.toString(),
        "currency": (transactionWithCategory) =>
            (transactionWithCategory.wallet?.currency ?? "").allCaps,
        "title": (transactionWithCategory) =>
            transactionWithCategory.transaction.name,
        "note": (transactionWithCategory) =>
            transactionWithCategory.transaction.note,
        "date": (transactionWithCategory) =>
            transactionWithCategory.transaction.dateCreated.toString(),
        "income": (transactionWithCategory) =>
            transactionWithCategory.transaction.income.toString(),
        "type": (transactionWithCategory) =>
            transactionWithCategory.transaction.type.toString(),
        "category name": (transactionWithCategory) =>
            transactionWithCategory.category.name,
        "subcategory name": (transactionWithCategory) =>
            transactionWithCategory.subCategory?.name ?? "",
        "color": (transactionWithCategory) =>
            transactionWithCategory.category.colour ?? "",
        "icon": (transactionWithCategory) =>
            transactionWithCategory.category.iconName ?? "",
        "emoji": (transactionWithCategory) =>
            transactionWithCategory.category.emojiIconName ?? "",
        "budget": (transactionWithCategory) =>
            transactionWithCategory.budget?.name ?? "",
        "objective": (transactionWithCategory) =>
            transactionWithCategory.objective?.name ?? "",
        "paid": (transactionWithCategory) =>
            transactionWithCategory.transaction.paid.toString(),
      };
      Map<String, String> outMap =
          createRowOutput(transactionWithCategory, lookups);

      output.add(outMap);
    }

    List<List<dynamic>> csvData = [];
    csvData.add(output.first.keys.toList()); // Add first row headers
    csvData.addAll(output.map((map) => map.values.toList()));
    // print(csvData);
    String csv = ListToCsvConverter().convert(csvData);

    String fileName;
    if (dateTimeRange != null) {
      fileName = "cashew-" +
          (DateTime.now().millisecondsSinceEpoch).toString() +
          "-" +
          dateTimeRange.start.year.toString() +
          "-" +
          dateTimeRange.start.month.toString() +
          "-" +
          dateTimeRange.start.day.toString() +
          "-to-" +
          dateTimeRange.end.year.toString() +
          "-" +
          dateTimeRange.end.month.toString() +
          "-" +
          dateTimeRange.end.day.toString() +
          ".csv";
    } else {
      fileName =
          "cashew-" + cleanFileNameString(DateTime.now().toString()) + ".csv";
    }

    await saveCSV(boxContext: boxContext, csv: csv, fileName: fileName);
  });
}

class ExportCSV extends StatelessWidget {
  const ExportCSV({super.key});

  Future exportCSV({
    required BuildContext boxContext,
    required DateTimeRange? dateTimeRange,
    required List<String>? selectedWalletPks,
  }) async {
    await exportTransactionsToCSV(
      boxContext: boxContext,
      dateTimeRange: dateTimeRange,
      getTransactions: () => database
          .getAllTransactionsWithCategoryWalletBudgetObjectiveSubCategory(
        (tbl) =>
            database.onlyShowBasedOnWalletFks(tbl, selectedWalletPks) &
            tbl.paid.equals(true) &
            database.onlyShowBasedOnTimeRange(
              tbl,
              dateTimeRange?.start,
              dateTimeRange?.end,
              null,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Builder(builder: (boxContext) {
      return SettingsContainer(
        onTap: () async {
          await openBottomSheet(
            context,
            PopupFramework(
              title: "export-csv".tr(),
              hasPadding: false,
              child: ExportCSVPopup(
                exportCSV: exportCSV,
                boxContext: boxContext,
              ),
            ),
          );
        },
        title: "export-csv".tr(),
        icon: appStateSettings["outlinedIcons"]
            ? Icons.file_present_outlined
            : Icons.file_present_rounded,
      );
    });
  }
}

class ExportCSVPopup extends StatefulWidget {
  const ExportCSVPopup(
      {required this.exportCSV, required this.boxContext, super.key});
  final Function({
    required BuildContext boxContext,
    required DateTimeRange? dateTimeRange,
    required List<String>? selectedWalletPks,
  }) exportCSV;
  final BuildContext boxContext;

  @override
  State<ExportCSVPopup> createState() => _ExportCSVPopupState();
}

class _ExportCSVPopupState extends State<ExportCSVPopup> {
  List<String>? selectedWallets;
  @override
  void initState() {
    selectedWallets = sharedPreferences.getStringList("exportCSVWalletList");
    if (selectedWallets?.isEmpty == true) selectedWallets = null;
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (appStateSettings["showExtraInfoText"] != false)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: 15),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 18),
              child: StatusBox(
                title: "export-csv-warning".tr(),
                description: "export-csv-warning-description".tr(),
                color: Colors.orange,
                padding: EdgeInsetsDirectional.zero,
                smallIcon: appStateSettings["outlinedIcons"]
                    ? Icons.warning_outlined
                    : Icons.warning_rounded,
              ),
            ),
          ),
        WalletChipSelector(
          expand:
              Provider.of<AllWallets>(context, listen: false).list.length > 1,
          onSelected: (selected) {
            selectedWallets = selected;
            sharedPreferences.setStringList(
                "exportCSVWalletList", selected ?? []);
          },
          initiallySelectedWalletFks: selectedWallets,
        ),
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 18),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButtonStacked(
                  text: "all-time".tr().capitalizeFirstofEach,
                  iconData: appStateSettings["outlinedIcons"]
                      ? Icons.calendar_month_outlined
                      : Icons.calendar_month_rounded,
                  onTap: () async {
                    popRoute(context);
                    await widget.exportCSV(
                      boxContext: widget.boxContext,
                      dateTimeRange: null,
                      selectedWalletPks: selectedWallets,
                    );
                  },
                ),
              ),
              SizedBox(width: 15),
              Expanded(
                child: OutlinedButtonStacked(
                  text: "date-range".tr().capitalizeFirstofEach,
                  iconData: appStateSettings["outlinedIcons"]
                      ? Icons.date_range_outlined
                      : Icons.date_range_rounded,
                  onTap: () async {
                    popRoute(context);
                    DateTimeRangeOrAllTime? dateRange =
                        await showCustomDateRangePicker(
                      context,
                      null,
                      initialEntryMode: DatePickerEntryMode.calendarOnly,
                      allTimeButton: false,
                    );
                    if (dateRange.dateTimeRange == null) {
                      openSnackbar(
                        SnackbarMessage(
                          icon: appStateSettings["outlinedIcons"]
                              ? Icons.event_busy_outlined
                              : Icons.event_busy_rounded,
                          title: "date-not-selected".tr(),
                        ),
                      );
                    } else {
                      await widget.exportCSV(
                        boxContext: widget.boxContext,
                        dateTimeRange: dateRange.dateTimeRange,
                        selectedWalletPks: selectedWallets,
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
