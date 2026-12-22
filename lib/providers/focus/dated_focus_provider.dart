/*
 *
 *  * Copyright (c) 2024 Mindful (https://github.com/akaMrNagar/Mindful)
 *  * Author : Pawan Nagar (https://github.com/akaMrNagar)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/core/database/app_database.dart';
import 'package:mindful/core/database/daos/dynamic_records_dao.dart';
import 'package:mindful/core/enums/session_state.dart';
import 'package:mindful/core/extensions/ext_date_time.dart';
import 'package:mindful/core/services/drift_db_service.dart';
import 'package:mindful/core/utils/date_time_utils.dart';
import 'package:mindful/models/dated_focus_model.dart';
import 'package:mindful/providers/focus/focus_mode_provider.dart';

/// A Riverpod provider that manages [DatedFocusModel].
final datedFocusProvider =
    NotifierProvider.family<DatedFocusNotifier, DatedFocusModel, DateTime>(
  DatedFocusNotifier.new,
);

/// This class manages the state of Focus Timeline for a single day.
class DatedFocusNotifier extends Notifier<DatedFocusModel> {
  final DateTime selectedDay;
  late DynamicRecordsDao _dao;

  DatedFocusNotifier(this.selectedDay);

  @override
  DatedFocusModel build() {
    if (selectedDay == dateToday) {
      ref.listen(
        focusModeProvider.select((v) => v.activeSession),
        (_, _) => refreshTimeline(),
      );
    }
    _dao = DriftDbService.instance.driftDb.dynamicRecordsDao;
    refreshTimeline();
    return const DatedFocusModel();
  }

  /// Refresh the state
  Future<void> refreshTimeline({DateTime? date}) async {
    // Start of the day
    final startOfDay = (date ?? selectedDay).dateOnly;

    // End of the day
    final endOfDay = startOfDay.copyWith(
      hour: 23,
      minute: 59,
      second: 59,
      millisecond: 999,
    );

    final sessions = await _dao.fetchAllSessionsForInterval(
      start: startOfDay,
      end: endOfDay,
    );

    final todaysFocusedTime = sessions
        .fold(
          0,
          (prev, e) =>
              prev + (e.state == SessionState.active ? 0 : e.durationSecs),
        )
        .seconds;

    if (!ref.mounted) return;
    state = state.copyWith(
      selectedDaysSessions: AsyncData(sessions),
      selectedDaysFocusedTime: todaysFocusedTime,
    );
  }

  /// Update the session and refresh the timeline
  void updateSession(FocusSession session) async {
    await DriftDbService.instance.driftDb.dynamicRecordsDao
        .updateFocusSessionById(session);
    if (!ref.mounted) return;

    await refreshTimeline(date: session.startDateTime.dateOnly);
  }
}
