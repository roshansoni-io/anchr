/*
 *
 *  * Copyright (c) 2024 Mindful (https://github.com/akaMrNagar/Mindful)
 *  * Author : Pawan Nagar (https://github.com/akaMrNagar)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/core/services/method_channel_service.dart';
import 'package:mindful/models/app_info.dart';

/// A state notifier provider that manages a map of Package and installed Android application's info.
final appsInfoProvider =
    AsyncNotifierProvider<AppsInfoNotifier, Map<String, AppInfo>>(() {
  return AppsInfoNotifier();
});

/// Lightweight package -> Android app category map for fast classification.
/// Unlike [appsInfoProvider], this does not fetch icons or labels.
final appsCategoryMapProvider = FutureProvider<Map<String, int>>((ref) async {
  return MethodChannelService.instance.fetchDeviceAppCategories();
});

class AppsInfoNotifier extends AsyncNotifier<Map<String, AppInfo>> {
  bool _isRefreshing = false;

  @override
  Future<Map<String, AppInfo>> build() async {
    return await _fetchAppsInfo();
  }

  /// Fetches and updates installed Android applications when changed.
  Future<void> refreshAppsInfo() async {
    if (state.isLoading || _isRefreshing) return;
    _isRefreshing = true;
    try {
      final next = await _fetchAppsInfo();
      final current = state.valueOrNull;
      if (current != null &&
          (next.isEmpty && current.isNotEmpty ||
              _appsMapsEqual(current, next))) {
        return;
      }
      state = AsyncData(next);
    } finally {
      _isRefreshing = false;
    }
  }

  static bool _appsMapsEqual(
    Map<String, AppInfo> a,
    Map<String, AppInfo> b,
  ) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      final other = b[entry.key];
      if (other == null) return false;
      final cur = entry.value;
      if (cur.name != other.name ||
          cur.isImpSysApp != other.isImpSysApp ||
          cur.category != other.category ||
          !listEquals(cur.icon, other.icon)) {
        return false;
      }
    }
    return true;
  }

  /// Fetches installed apps info from the device.
  Future<Map<String, AppInfo>> _fetchAppsInfo() async {
    final appsList = await MethodChannelService.instance.fetchDeviceAppsInfo();
    return Map.fromEntries(appsList.map((e) => MapEntry(e.packageName, e)));
  }
}
