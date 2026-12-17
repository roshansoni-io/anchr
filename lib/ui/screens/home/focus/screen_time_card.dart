/*
 *
 *  * Copyright (c) 2026 Roshan Soni (https://github.com/roshansoni-io/anchr)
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
import 'package:mindful/models/app_categories.dart';
import 'package:mindful/providers/apps/app_categories_provider.dart';
import 'package:mindful/providers/apps/apps_info_provider.dart';
import 'package:mindful/providers/apps/distracting_apps_provider.dart';
import 'package:mindful/providers/restrictions/apps_restrictions_provider.dart';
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
    Map<String, int> usageMap,
    Map<String, int> androidCategories,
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
        androidCategory: androidCategories[entry.key],
      );
      totals[category] = (totals[category] ?? 0) + entry.value;
    }

    return totals;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final usageAsync = ref.watch(todaysScreenTimeUsageProvider);
    final androidCategories =
        ref.watch(appsCategoryMapProvider).valueOrNull ?? const <String, int>{};
    final restrictions = ref.watch(appsRestrictionsProvider);
    final distractingApps = ref.watch(distractingAppsProvider);
    final knownCategories = ref.watch(appCategoriesProvider).valueOrNull;
    final usageMap = usageAsync.valueOrNull ?? const <String, int>{};
    final totals = _aggregateByCategory(
      usageMap,
      androidCategories,
      restrictions,
      distractingApps,
      knownCategories,
    );
    final totalSecs = totals.values.fold<int>(0, (sum, secs) => sum + secs);

    return RoundedContainer(
      padding: const EdgeInsets.all(14),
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
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StyledText(
                        Duration(seconds: totalSecs).toTimeShort(context),
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      StyledText(
                        context.locale.screen_time_label,
                        fontSize: 12,
                        isSubtitle: true,
                      ),
                    ],
                  ),
                ),
                Icon(
                  FluentIcons.chevron_right_20_regular,
                  size: 18,
                  color: colorScheme.onSurfaceVariant,
                ),
              ],
            ),
            10.vBox,
            _CategoryBar(totals: totals, totalSecs: totalSecs),
          ],
        ),
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.totals,
    required this.totalSecs,
  });

  final Map<AppCategory, int> totals;
  final int totalSecs;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    if (totalSecs <= 0) {
      return Container(
        width: double.infinity,
        height: 6,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(3),
        ),
      );
    }

    final categories = AppCategory.values
        .where((category) => (totals[category] ?? 0) > 0)
        .toList();

    return SizedBox(
      height: 6,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < categories.length; i++) ...[
            if (i > 0) 6.hBox,
            Expanded(
              flex: totals[categories[i]]!,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: categories[i].color(colorScheme),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
