import 'dart:math';

import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/struct/calendarFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/dateDivider.dart';
import 'package:budget/widgets/fab.dart';
import 'package:budget/widgets/fadeIn.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/holdToRevealListener.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/selectedTransactionsAppBar.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/transactionEntries.dart';
import 'package:budget/widgets/transactionEntry/transactionEntry.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  static const String pageId = "Calendar";

  late DateTime selectedDay = DateTime.now().justDay();
  late DateTime month = selectedDay.firstDayOfMonth();
  late Stream<List<Transaction>> monthTransactions = watchMonth();

  Stream<List<Transaction>> watchMonth() {
    return database
        .getTransactionCategoryWithDay(
          month,
          DateTime(month.year, month.month + 1, 0),
          budgetTransactionFilters: null,
          memberTransactionFilters: null,
        )
        .map((list) => [for (final item in list) item.transaction]);
  }

  void setMonth(DateTime newMonth) {
    final DateTime today = DateTime.now().justDay();
    setState(() {
      month = newMonth.firstDayOfMonth();
      // Land on today when returning to the current month
      selectedDay = month == today.firstDayOfMonth() ? today : month;
      monthTransactions = watchMonth();
    });
  }

  void changeMonth(int offset) =>
      setMonth(DateTime(month.year, month.month + offset, 1));

  void openAddTransaction(DateTime day) {
    // Keep the current time, like a transaction added from any other page
    final DateTime now = DateTime.now();
    pushRoute(
      context,
      AddTransactionPage(
        selectedDate: day.copyWith(
            hour: now.hour, minute: now.minute, second: now.second),
        routesToPopAfterDelete: RoutesToPopAfterDelete.None,
      ),
    );
  }

  void onTapDay(DateTime day) {
    if (day == selectedDay) {
      openAddTransaction(day);
    } else {
      setState(() => selectedDay = day);
    }
  }

  @override
  Widget build(BuildContext context) {
    final EdgeInsetsDirectional horizontalPadding =
        EdgeInsetsDirectional.symmetric(
            horizontal: getHorizontalPaddingConstrained(context) + 13);
    return WillPopScope(
      onWillPop: () async {
        if ((globalSelectedID.value[pageId] ?? []).isNotEmpty) {
          globalSelectedID.value[pageId] = [];
          globalSelectedID.notifyListeners();
          return false;
        }
        return true;
      },
      child: PageFramework(
        title: "calendar".tr(),
        listID: pageId,
        dragDownToDismiss: true,
        actions: [
          IconButton(
            tooltip: "today".tr(),
            padding: EdgeInsetsDirectional.all(15),
            onPressed: () => setMonth(DateTime.now()),
            icon: Icon(appStateSettings["outlinedIcons"]
                ? Icons.today_outlined
                : Icons.today_rounded),
          ),
        ],
        floatingActionButton: AnimateFABDelayed(
          fab: AddFAB(
            tooltip: "add-transaction".tr(),
            onTap: () => openAddTransaction(selectedDay),
          ),
        ),
        selectedTransactionsAppBar: SelectedTransactionsAppBar(pageID: pageId),
        slivers: [
          SliverToBoxAdapter(
            child: StreamBuilder<List<Transaction>>(
              stream: monthTransactions,
              builder: (context, snapshot) {
                final Map<DateTime, CalendarDayTotal> totals =
                    getCalendarDayTotals(
                  snapshot.data ?? [],
                  Provider.of<AllWallets>(context),
                );
                double income = 0;
                double expense = 0;
                for (final total in totals.entries) {
                  // The previous month is still here while the new one loads
                  if (total.key.firstDayOfMonth() != month) continue;
                  income += total.value.income;
                  expense += total.value.expense;
                }
                return Column(
                  children: [
                    Padding(
                      padding: horizontalPadding,
                      child:
                          _MonthHeader(month: month, changeMonth: changeMonth),
                    ),
                    TransactionsEntriesSpendingSummary(
                      show: income != 0 || expense != 0,
                      netSpending: income + expense,
                      income: income,
                      expense: expense,
                      dateTimeRange: DateTimeRange(
                        start: month,
                        end: DateTime(month.year, month.month + 1, 0),
                      ),
                    ),
                    GestureDetector(
                      onHorizontalDragEnd: (details) {
                        final double velocity = details.primaryVelocity ?? 0;
                        if (velocity.abs() < 200) return;
                        final bool isRtl =
                            Directionality.of(context).name == "rtl";
                        changeMonth((velocity < 0) != isRtl ? 1 : -1);
                      },
                      child: Padding(
                        padding: horizontalPadding,
                        child: _MonthGrid(
                          month: month,
                          selectedDay: selectedDay,
                          totals: totals,
                          onTapDay: onTapDay,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          SliverToBoxAdapter(child: SizedBox(height: 10)),
          SliverToBoxAdapter(
            child: DateDivider(date: selectedDay),
          ),
          TransactionEntries(
            selectedDay,
            selectedDay,
            listID: pageId,
            renderType: TransactionEntriesRenderType.sliversNotSticky,
            includeDateDivider: false,
            enableFutureTransactionsCollapse: false,
            noResultsMessage: "no-transactions-for".tr() +
                " " +
                getWordedDateShort(selectedDay, lowerCaseTodayTomorrow: true) +
                ".",
            showTotalCashFlow: true,
          ),
          SliverToBoxAdapter(child: SizedBox(height: 75)),
        ],
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({required this.month, required this.changeMonth});
  final DateTime month;
  final void Function(int offset) changeMonth;

  @override
  Widget build(BuildContext context) {
    final MaterialLocalizations localizations =
        MaterialLocalizations.of(context);
    return Row(
      children: [
        IconButton(
          tooltip: localizations.previousMonthTooltip,
          onPressed: () => changeMonth(-1),
          icon: Icon(appStateSettings["outlinedIcons"]
              ? Icons.chevron_left_outlined
              : Icons.chevron_left_rounded),
        ),
        Expanded(
          child: TextFont(
            text: getMonth(month,
                includeYear: month.year != DateTime.now().year),
            textAlign: TextAlign.center,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        IconButton(
          tooltip: localizations.nextMonthTooltip,
          onPressed: () => changeMonth(1),
          icon: Icon(appStateSettings["outlinedIcons"]
              ? Icons.chevron_right_outlined
              : Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.selectedDay,
    required this.totals,
    required this.onTapDay,
  });
  final DateTime month;
  final DateTime selectedDay;
  final Map<DateTime, CalendarDayTotal> totals;
  final void Function(DateTime day) onTapDay;

  @override
  Widget build(BuildContext context) {
    final MaterialLocalizations localizations =
        MaterialLocalizations.of(context);
    final int savedFirstDay =
        int.tryParse(appStateSettings["firstDayOfWeek"].toString()) ?? -1;
    final int firstDayOfWeek = savedFirstDay == -1
        ? localizations.firstDayOfWeekIndex
        : savedFirstDay;
    final List<DateTime?> days = getCalendarMonthDays(month, firstDayOfWeek);

    return HoldToRevealListener(
      builder: (context, isRevealed) => Column(
        children: [
          Row(
            children: [
              for (int i = 0; i < 7; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(vertical: 6),
                    child: TextFont(
                      text: localizations
                          .narrowWeekdays[(firstDayOfWeek + i) % 7],
                      textAlign: TextAlign.center,
                      fontSize: 13,
                      textColor: getColor(context, "textLight"),
                    ),
                  ),
                ),
            ],
          ),
          for (int week = 0; week < days.length; week += 7)
            Row(
              children: [
                for (final DateTime? day in days.sublist(week, week + 7))
                  Expanded(
                    child: day == null
                        ? SizedBox.shrink()
                        : _DayCell(
                            day: day,
                            total: totals[day],
                            isSelected: day == selectedDay,
                            isRevealed: isRevealed,
                            onTap: () => onTapDay(day),
                          ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.total,
    required this.isSelected,
    required this.isRevealed,
    required this.onTap,
  });
  final DateTime day;
  final CalendarDayTotal? total;
  final bool isSelected;
  final bool isRevealed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool isToday = day == DateTime.now().justDay();
    final double net = total?.net ?? 0;
    final String amount = net == 0
        ? ""
        : getWordedNumber(
            context,
            Provider.of<AllWallets>(context),
            net.abs(),
            forceReveal: isRevealed,
          );
    return Semantics(
      button: true,
      onTap: onTap,
      selected: isSelected,
      label: getWordedDate(day, includeMonthDate: true) +
          (amount == ""
              ? ""
              : ", " +
                  (net < 0 ? "outgoing".tr() : "incoming".tr()) +
                  " " +
                  amount),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(1.5),
        child: Tappable(
          onTap: onTap,
          borderRadius: 10,
          color: isSelected
              ? colorScheme.secondaryContainer
              : getColor(context, "lightDarkAccentHeavyLight"),
          child: Container(
            // Two lines of text, so it has to grow with the font size
            height: max(52, MediaQuery.textScalerOf(context).scale(52)),
            padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 2, vertical: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadiusDirectional.circular(10),
              border: Border.all(
                width: 1.5,
                color: isToday ? colorScheme.primary : Colors.transparent,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextFont(
                      text: day.day.toString(),
                      fontSize: 14,
                      fontWeight:
                          isToday ? FontWeight.bold : FontWeight.normal,
                    ),
                    if (total?.hasUnpaid == true)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 3),
                        child: Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: getColor(context, "unPaidUpcoming"),
                          ),
                        ),
                      ),
                  ],
                ),
                if (amount != "")
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: TextFont(
                      text: amount,
                      fontSize: 11.5,
                      maxLines: 1,
                      textColor: getColor(
                          context, net < 0 ? "expenseAmount" : "incomeAmount"),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CalendarPageButton extends StatelessWidget {
  const CalendarPageButton({super.key});

  @override
  Widget build(BuildContext context) {
    return SettingsContainerOpenPage(
      openPage: CalendarPage(),
      title: "calendar".tr(),
      icon: appStateSettings["outlinedIcons"]
          ? Icons.calendar_month_outlined
          : Icons.calendar_month_rounded,
      isOutlined: true,
    );
  }
}
