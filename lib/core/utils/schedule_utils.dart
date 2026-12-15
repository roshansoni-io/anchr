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
import 'package:mindful/core/database/adapters/time_of_day_adapter.dart';
import 'package:mindful/core/database/app_database.dart';
import 'package:mindful/core/enums/schedule_alarm_mode.dart';
import 'package:mindful/core/enums/session_type.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_date_time.dart';

/// Immutable suggested schedule template shown as a quick-add card on the Schedule tab.
@immutable
class SuggestedSchedulePreset {
  final String key;
  final String title;
  final String subtitle;
  final SessionType sessionType;
  final TimeOfDayAdapter startTime;
  final TimeOfDayAdapter endTime;
  final List<bool> days;
  final bool shouldStartDnd;
  final bool enforceSession;
  final ScheduleAlarmMode alarmMode;
  final int reminderMinsBefore;

  const SuggestedSchedulePreset({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.sessionType,
    required this.startTime,
    required this.endTime,
    required this.days,
    this.shouldStartDnd = false,
    this.enforceSession = false,
    this.alarmMode = ScheduleAlarmMode.notification,
    this.reminderMinsBefore = 15,
  });

  int get durationInMins => endTime.difference(startTime).inMinutes;

  FocusSchedule toDraftSchedule() => FocusSchedule(
        id: 0,
        title: title,
        sessionType: sessionType,
        startTime: startTime,
        endTime: endTime,
        durationInMins: durationInMins,
        days: days,
        isEnabled: true,
        shouldStartDnd: shouldStartDnd,
        enforceSession: enforceSession,
        alarmMode: alarmMode,
        reminderMinsBefore: reminderMinsBefore,
        syncFocusApps: true,
        distractingApps: const [],
      );
}

const List<bool> everyDayScheduleMask = [
  true,
  true,
  true,
  true,
  true,
  true,
  true,
];

const List<bool> weekdayScheduleMask = [
  true,
  true,
  true,
  true,
  true,
  false,
  false,
];

const List<bool> weekendScheduleMask = [
  false,
  false,
  false,
  false,
  false,
  true,
  true,
];

const List<SuggestedSchedulePreset> suggestedSchedulePresets = [
  SuggestedSchedulePreset(
    key: 'morning',
    title: 'Morning Focus',
    subtitle: 'Start the day distraction-free with focused momentum',
    sessionType: SessionType.study,
    startTime: TimeOfDayAdapter.fromMinutes(6 * 60),
    endTime: TimeOfDayAdapter.fromMinutes(8 * 60),
    days: everyDayScheduleMask,
    shouldStartDnd: false,
    alarmMode: ScheduleAlarmMode.notification,
    reminderMinsBefore: 15,
  ),
  SuggestedSchedulePreset(
    key: 'afternoon',
    title: 'Afternoon Deep Work',
    subtitle: 'Protect peak afternoon hours with chime alerts & DND',
    sessionType: SessionType.work,
    startTime: TimeOfDayAdapter.fromMinutes(14 * 60),
    endTime: TimeOfDayAdapter.fromMinutes(17 * 60),
    days: weekdayScheduleMask,
    shouldStartDnd: true,
    alarmMode: ScheduleAlarmMode.chime,
    reminderMinsBefore: 15,
  ),
  SuggestedSchedulePreset(
    key: 'evening',
    title: 'Evening Wind-Down',
    subtitle: 'Step back from distracting feeds and reclaim your evening',
    sessionType: SessionType.restAndRelaxation,
    startTime: TimeOfDayAdapter.fromMinutes(19 * 60),
    endTime: TimeOfDayAdapter.fromMinutes(21 * 60),
    days: everyDayScheduleMask,
    shouldStartDnd: true,
    alarmMode: ScheduleAlarmMode.chime,
    reminderMinsBefore: 10,
  ),
  SuggestedSchedulePreset(
    key: 'night',
    title: 'Night Rest',
    subtitle: 'Quiet overnight hours for better sleep hygiene',
    sessionType: SessionType.restAndRelaxation,
    startTime: TimeOfDayAdapter.fromMinutes(22 * 60 + 30),
    endTime: TimeOfDayAdapter.fromMinutes(6 * 60 + 30),
    days: everyDayScheduleMask,
    shouldStartDnd: true,
    alarmMode: ScheduleAlarmMode.notification,
    reminderMinsBefore: 15,
  ),
];

/// Converts [FocusSchedule] and its resolved distracting apps into native JSON payload.
Map<String, dynamic> serializeScheduleForNative(
  FocusSchedule schedule, {
  required List<String> resolvedApps,
}) =>
    {
      'id': schedule.id,
      'title': schedule.title,
      'sessionTypeIndex': schedule.sessionType.index,
      'isEnabled': schedule.isEnabled,
      'shouldStartDnd': schedule.shouldStartDnd,
      'enforceSession': schedule.enforceSession,
      'alarmMode': schedule.alarmMode.index,
      'reminderMinsBefore': schedule.reminderMinsBefore,
      'startTime': schedule.startTime.toMinutes,
      'durationInMins': schedule.durationInMins,
      'days': schedule.days,
      'distractingApps': resolvedApps,
    };

/// Localized label for [ScheduleAlarmMode].
String scheduleAlarmModeLabel(BuildContext context, ScheduleAlarmMode mode) =>
    switch (mode) {
      ScheduleAlarmMode.notification =>
        context.locale.schedule_alarm_mode_notification,
      ScheduleAlarmMode.chime => context.locale.schedule_alarm_mode_chime,
      ScheduleAlarmMode.alarm => context.locale.schedule_alarm_mode_alarm,
    };

