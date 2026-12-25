import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/editHomePage.dart';
import 'package:budget/pages/upcomingOverdueTransactionsPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/openContainerNavigation.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:timer_builder/timer_builder.dart';

/// Points at transactions that are past due. Hidden when there are none, and
/// when the overdue section of the home page already shows them.
class HomePageOverdueBanner extends StatelessWidget {
  const HomePageOverdueBanner({super.key});

  @override
  Widget build(BuildContext context) {
    if (appStateSettings["showOverdueBanner"] == false ||
        isHomeScreenSectionEnabled(context, "showOverdueUpcoming")) {
      return SizedBox.shrink();
    }
    // The query compares against the time it was created, so renew it
    return TimerBuilder.periodic(Duration(minutes: 1), builder: (context) {
      return StreamBuilder<TotalWithCount?>(
        stream: database.watchTotalWithCountOfUpcomingOverdue(
          allWallets: Provider.of<AllWallets>(context),
          isOverdueTransactions: true,
        ),
        builder: (context, snapshot) {
          final int count = snapshot.data?.count ?? 0;
          final double borderRadius =
              getPlatform() == PlatformOS.isIOS ? 10 : 15;
          final Color color = getColor(context, "unPaidOverdue");
          return AnimatedExpanded(
            expand: count > 0,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                  start: 13, end: 13, bottom: 13),
              child: OpenContainerNavigation(
                borderRadius: borderRadius,
                openPage: UpcomingOverdueTransactions(overdueTransactions: true),
                button: (openContainer) => Tappable(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: borderRadius,
                  onTap: () => openContainer(),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 15, vertical: 12),
                    child: Row(
                      children: [
                        Icon(
                          appStateSettings["outlinedIcons"]
                              ? Icons.event_busy_outlined
                              : Icons.event_busy_rounded,
                          color: color,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: TextFont(
                            text: count.toString() +
                                " " +
                                (count == 1
                                    ? "overdue-transaction".tr()
                                    : "overdue-transactions".tr()),
                            fontSize: 16,
                            maxLines: 2,
                          ),
                        ),
                        Icon(
                          appStateSettings["outlinedIcons"]
                              ? Icons.chevron_right_outlined
                              : Icons.chevron_right_rounded,
                          color: color,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
    });
  }
}

class OverdueBannerSetting extends StatelessWidget {
  const OverdueBannerSetting({super.key});

  @override
  Widget build(BuildContext context) {
    return SettingsContainerSwitch(
      title: "overdue-banner".tr(),
      description: "overdue-banner-description".tr(),
      initialValue: appStateSettings["showOverdueBanner"] != false,
      onSwitched: (value) {
        updateSettings("showOverdueBanner", value,
            updateGlobalState: false, pagesNeedingRefresh: [0]);
      },
      icon: appStateSettings["outlinedIcons"]
          ? Icons.event_busy_outlined
          : Icons.event_busy_rounded,
    );
  }
}
