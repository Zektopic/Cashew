import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/struct/transactionSort.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/radioItems.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

/// App bar button that changes the order of a transactions list. The choice is
/// remembered under [settingKey].
class TransactionSortButton extends StatelessWidget {
  const TransactionSortButton({
    required this.settingKey,
    required this.onChanged,
    super.key,
  });
  final String settingKey;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final TransactionSort sort =
        TransactionSort.fromSetting(appStateSettings[settingKey]);
    return IconButton(
      tooltip: "sort-transactions".tr(),
      padding: EdgeInsetsDirectional.all(15 - 8),
      onPressed: () => openBottomSheet(
        context,
        PopupFramework(
          title: "sort-transactions".tr(),
          child: RadioItems<TransactionSort>(
            items: TransactionSort.values,
            initial: sort,
            displayFilter: (item) => item.label.tr(),
            onChanged: (item) async {
              popRoute(context);
              await updateSettings(settingKey, item.name,
                  updateGlobalState: false);
              onChanged();
            },
          ),
        ),
      ),
      icon: SelectedIconForIconButton(
        iconData: appStateSettings["outlinedIcons"]
            ? Icons.swap_vert_outlined
            : Icons.swap_vert_rounded,
        isSelected: sort != TransactionSort.dateNewest,
      ),
    );
  }
}
