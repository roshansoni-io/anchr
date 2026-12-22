/*
 *
 *  * Copyright (c) 2024 Mindful (https://github.com/akaMrNagar/Mindful)
 *  * Author : Pawan Nagar (https://github.com/akaMrNagar)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/core/database/adapters/time_of_day_adapter.dart';
import 'package:mindful/core/database/app_database.dart';
import 'package:mindful/core/database/daos/dynamic_records_dao.dart';
import 'package:mindful/core/enums/schedule_alarm_mode.dart';
import 'package:mindful/core/enums/session_type.dart';
import 'package:mindful/core/services/drift_db_service.dart';
import 'package:mindful/core/services/method_channel_service.dart';
import 'package:mindful/core/utils/schedule_utils.dart';
import 'package:mindful/providers/focus/focus_mode_provider.dart';

/// Manages saved [FocusSchedule] items and syncs them to native alarms.
///
/// Focus Mode is started only by the native start alarm (see
/// `FocusScheduleReceiver`), never by evaluating active windows here.
final focusSchedulesProvider =
    AsyncNotifierProvider<FocusSchedulesNotifier, List<FocusSchedule>>(
  FocusSchedulesNotifier.new,
);

class FocusSchedulesNotifier extends AsyncNotifier<List<FocusSchedule>> {
  late DynamicRecordsDao _dao;
  Timer? _nativeSyncTimer;

  @override
  Future<List<FocusSchedule>> build() async {
    _dao = DriftDbService.instance.driftDb.dynamicRecordsDao;
    ref.onDispose(() => _nativeSyncTimer?.cancel());

    // Re-sync native alarms whenever Focus Mode distracting apps list changes.
    ref.listen<List<String>>(
      focusModeProvider.select((v) => v.focusProfile.distractingApps),
      (_, _) {
        if (state.hasValue) _syncToNative();
      },
    );

    final schedules = await _dao.fetchFocusSchedules();
    if (!ref.mounted) return schedules;

    unawaited(
      _syncToNative(schedules).catchError(
        (Object e) => debugPrint('FocusSchedulesNotifier sync failed: $e'),
      ),
    );

    // Mirror a session the native start alarm began while the app is open
    // into the UI. Read-only: this can never start a session.
    _nativeSyncTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => ref.read(focusModeProvider.notifier).syncNativeScheduledSessions(),
    );

    return schedules;
  }

  List<String> resolveAppsForSchedule(FocusSchedule schedule) {
    if (!schedule.syncFocusApps) return schedule.distractingApps;
    final focusApps = ref.read(focusModeProvider).focusProfile.distractingApps;
    if (focusApps.isNotEmpty) return focusApps;
    return ref.read(focusModeProvider.notifier).getDefaultDistractingApps();
  }

  Future<void> _syncToNative([List<FocusSchedule>? schedules]) async {
    final list = schedules ?? state.value ?? const <FocusSchedule>[];
    final payload = list
        .map(
          (s) => serializeScheduleForNative(
            s,
            resolvedApps: resolveAppsForSchedule(s),
          ),
        )
        .toList();

    await MethodChannelService.instance.updateFocusSchedules(payload);
  }

  /// Creates and arms a new [FocusSchedule].
  Future<FocusSchedule> createSchedule({
    required String title,
    required SessionType sessionType,
    required TimeOfDayAdapter startTime,
    required TimeOfDayAdapter endTime,
    required List<bool> days,
    required bool isEnabled,
    required bool shouldStartDnd,
    required bool enforceSession,
    required ScheduleAlarmMode alarmMode,
    required int reminderMinsBefore,
    required bool syncFocusApps,
    required List<String> distractingApps,
  }) async {
    final current = state.hasValue ? state.requireValue : await future;
    final created = await _dao.insertFocusSchedule(
      title: title.trim().isEmpty ? 'Focus Schedule' : title.trim(),
      sessionType: sessionType,
      startTime: startTime,
      endTime: endTime,
      durationInMins: endTime.difference(startTime).inMinutes,
      days: days,
      isEnabled: isEnabled,
      shouldStartDnd: shouldStartDnd,
      enforceSession: enforceSession,
      alarmMode: alarmMode,
      reminderMinsBefore: reminderMinsBefore,
      syncFocusApps: syncFocusApps,
      distractingApps: distractingApps,
    );
    if (!ref.mounted) return created;

    final next = [...current, created]
      ..sort((a, b) => a.startTime.toMinutes.compareTo(b.startTime.toMinutes));
    state = AsyncData(next);
    await _syncToNative(next);
    return created;
  }

  /// Quick-adds a suggested preset schedule syncing with Focus Mode distracting apps.
  Future<FocusSchedule> addFromPreset(SuggestedSchedulePreset preset) =>
      createSchedule(
        title: preset.title,
        sessionType: preset.sessionType,
        startTime: preset.startTime,
        endTime: preset.endTime,
        days: preset.days,
        isEnabled: true,
        shouldStartDnd: preset.shouldStartDnd,
        enforceSession: preset.enforceSession,
        alarmMode: preset.alarmMode,
        reminderMinsBefore: preset.reminderMinsBefore,
        syncFocusApps: true,
        distractingApps: const [],
      );

  /// Updates an existing [FocusSchedule] and re-arms native alarms.
  Future<void> updateSchedule(FocusSchedule schedule) async {
    final current = state.hasValue ? state.requireValue : await future;
    final normalized = schedule.copyWith(
      durationInMins: schedule.endTime.difference(schedule.startTime).inMinutes,
    );
    await _dao.updateFocusScheduleById(normalized);
    if (!ref.mounted) return;

    final next = current
        .map((e) => e.id == normalized.id ? normalized : e)
        .toList()
      ..sort((a, b) => a.startTime.toMinutes.compareTo(b.startTime.toMinutes));
    state = AsyncData(next);

    if (!normalized.isEnabled) {
      await ref
          .read(focusModeProvider.notifier)
          .stopScheduledFocusSessionIfMatching(normalized.id);
      if (!ref.mounted) return;
    }

    await _syncToNative(next);
  }

  /// Enables or disables [schedule]. Turning off stops an active matching scheduled session.
  Future<void> toggleScheduleEnabled(FocusSchedule schedule) async =>
      updateSchedule(schedule.copyWith(isEnabled: !schedule.isEnabled));

  /// Deletes [schedule], cancels its alarms, and stops a matching active scheduled session.
  Future<void> removeSchedule(FocusSchedule schedule) async {
    final current = state.hasValue ? state.requireValue : await future;
    await ref
        .read(focusModeProvider.notifier)
        .stopScheduledFocusSessionIfMatching(schedule.id);
    await _dao.removeFocusScheduleById(schedule);
    if (!ref.mounted) return;

    final next = current.where((e) => e.id != schedule.id).toList();
    state = AsyncData(next);
    await _syncToNative(next);
  }
}
