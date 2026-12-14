/*
 *
 *  * Copyright (c) 2024 Mindful (https://github.com/akaMrNagar/Mindful)
 *  * Author : Pawan Nagar (https://github.com/akaMrNagar)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:mindful/core/database/adapters/time_of_day_adapter.dart';
import 'package:mindful/core/database/converters/bool_list_converter.dart';
import 'package:mindful/core/database/converters/string_list_converter.dart';
import 'package:mindful/core/enums/schedule_alarm_mode.dart';
import 'package:mindful/core/enums/session_type.dart';

/// Stores user-configured Focus schedules that automatically start/stop Focus Mode.
@DataClassName("FocusSchedule")
class FocusSchedulesTable extends Table {
  /// Auto-incrementing unique ID used as native alarm request key.
  IntColumn get id => integer().autoIncrement()();

  /// User-facing schedule title (e.g., "Morning Focus").
  TextColumn get title =>
      text().withDefault(const Constant("Focus Schedule"))();

  /// Focus session profile category recorded in Focus History.
  IntColumn get sessionType =>
      intEnum<SessionType>().withDefault(const Constant(0))();

  /// Start time in minutes from midnight (00:00).
  IntColumn get startTime => integer()
      .map(const TimeOfDayAdapterConverter())
      .withDefault(const Constant(360))();

  /// End time in minutes from midnight (00:00).
  IntColumn get endTime => integer()
      .map(const TimeOfDayAdapterConverter())
      .withDefault(const Constant(480))();

  /// Schedule window duration from [startTime] to [endTime] in minutes.
  IntColumn get durationInMins =>
      integer().withDefault(const Constant(120))();

  /// Active weekdays indexed Monday (0) through Sunday (6).
  TextColumn get days => text().map(const BoolListConverter()).withDefault(
      Constant(jsonEncode([true, true, true, true, true, false, false])))();

  /// Whether this schedule is enabled and armed.
  BoolColumn get isEnabled => boolean().withDefault(const Constant(true))();

  /// Whether Do Not Disturb should activate automatically during this schedule.
  BoolColumn get shouldStartDnd =>
      boolean().withDefault(const Constant(false))();

  /// Whether ending Focus Mode early is blocked while this schedule runs.
  BoolColumn get enforceSession =>
      boolean().withDefault(const Constant(false))();

  /// Start/end alert mode: notification, chime, or full alarm sound.
  IntColumn get alarmMode =>
      intEnum<ScheduleAlarmMode>().withDefault(const Constant(0))();

  /// Minutes before [startTime] to push an upcoming reminder (0 = disabled).
  IntColumn get reminderMinsBefore =>
      integer().withDefault(const Constant(15))();

  /// When true, blocks Focus Mode's global distracting apps; when false, uses [distractingApps].
  BoolColumn get syncFocusApps =>
      boolean().withDefault(const Constant(true))();

  /// Custom per-schedule package list when [syncFocusApps] is false.
  TextColumn get distractingApps => text()
      .map(const StringListConverter())
      .withDefault(Constant(jsonEncode([])))();
}
