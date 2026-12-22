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
final todaysAppsUsageProvider =
    AsyncNotifierProvider<TodaysUsageNotifier, Map<String, UsageModel>>(
        TodaysUsageNotifier.new);

/// Fast screen-time-only usage for today. Used by the Focus screen-time card
/// so the category bar appears without waiting for slow network queries.
final todaysScreenTimeUsageProvider =
    AsyncNotifierProvider<TodaysScreenTimeUsageNotifier, Map<String, int>>(
        TodaysScreenTimeUsageNotifier.new);

abstract class _BaseTodaysUsageNotifier<V>
    extends AsyncNotifier<Map<String, V>> {
  List<String> _excludedApps = const [];

  Future<Map<String, V>> fetchRawUsage({
    required DateTime start,
    required DateTime end,
  });

  @override
  Future<Map<String, V>> build() async {
    final excludedAppsKey = ref.watch(sharedUniqueDataProvider
        .select((v) => _excludedAppsKey(v.excludedApps)));
    _excludedApps = _excludedAppsFromKey(excludedAppsKey);
    return _fetchFiltered(_excludedApps);
  }

  Future<Map<String, V>> _fetchFiltered(List<String> excludedApps) async {
    final usageMap = await fetchRawUsage(
      start: dateToday,
      end: DateTime.now(),
    );
    usageMap.removeWhere((k, _) => excludedApps.contains(k));
    return usageMap;
  }

  /// Fetches and updates today's usage.
  Future<void> refreshTodaysUsage({bool resetState = false}) async {
    if (resetState) state = const AsyncLoading();

    final usageMap = await _fetchFiltered(_excludedApps);
    if (ref.mounted) state = AsyncData(usageMap);
  }
}

class TodaysUsageNotifier extends _BaseTodaysUsageNotifier<UsageModel> {
  @override
  Future<Map<String, UsageModel>> fetchRawUsage({
    required DateTime start,
    required DateTime end,
  }) =>
      MethodChannelService.instance.fetchAppsUsageForInterval(
        start: start,
        end: end,
      );
}

class TodaysScreenTimeUsageNotifier extends _BaseTodaysUsageNotifier<int> {
  @override
  Future<Map<String, int>> fetchRawUsage({
    required DateTime start,
    required DateTime end,
  }) =>
      MethodChannelService.instance.fetchAppsScreenTimeForInterval(
        start: start,
        end: end,
      );
}
