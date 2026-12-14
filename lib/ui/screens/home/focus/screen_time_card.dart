/*
 *
 *  * Copyright (c) 2026 Roshan Soni (https://github.com/roshansoni-io/Mindful)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/core/database/app_database.dart';
import 'package:mindful/core/enums/app_category.dart';
import 'package:mindful/core/enums/default_home_tab.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_duration.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/models/app_info.dart';
import 'package:mindful/models/app_categories.dart';
import 'package:mindful/models/usage_model.dart';
import 'package:mindful/providers/apps/app_categories_provider.dart';
import 'package:mindful/providers/apps/apps_info_provider.dart';
import 'package:mindful/providers/focus/focus_mode_provider.dart';
import 'package:mindful/providers/restrictions/apps_restrictions_provider.dart';
import 'package:mindful/providers/restrictions/bedtime_provider.dart';
import 'package:mindful/providers/usage/todays_apps_usage_provider.dart';
import 'package:mindful/ui/common/rounded_container.dart';
import 'package:mindful/ui/common/styled_text.dart';
import 'package:mindful/ui/controllers/tab_controller_provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Compact summary card showing today's total screen time broken down across
/// app categories. Tapping navigates to the Statistics tab.
class ScreenTimeCard extends ConsumerWidget {
  const ScreenTimeCard({super.key});

  Map<AppCategory, int> _aggregateByCategory(
    Map<String, UsageModel> usageMap,
    Map<String, AppInfo> appsMap,
    Map<String, AppRestriction> restrictions,
    Set<String> distractingApps,
    AppCategories? knownCategories,
  ) {
    final totals = {for (final category in AppCategory.values) category: 0};

    for (final entry in usageMap.entries) {
      final category = AppCategory.classify(
        packageName: entry.key,
        distractingApps: distractingApps,
        userCategory: restrictions[entry.key]?.category,
        knownCategory: knownCategories?[entry.key],
        androidCategory: appsMap[entry.key]?.category,
      );
      totals[category] = (totals[category] ?? 0) + entry.value.screenTime;
    }

    return totals;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final usageAsync = ref.watch(todaysAppsUsageProvider);
    final appsMap =
        ref.watch(appsInfoProvider).valueOrNull ?? const <String, AppInfo>{};
    final restrictions = ref.watch(appsRestrictionsProvider);
    final focusDistracting = ref.watch(
      focusModeProvider.select((v) => v.focusProfile.distractingApps),
    );
    final bedtimeDistracting = ref.watch(
      bedtimeScheduleProvider.select((v) => v.distractingApps),
    );

    final distractingApps = {...focusDistracting, ...bedtimeDistracting};
    final knownCategories = ref.watch(appCategoriesProvider).valueOrNull;
    final usageMap = usageAsync.valueOrNull ?? const <String, UsageModel>{};
    final totals = _aggregateByCategory(
      usageMap,
      appsMap,
      restrictions,
      distractingApps,
      knownCategories,
    );
    final totalSecs = totals.values.fold<int>(0, (sum, secs) => sum + secs);

    return RoundedContainer(
      padding: const EdgeInsets.all(18),
      circularRadius: 20,
      onPressed: () => TabControllerProvider.maybeOf(context)
          ?.animateToTab(DefaultHomeTab.statistics.index),
      child: Skeletonizer(
        enabled: usageAsync.isLoading,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  FluentIcons.phone_screen_time_20_regular,
                  size: 18,
                  color: colorScheme.primary,
                ),
                8.hBox,
                Expanded(
                  child: StyledText(
                    context.locale.screen_time_label,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                StyledText(
                  Duration(seconds: totalSecs).toTimeShort(context),
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
                4.hBox,
                Icon(
                  FluentIcons.chevron_right_20_regular,
                  size: 18,
                  color: colorScheme.onSurfaceVariant,
                ),
              ],
            ),
            12.vBox,
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 10,
                child: totalSecs <= 0
                    ? ColoredBox(color: colorScheme.surfaceContainerHighest)
                    : Row(
                        children: [
                          for (final category in AppCategory.values)
                            if ((totals[category] ?? 0) > 0)
                              Expanded(
                                flex: totals[category]!,
                                child: ColoredBox(
                                  color: category.color(colorScheme),
                                ),
                              ),
                        ],
                      ),
              ),
            ),
            12.vBox,
            Row(
              children: [
                for (var i = 0; i < AppCategory.values.length; i++) ...[
                  if (i > 0) 8.hBox,
                  Expanded(
                    child: _CategoryLegendItem(
                      color: AppCategory.values[i].color(colorScheme),
                      label: AppCategory.values[i].label(context),
                      durationText: Duration(
                        seconds: totals[AppCategory.values[i]] ?? 0,
                      ).toTimeShort(context),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryLegendItem extends StatelessWidget {
  const _CategoryLegendItem({
    required this.color,
    required this.label,
    required this.durationText,
  });

  final Color color;
  final String label;
  final String durationText;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        6.hBox,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StyledText(
                label,
                fontSize: 11,
                isSubtitle: true,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              StyledText(
                durationText,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
