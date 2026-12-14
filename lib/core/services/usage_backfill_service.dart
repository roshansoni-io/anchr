/*
 *
 *  * Copyright (c) 2026 Roshan Soni (https://github.com/roshansoni-io/Mindful)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:drift/drift.dart';
import 'package:mindful/core/database/app_database.dart';
import 'package:mindful/core/extensions/ext_date_time.dart';
import 'package:mindful/core/services/drift_db_service.dart';
import 'package:mindful/core/services/method_channel_service.dart';
import 'package:mindful/core/utils/date_time_utils.dart';
import 'package:mindful/models/usage_model.dart';

/// Shared service for backfilling missing daily app usage from Android's
/// 10-day UsageStats retention window into the local database.
class UsageBackfillService {
  UsageBackfillService._();

  static final UsageBackfillService instance = UsageBackfillService._();

  static const int maxRetentionDays = 10;

  final Map<DateTime, Future<Map<String, UsageModel>>> _inFlight = {};

  /// Returns true when [day] is a past day within Android's retention window.
  bool isEligibleForBackfill(DateTime day) {
    final daysAgo = dateToday.calendarDaysSince(day);
    return daysAgo > 0 && daysAgo <= maxRetentionDays;
  }

  /// Fetches usage for [day] from native UsageStats and persists it idempotently.
  /// Concurrent calls for the same day share one in-flight request.
  Future<Map<String, UsageModel>> backfillDay(DateTime day) {
    final normalizedDay = day.dateOnly;
    if (!isEligibleForBackfill(normalizedDay)) {
      return Future.value(const {});
    }

    return _inFlight.putIfAbsent(normalizedDay, () async {
      try {
        final fetched =
            await MethodChannelService.instance.fetchAppsUsageForInterval(
          start: normalizedDay,
          end: normalizedDay.addCalendarDays(1),
        );

        if (fetched.isNotEmpty) {
          final companions = fetched.entries
              .map(
                (e) => AppUsageTableCompanion(
                  date: Value(normalizedDay),
                  packageName: Value(e.key),
                  screenTime: Value(e.value.screenTime),
                  mobileData: Value(e.value.mobileData),
                  wifiData: Value(e.value.wifiData),
                ),
              )
              .toList();

          await DriftDbService.instance.driftDb.dynamicRecordsDao
              .insertBatchAppUsages(companions);
        }

        return fetched;
      } finally {
        _inFlight.remove(normalizedDay);
      }
    });
  }
}
