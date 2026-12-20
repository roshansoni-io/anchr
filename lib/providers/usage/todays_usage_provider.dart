import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/core/services/method_channel_service.dart';
import 'package:mindful/core/utils/date_time_utils.dart';
import 'package:mindful/models/usage_model.dart';
import 'package:mindful/providers/shared_unique_data_provider.dart';

String _excludedAppsKey(List<String> excludedApps) =>
    excludedApps.join('\u0000');

List<String> _excludedAppsFromKey(String key) =>
    key.isEmpty ? const [] : key.split('\u0000');

/// Full usage (screen time + network) for today. Used by Statistics & others.
final todaysAppsUsageProvider = StateNotifierProvider<TodaysUsageNotifier,
    AsyncValue<Map<String, UsageModel>>>(
  (ref) => TodaysUsageNotifier(
    ref.watch(sharedUniqueDataProvider
        .select((v) => _excludedAppsKey(v.excludedApps))),
  ),
);

/// Fast screen-time-only usage for today. Used by the Focus screen-time card
/// so the category bar appears without waiting for slow network queries.
final todaysScreenTimeUsageProvider = StateNotifierProvider<
    TodaysScreenTimeUsageNotifier, AsyncValue<Map<String, int>>>(
  (ref) => TodaysScreenTimeUsageNotifier(
    ref.watch(sharedUniqueDataProvider
        .select((v) => _excludedAppsKey(v.excludedApps))),
  ),
);

class TodaysUsageNotifier
    extends StateNotifier<AsyncValue<Map<String, UsageModel>>> {
  late final List<String> _excludedApps;

  TodaysUsageNotifier(String excludedAppsKey) : super(const AsyncLoading()) {
    _excludedApps = _excludedAppsFromKey(excludedAppsKey);
    refreshTodaysUsage();
  }

  /// Fetches and updates apps usage for today.
  Future<void> refreshTodaysUsage({bool resetState = false}) async {
    /// Set to loading if already loaded
    if (resetState) state = const AsyncLoading();

    final usageMap =
        await MethodChannelService.instance.fetchAppsUsageForInterval(
      start: dateToday,
      end: DateTime.now(),
    );

    usageMap.removeWhere((k, v) => _excludedApps.contains(k));
    if (mounted) state = AsyncData(usageMap);
  }
}

class TodaysScreenTimeUsageNotifier
    extends StateNotifier<AsyncValue<Map<String, int>>> {
  late final List<String> _excludedApps;

  TodaysScreenTimeUsageNotifier(String excludedAppsKey)
      : super(const AsyncLoading()) {
    _excludedApps = _excludedAppsFromKey(excludedAppsKey);
    refreshTodaysUsage();
  }

  /// Fetches and updates today's screen-time-only usage.
  Future<void> refreshTodaysUsage({bool resetState = false}) async {
    if (resetState) state = const AsyncLoading();

    final usageMap =
        await MethodChannelService.instance.fetchAppsScreenTimeForInterval(
      start: dateToday,
      end: DateTime.now(),
    );

    usageMap.removeWhere((k, v) => _excludedApps.contains(k));
    if (mounted) state = AsyncData(usageMap);
  }
}
