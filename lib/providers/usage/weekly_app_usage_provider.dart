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
import 'package:mindful/core/services/drift_db_service.dart';
import 'package:mindful/core/utils/date_time_utils.dart';
import 'package:mindful/core/utils/provider_utils.dart';
import 'package:mindful/models/usage_model.dart';
import 'package:mindful/providers/usage/todays_usage_provider.dart';

/// Provides aggregated device usage based on day for current week.
/// This includes screen time, wifi usage, and mobile usage
///
/// Only for the given app
final weeklyAppUsageProvider = NotifierProvider.family<WeeklyAppUsageNotifier,
    Map<DateTime, UsageModel>, (String packageName, DateTimeRange range)>(
  (params) => WeeklyAppUsageNotifier(params.$1, params.$2),
);

class WeeklyAppUsageNotifier extends Notifier<Map<DateTime, UsageModel>> {
  final String packageName;
  final DateTimeRange range;

  WeeklyAppUsageNotifier(this.packageName, this.range);

  @override
  Map<DateTime, UsageModel> build() {
    ref.listen(todaysAppsUsageProvider, (_, next) {
      if (!next.hasValue || !state.containsKey(dateToday)) return;
      final appUsage = next.requireValue[packageName];
      if (appUsage != null) state = {...state, dateToday: appUsage};
    });
    init();
    return generateEmptyWeekUsage(range.start);
  }

  Future<void> init() async {
    final cache = await DriftDbService.instance.driftDb.dynamicRecordsDao
        .fetchWeeklyAppUsage(packageName: packageName, weekRange: range);
    if (!ref.mounted) return;

    /// Only reload todays usage if needed
    final todaysUsage =
        ref.read(todaysAppsUsageProvider).value ?? const <String, UsageModel>{};
    if (cache.containsKey(dateToday) && todaysUsage.containsKey(packageName)) {
      cache[dateToday] = todaysUsage[packageName]!;
    }

    state = cache;
  }
}
