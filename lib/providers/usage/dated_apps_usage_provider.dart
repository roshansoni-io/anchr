import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/core/extensions/ext_date_time.dart';
import 'package:mindful/core/services/drift_db_service.dart';
import 'package:mindful/core/services/usage_backfill_service.dart';
import 'package:mindful/core/utils/date_time_utils.dart';
import 'package:mindful/models/usage_model.dart';
import 'package:mindful/providers/usage/todays_apps_usage_provider.dart';
import 'package:mindful/providers/usage/weekly_device_usage_provider.dart';

/// A future provider that manages a map of Package and its usage for the selected day.
final appsUsageProvider =
    FutureProvider.family<Map<String, UsageModel>, DateTime>(
  (ref, selectedDay) async {
    if (selectedDay == dateToday) {
      return ref.watch(todaysAppsUsageProvider).value ?? {};
    }

    final dao = DriftDbService.instance.driftDb.dynamicRecordsDao;
    final cached = await dao.fetchDatedAppsUsage(selectedDay: selectedDay);
    if (cached.isNotEmpty ||
        !UsageBackfillService.instance.isEligibleForBackfill(selectedDay)) {
      return cached;
    }

    final fetched =
        await UsageBackfillService.instance.backfillDay(selectedDay);
    if (fetched.isNotEmpty) {
      ref.invalidate(weeklyDeviceUsageProvider(selectedDay.weekRange));
    }

    return fetched;
  },
);
