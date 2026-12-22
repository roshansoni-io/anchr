/*
 *
 *  * Copyright (c) 2024 Mindful (https://github.com/akaMrNagar/Mindful)
 *  * Author : Pawan Nagar (https://github.com/akaMrNagar)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/core/enums/app_category.dart';
import 'package:mindful/core/services/drift_db_service.dart';
import 'package:mindful/core/services/usage_backfill_service.dart';
import 'package:mindful/core/utils/date_time_utils.dart';
import 'package:mindful/core/utils/provider_utils.dart';
import 'package:mindful/models/usage_model.dart';
import 'package:mindful/providers/apps/app_categories_provider.dart';
import 'package:mindful/providers/apps/apps_info_provider.dart';
import 'package:mindful/providers/apps/distracting_apps_provider.dart';
import 'package:mindful/providers/restrictions/apps_restrictions_provider.dart';
import 'package:mindful/providers/usage/todays_usage_provider.dart';
import 'package:mindful/providers/usage/youtube_productive_time_provider.dart';

/// Provides aggregated weekly device usage optionally filtered by [AppCategory].
/// When category is null, returns the full weekly device usage synchronously.
final weeklyCategoryUsageProvider = FutureProvider.family<
    Map<DateTime, UsageModel>, (DateTimeRange, AppCategory?)>(
  (ref, args) async {
    final (range, category) = args;
    final allWeekly = ref.watch(weeklyDeviceUsageProvider(range));
    if (category == null) return allWeekly;

    final appsMap = ref.watch(appsInfoProvider).value ?? {};
    final restrictions = ref.watch(appsRestrictionsProvider);
    final distractingApps = ref.watch(distractingAppsProvider);
    final knownCategories = ref.watch(appCategoriesProvider).value;
    final todaysUsage = ref.watch(todaysAppsUsageProvider).value ?? {};
    final ytProductiveByDay =
        ref.watch(youtubeProductiveWeeklyTimeProvider(range)).value ?? const {};

    final byDay = await DriftDbService.instance.driftDb.dynamicRecordsDao
        .fetchWeeklyAppsUsageByDay(weekRange: range);

    if (byDay.containsKey(dateToday)) {
      byDay[dateToday] = todaysUsage;
    }

    return byDay.map((day, pkgMap) {
      var dayTotal = const UsageModel();
      final dayYtProductive = ytProductiveByDay[day] ?? const <String, int>{};
      for (final entry in pkgMap.entries) {
        final appCategory = AppCategory.classify(
          packageName: entry.key,
          distractingApps: distractingApps,
          userCategory: restrictions[entry.key]?.category,
          knownCategory: knownCategories?[entry.key],
          androidCategory: appsMap[entry.key]?.category,
        );
        final ytProductive = AppCategory.isYoutubePackage(entry.key)
            ? (dayYtProductive[entry.key] ?? 0)
            : 0;
        if (ytProductive > 0) {
          final split = AppCategory.splitYoutubeScreenTime(
            totalSecs: entry.value.screenTime,
            productiveSecs: ytProductive,
          );
          if (category == AppCategory.productive) {
            dayTotal = dayTotal + UsageModel(screenTime: split.productive);
          } else if (category == AppCategory.distracting) {
            dayTotal = dayTotal + entry.value.copyWith(screenTime: split.distracting);
          }
          continue;
        }
        if (appCategory == category) {
          dayTotal = dayTotal + entry.value;
        }
      }
      return MapEntry(day, dayTotal);
    });
  },
);

/// Provides per-day screen-time totals grouped by [AppCategory] for a week.
final weeklyCategoryBreakdownProvider =
    FutureProvider.family<Map<DateTime, Map<AppCategory, int>>, DateTimeRange>(
  (ref, range) async {
    final allWeekly = ref.watch(weeklyDeviceUsageProvider(range));
    final androidCategories =
        ref.watch(appsCategoryMapProvider).value ?? const <String, int>{};
    final restrictions = ref.watch(appsRestrictionsProvider);
    final distractingApps = ref.watch(distractingAppsProvider);
    final knownCategories = ref.watch(appCategoriesProvider).value;
    final todaysScreenTime =
        ref.watch(todaysScreenTimeUsageProvider).value ?? const <String, int>{};
    final ytProductiveByDay =
        ref.watch(youtubeProductiveWeeklyTimeProvider(range)).value ?? const {};

    final byDay = await DriftDbService.instance.driftDb.dynamicRecordsDao
        .fetchWeeklyAppsUsageByDay(weekRange: range);

    final result = <DateTime, Map<AppCategory, int>>{
      for (final day in allWeekly.keys)
        day: {for (final category in AppCategory.values) category: 0},
    };

    for (final entry in byDay.entries) {
      if (entry.key == dateToday) continue;
      result[entry.key] = AppCategory.aggregateByCategory(
        screenTimeEntries:
            entry.value.entries.map((e) => MapEntry(e.key, e.value.screenTime)),
        androidCategories: androidCategories,
        restrictions: restrictions,
        distractingApps: distractingApps,
        knownCategories: knownCategories,
        youtubeProductiveSecs: ytProductiveByDay[entry.key] ?? const {},
      );
    }

    if (result.containsKey(dateToday)) {
      result[dateToday] = AppCategory.aggregateByCategory(
        screenTimeEntries: todaysScreenTime.entries,
        androidCategories: androidCategories,
        restrictions: restrictions,
        distractingApps: distractingApps,
        knownCategories: knownCategories,
        youtubeProductiveSecs: ytProductiveByDay[dateToday] ?? const {},
      );
    }

    return result;
  },
);

/// Provides aggregated device usage based on day for current week.
/// This includes screen time, wifi usage, and mobile usage
///
/// For all apps on device
final weeklyDeviceUsageProvider = NotifierProvider.family<
    WeeklyDeviceUsageNotifier,
    Map<DateTime, UsageModel>,
    DateTimeRange>(WeeklyDeviceUsageNotifier.new);

class WeeklyDeviceUsageNotifier extends Notifier<Map<DateTime, UsageModel>> {
  final DateTimeRange range;
  bool _didPopulateSuccess = false;
  bool _isPopulating = false;

  WeeklyDeviceUsageNotifier(this.range);

  @override
  Map<DateTime, UsageModel> build() {
    ref.listen(todaysAppsUsageProvider, (_, next) {
      if (!next.hasValue || !state.containsKey(dateToday)) return;
      state = {...state, dateToday: _sumUsage(next.requireValue)};
    });
    refreshUsage();
    return generateEmptyWeekUsage(range.start);
  }

  static UsageModel _sumUsage(Map<String, UsageModel> usageMap) =>
      usageMap.values.fold(const UsageModel(), (prev, e) => prev + e);

  bool _isMissingRecentDay(DateTime day, UsageModel usage) {
    return UsageBackfillService.instance.isEligibleForBackfill(day) &&
        usage.screenTime == 0 &&
        usage.totalData == 0;
  }

  bool _hasMissingRecentDays(Map<DateTime, UsageModel> cache) {
    return cache.entries.any((e) => _isMissingRecentDay(e.key, e.value));
  }

  Future<void> refreshUsage({bool retryBackfill = false}) async {
    if (retryBackfill) {
      _didPopulateSuccess = false;
    }

    final (_, cache) = await DriftDbService.instance.driftDb.dynamicRecordsDao
        .fetchWeeklyDeviceUsage(weekRange: range);
    if (!ref.mounted) return;

    /// Only reload todays usage if needed
    if (cache.containsKey(dateToday)) {
      final todaysUsage =
          ref.read(todaysAppsUsageProvider).value ?? const <String, UsageModel>{};
      cache[dateToday] = _sumUsage(todaysUsage);
    }

    state = cache;
    if (!_didPopulateSuccess &&
        !_isPopulating &&
        _hasMissingRecentDays(cache)) {
      await _populateMissingDaysUsage(cache);
    }
  }

  /// Populates the database with missing app usage history for days in [cache]
  /// within Android's 10-day UsageStats retention window.
  Future<void> _populateMissingDaysUsage(
    Map<DateTime, UsageModel> cache,
  ) async {
    _isPopulating = true;
    var insertedAny = false;

    try {
      for (final entry in cache.entries) {
        if (!ref.mounted) return;
        if (!_isMissingRecentDay(entry.key, entry.value)) continue;
        final usages =
            await UsageBackfillService.instance.backfillDay(entry.key);
        if (usages.isNotEmpty) {
          insertedAny = true;
        }
      }

      if (insertedAny) {
        _didPopulateSuccess = true;
        if (ref.mounted) await refreshUsage();
      }
    } finally {
      _isPopulating = false;
    }
  }
}
