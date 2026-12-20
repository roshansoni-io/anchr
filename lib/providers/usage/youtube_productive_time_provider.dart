/*
 *
 *  * Copyright (c) 2026 anchr (https://github.com/roshansoni-io/anchr)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/core/extensions/ext_date_time.dart';
import 'package:mindful/core/services/method_channel_service.dart';
import 'package:mindful/core/utils/date_time_utils.dart';

/// YouTube productive watch time (seconds) grouped by day and package for [range].
final youtubeProductiveWeeklyTimeProvider = FutureProvider.family<
    Map<DateTime, Map<String, int>>, DateTimeRange>(
  (ref, range) =>
      MethodChannelService.instance.getYoutubeProductiveScreenTimeByDay(
    start: range.start,
    end: range.end,
  ),
);

/// Per-package YouTube productive watch time (seconds) for [day].
final youtubeProductiveDayTimeProvider =
    Provider.family<Map<String, int>, DateTime>((ref, day) {
  final weekly =
      ref.watch(youtubeProductiveWeeklyTimeProvider(day.weekRange)).valueOrNull;
  return weekly?[day.dateOnly] ?? const <String, int>{};
});

/// Total YouTube productive watch time (seconds) for today across all YouTube clients.
final todayYoutubeProductiveTotalSecProvider = Provider<int>((ref) {
  final todayMap = ref.watch(youtubeProductiveDayTimeProvider(dateToday));
  return todayMap.values.fold<int>(0, (sum, secs) => sum + secs);
});
