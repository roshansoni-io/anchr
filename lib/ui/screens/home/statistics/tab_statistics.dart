/*
 *
 *  * Copyright (c) 2024 Mindful (https://github.com/akaMrNagar/Mindful)
 *  * Author : Pawan Nagar (https://github.com/akaMrNagar)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'dart:async';

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/core/enums/app_category.dart';
import 'package:mindful/core/enums/usage_type.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_date_time.dart';
import 'package:mindful/core/extensions/ext_duration.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/core/extensions/ext_widget.dart';
import 'package:mindful/config/app_constants.dart';
import 'package:mindful/core/utils/date_time_utils.dart';
import 'package:mindful/core/utils/provider_utils.dart';
import 'package:mindful/models/usage_filter_model.dart';
import 'package:mindful/models/usage_model.dart';
import 'package:mindful/providers/apps/app_categories_provider.dart';
import 'package:mindful/providers/apps/distracting_apps_provider.dart';
import 'package:mindful/providers/restrictions/apps_restrictions_provider.dart';
import 'package:mindful/providers/usage/weekly_device_usage_provider.dart';
import 'package:mindful/providers/apps/apps_info_provider.dart';
import 'package:mindful/providers/apps/filtered_packages_provider.dart';
import 'package:mindful/providers/usage/todays_usage_provider.dart';
import 'package:mindful/providers/usage/youtube_productive_time_provider.dart';
import 'package:mindful/ui/common/default_list_tile.dart';
import 'package:mindful/ui/common/default_refresh_indicator.dart';
import 'package:mindful/ui/common/content_section_header.dart';
import 'package:mindful/ui/common/empty_list_indicator.dart';
import 'package:mindful/ui/common/filter_pill.dart';
import 'package:mindful/ui/common/rounded_container.dart';
import 'package:mindful/ui/common/sliver_implicitly_animated_list.dart';
import 'package:mindful/ui/common/sliver_usage_chart_panel.dart';
import 'package:mindful/ui/common/sliver_usage_cards.dart';
import 'package:mindful/ui/common/sliver_tabs_bottom_padding.dart';
import 'package:mindful/ui/common/styled_text.dart';
import 'package:mindful/ui/screens/home/statistics/application_tile.dart';
import 'package:mindful/ui/common/sliver_shimmer_list.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:sliver_tools/sliver_tools.dart';

class TabStatistics extends ConsumerStatefulWidget {
  const TabStatistics({
    super.key,
  });

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _TabStatisticsState();
}

class _TabStatisticsState extends ConsumerState<TabStatistics> {
  UsageFilterModel _filter = UsageFilterModel.constant(includeAll: false);
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    /// Aggregated usage for whole week, filtered by category when selected
    final weeklyUsages = _filter.category == null
        ? ref.watch(weeklyDeviceUsageProvider(_filter.selectedWeek))
        : ref
                .watch(
                  weeklyCategoryUsageProvider(
                    (_filter.selectedWeek, _filter.category),
                  ),
                )
                .valueOrNull ??
            generateEmptyWeekUsage(_filter.selectedDay);

    final categoryBreakdown = ref
            .watch(weeklyCategoryBreakdownProvider(_filter.selectedWeek))
            .valueOrNull ??
        {
          if (weeklyUsages.containsKey(dateToday))
            dateToday: AppCategory.aggregateByCategory(
              screenTimeEntries:
                  (ref.watch(todaysScreenTimeUsageProvider).valueOrNull ??
                          const <String, int>{})
                      .entries,
              androidCategories:
                  ref.watch(appsCategoryMapProvider).valueOrNull ??
                      const <String, int>{},
              restrictions: ref.watch(appsRestrictionsProvider),
              distractingApps: ref.watch(distractingAppsProvider),
              knownCategories: ref.watch(appCategoriesProvider).valueOrNull,
              youtubeProductiveSecs: ref
                      .watch(youtubeProductiveWeeklyTimeProvider(
                          _filter.selectedWeek))
                      .valueOrNull?[dateToday] ??
                  const {},
            ),
        };

    /// Filtered and sorted apps based on usage type and day of this week
    final filteredApps = ref.watch(filteredPackagesProvider(_filter));

    return DefaultRefreshIndicator(
      onRefresh: () async {
        setState(() => _isLoading = true);

        /// Refresh apps info, today's usage, and retry weekly backfill if needed
        ref.read(appsInfoProvider.notifier).refreshAppsInfo();
        ref.invalidate(appsCategoryMapProvider);
        ref.invalidate(
          youtubeProductiveWeeklyTimeProvider(_filter.selectedWeek),
        );
        unawaited(
          ref.read(todaysScreenTimeUsageProvider.notifier).refreshTodaysUsage(),
        );
        await ref.read(todaysAppsUsageProvider.notifier).refreshTodaysUsage();
        await ref
            .read(weeklyDeviceUsageProvider(_filter.selectedWeek).notifier)
            .refreshUsage(retryBackfill: true);

        if (!mounted) return;
        setState(() => _isLoading = false);
      },
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          /// Usage type selector and usage info card
          SliverSkeletonizer.zone(
            enabled: _isLoading,
            child: SliverUsageCards(
              usageType: _filter.usageType,
              usage: weeklyUsages[_filter.selectedDay] ?? const UsageModel(),
              onUsageTypeChanged: (type) => setState(
                () => _filter = _filter.copyWith(usageType: type),
              ),
            ),
          ),

          20.vSliverBox,

          /// Usage bar chart and selected day changer
          SliverUsageChartPanel(
            selectedDay: _filter.selectedDay,
            selectedWeek: _filter.selectedWeek,
            usageType: _filter.usageType,
            barChartData: _isLoading
                ? generateEmptyWeekUsage(_filter.selectedDay)
                : weeklyUsages,
            categoryData: _isLoading || _filter.usageType != UsageType.screenUsage
                ? null
                : _filter.category == null
                    ? categoryBreakdown
                    : AppCategory.singleCategoryWeek(
                        weeklyUsages,
                        _filter.category!,
                      ),
            onDayOfWeekChanged: (day) =>
                setState(() => _filter = _filter.copyWith(selectedDay: day)),
            onWeekChanged: (day) => setState(
                () => _filter = _filter.copyWith(selectedWeek: day.weekRange)),
          ),

          if (_filter.usageType == UsageType.screenUsage) ...[
            12.vSliverBox,
            _CategoryUsageStats(
              totals: categoryBreakdown[_filter.selectedDay] ?? const {},
              selectedCategory: _filter.category,
            ).sliver,
          ],

          12.vSliverBox,

          Row(
            children: [
              ContentSectionHeader(
                title: context.locale.most_used_apps_heading,
              ),

              const Spacer(),

              /// Current day
              ContentSectionHeader(
                title: _filter.selectedDay.dateString(context),
              ),
            ],
          ).sliver,

          /// Category filter pills (All / Productive / Distracting / Others)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                FilterPill(
                  label: context.locale.filter_all_label,
                  isSelected: _filter.category == null,
                  onPressed: () => setState(
                    () => _filter = _filter.copyWith(clearCategory: true),
                  ),
                ),
                for (final category in AppCategory.values) ...[
                  8.hBox,
                  FilterPill(
                    label: category.label(context),
                    dotColor: category.color(Theme.of(context).colorScheme),
                    isSelected: _filter.category == category,
                    onPressed: () => setState(
                      () => _filter = _filter.category == category
                          ? _filter.copyWith(clearCategory: true)
                          : _filter.copyWith(category: category),
                    ),
                  ),
                ],
              ],
            ),
          ).sliver,

          /// Most used apps list
          SliverAnimatedSwitcher(
            duration: AppConstants.defaultAnimDuration,
            switchInCurve: AppConstants.defaultCurve,
            switchOutCurve: AppConstants.defaultCurve.flipped,
            child: filteredApps.isLoading
                ? const SliverShimmerList(includeSubtitle: true)
                : (filteredApps.value?.isEmpty ?? true)
                    ? EmptyListIndicator(
                        info: context.locale.statistics_empty_apps_hint,
                      ).sliver
                    : SliverImplicitlyAnimatedList<String>(
                        items: filteredApps.value ?? [],
                        animationDurationMultiplier: 1.5,
                        keyBuilder: (item) => item,
                        itemBuilder: (context, i, package, itemPosition) =>
                            ApplicationTile(
                          packageName: package,
                          usageType: _filter.usageType,
                          selectedDay: _filter.selectedDay,
                          selectedCategory: _filter.category,
                          position: itemPosition,
                        ),
                      ),
          ),

          20.vSliverBox,

          /// Show all apps button
          if (!_filter.includeAll && filteredApps.hasValue)
            DefaultListTile(
              isPrimary: true,
              leading: const Icon(FluentIcons.select_all_off_20_regular),
              titleText: context.locale.show_all_apps_tile_title,
              trailing: const Icon(FluentIcons.chevron_down_20_filled),
              onPressed: () => setState(
                () => _filter = _filter.copyWith(includeAll: true),
              ),
            ).sliver,

          const SliverTabsBottomPadding(),
        ],
      ),
    );
  }
}

class _CategoryUsageStats extends StatelessWidget {
  const _CategoryUsageStats({
    required this.totals,
    required this.selectedCategory,
  });

  final Map<AppCategory, int> totals;
  final AppCategory? selectedCategory;

  @override
  Widget build(BuildContext context) {
    final categories =
        selectedCategory == null ? AppCategory.values : [selectedCategory!];

    return RoundedContainer(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          for (var i = 0; i < categories.length; i++) ...[
            if (i > 0) 12.hBox,
            Expanded(
              child: _CategoryStatItem(
                category: categories[i],
                durationSecs: totals[categories[i]] ?? 0,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CategoryStatItem extends StatelessWidget {
  const _CategoryStatItem({
    required this.category,
    required this.durationSecs,
  });

  final AppCategory category;
  final int durationSecs;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: category.color(colorScheme),
            shape: BoxShape.circle,
          ),
        ),
        8.hBox,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StyledText(
                category.label(context),
                fontSize: 12,
                isSubtitle: true,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              2.vBox,
              StyledText(
                Duration(seconds: durationSecs).toTimeShort(context),
                fontSize: 15,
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
