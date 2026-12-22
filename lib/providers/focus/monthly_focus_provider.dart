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
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/core/database/daos/dynamic_records_dao.dart';
import 'package:mindful/core/services/drift_db_service.dart';
import 'package:mindful/core/utils/date_time_utils.dart';
import 'package:mindful/models/monthly_focus_model.dart';
import 'package:mindful/providers/focus/dated_focus_provider.dart';

/// A Riverpod provider that manages [MonthlyFocusModel].
final monthlyFocusProvider = NotifierProvider.family<MonthlyFocusNotifier,
    MonthlyFocusModel, DateTimeRange>(MonthlyFocusNotifier.new);

/// This class manages the state of Focus Timeline.
class MonthlyFocusNotifier extends Notifier<MonthlyFocusModel> {
  final DateTimeRange monthRange;
  late DynamicRecordsDao _dao;

  MonthlyFocusNotifier(this.monthRange);

  @override
  MonthlyFocusModel build() {
    ref.listen(datedFocusProvider(dateToday), (_, _) => refreshTimeline());
    _dao = DriftDbService.instance.driftDb.dynamicRecordsDao;
    refreshTimeline();
    return const MonthlyFocusModel();
  }

  /// Refresh the state
  Future<void> refreshTimeline() async {
    final productiveDaysMap = await _dao.fetchSessionsDurationMapForInterval(
      monthRange.start,
      monthRange.end.add(1.days).subtract(1.seconds),
    );

    final totalProductiveTime =
        productiveDaysMap.values.fold(0, (a, b) => a + b);

    if (ref.mounted) {
      state = state.copyWith(
        monthlyFocus: productiveDaysMap,
        totalProductiveDays: productiveDaysMap.length,
        totalProductiveTime: totalProductiveTime.seconds,
      );
    }
  }
}