/// Start of the current occurrence of [schedule] if it is active at [now].
DateTime? scheduleOccurrenceStart(FocusSchedule schedule, DateTime now) {
  if (!schedule.isEnabled ||
      schedule.durationInMins <= 0 ||
      schedule.days.length < 7 ||
      !schedule.days.contains(true)) {
    return null;
  }

  for (var dayOffset = -1; dayOffset <= 0; dayOffset++) {
    final baseDay = now.addCalendarDays(dayOffset);
    final dayIdx = baseDay.weekday - 1; // 0 = Mon .. 6 = Sun
    if (!schedule.days[dayIdx]) continue;

    final startDt = DateTime(
      baseDay.year,
      baseDay.month,
      baseDay.day,
      schedule.startTime.hour,
      schedule.startTime.minute,
    );
    final endDt = startDt.add(Duration(minutes: schedule.durationInMins));

    if (!now.isBefore(startDt) && now.isBefore(endDt)) return startDt;
  }

  return null;
}

/// Checks if [schedule] is active at [now] and returns remaining seconds until end.
/// Returns `0` when [schedule] is not active right now.
int remainingSecondsIfScheduleActive(FocusSchedule schedule, DateTime now) {
  final startDt = scheduleOccurrenceStart(schedule, now);
  if (startDt == null) return 0;

  final endDt = startDt.add(Duration(minutes: schedule.durationInMins));
  return endDt.difference(now).inSeconds;
}

/// Returns `Duration.zero` if [schedule] is currently active, positive duration
/// until the next start, or `null` if disabled / no days selected.
Duration? timeUntilScheduleStart(FocusSchedule schedule, DateTime now) {
  if (!schedule.isEnabled ||
      schedule.durationInMins <= 0 ||
      schedule.days.length < 7 ||
      !schedule.days.contains(true)) {
    return null;
  }

  if (remainingSecondsIfScheduleActive(schedule, now) > 0) {
    return Duration.zero;
  }

  for (var dayOffset = 0; dayOffset <= 7; dayOffset++) {
    final day = now.addCalendarDays(dayOffset);
    final dayIdx = day.weekday - 1;
    if (!schedule.days[dayIdx]) continue;

    final startDt = DateTime(
      day.year,
      day.month,
      day.day,
      schedule.startTime.hour,
      schedule.startTime.minute,
    );
    if (startDt.isAfter(now)) {
      return startDt.difference(now);
    }
  }

  return null;
}

/// Picks the winning schedule among those active at [now]: the one whose
/// current occurrence started first wins when schedules overlap.
/// Ties break by earlier start time, then lower id.
(FocusSchedule, int)? pickWinningActiveSchedule(
  List<FocusSchedule> schedules,
  DateTime now, {
  bool Function(FocusSchedule)? isUsable,
}) {
  FocusSchedule? best;
  DateTime? bestStart;
  var bestRemaining = 0;

  for (final s in schedules) {
    if (isUsable != null && !isUsable(s)) continue;
    final start = scheduleOccurrenceStart(s, now);
    if (start == null) continue;

    final wins = best == null ||
        start.isBefore(bestStart!) ||
        (start == bestStart &&
            (s.startTime.toMinutes < best.startTime.toMinutes ||
                (s.startTime.toMinutes == best.startTime.toMinutes &&
                    s.id < best.id)));
    if (wins) {
      best = s;
      bestStart = start;
      bestRemaining = remainingSecondsIfScheduleActive(s, now);
    }
  }

  return best != null ? (best, bestRemaining) : null;
}

/// Picks the currently active schedule first (earliest-starting occurrence
/// wins), or otherwise the soonest upcoming enabled schedule.
(FocusSchedule, Duration)? findActiveOrNextSchedule(
  List<FocusSchedule> schedules,
  DateTime now,
) {
  if (pickWinningActiveSchedule(schedules, now) case final winner?) {
    return (winner.$1, Duration.zero);
  }

  FocusSchedule? best;
  Duration? bestDuration;

  for (final s in schedules) {
    final until = timeUntilScheduleStart(s, now);
    if (until == null || until == Duration.zero) continue;
    if (bestDuration == null || until < bestDuration) {
      best = s;
      bestDuration = until;
    }
  }

  return best != null && bestDuration != null ? (best, bestDuration) : null;
}

/// Returns the first enabled schedule in [others] whose day & time window
/// overlaps with [candidate], or `null` if none conflict.
FocusSchedule? findConflictingSchedule(
  FocusSchedule candidate,
  List<FocusSchedule> others,
) {
  if (!candidate.isEnabled || candidate.durationInMins <= 0) return null;

  for (final other in others) {
    if (other.id == candidate.id ||
        !other.isEnabled ||
        other.durationInMins <= 0) {
      continue;
    }

    if (_schedulesOverlap(candidate, other)) return other;
  }
  return null;
}

bool _schedulesOverlap(FocusSchedule a, FocusSchedule b) {
  final aSpans = _weeklyMinuteSpans(a);
  final bSpans = _weeklyMinuteSpans(b);
  for (final (aStart, aEnd) in aSpans) {
    for (final (bStart, bEnd) in bSpans) {
      if (aStart < bEnd && bStart < aEnd) return true;
    }
  }
  return false;
}

List<(int, int)> _weeklyMinuteSpans(FocusSchedule s) {
  const weekMins = 7 * 1440;
  final spans = <(int, int)>[];
  for (var d = 0; d < 7; d++) {
    if (d >= s.days.length || !s.days[d]) continue;
    final start = d * 1440 + s.startTime.toMinutes;
    final end = start + s.durationInMins;
    if (end <= weekMins) {
      spans.add((start, end));
    } else {
      spans.add((start, weekMins));
      spans.add((0, end - weekMins));
    }
  }
  return spans;
}
