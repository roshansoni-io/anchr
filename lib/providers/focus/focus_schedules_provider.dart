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

import 'package:flutter/material.dart';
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

/// Manages saved [FocusSchedule] items, native schedule alarms, and automatic
/// activation of Focus Mode during active scheduled windows.
final focusSchedulesProvider =
    StateNotifierProvider<FocusSchedulesNotifier, AsyncValue<List<FocusSchedule>>>(
  (ref) => FocusSchedulesNotifier(ref),
);

class FocusSchedulesNotifier
    extends StateNotifier<AsyncValue<List<FocusSchedule>>>
    with WidgetsBindingObserver {
  final Ref _ref;
  late DynamicRecordsDao _dao;
  ProviderSubscription<List<String>>? _focusAppsSub;
  Timer? _windowCheckTimer;

  FocusSchedulesNotifier(this._ref) : super(const AsyncLoading()) {
    _init();
  }

  void _init() async {
    _dao = DriftDbService.instance.driftDb.dynamicRecordsDao;
    final schedules = await _dao.fetchFocusSchedules();
    state = AsyncData(schedules);

    // Re-sync native alarms whenever Focus Mode distracting apps list changes.
    _focusAppsSub = _ref.listen<List<String>>(
      focusModeProvider.select((v) => v.focusProfile.distractingApps),
      (_, __) => _syncToNativeAndEvaluate(),
    );

    await _syncToNativeAndEvaluate();

    // Periodically evaluate while app is open so crossing into a schedule boundary
    // triggers Focus Mode immediately even without leaving the app.
    _windowCheckTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => evaluateAndTriggerActiveSchedule(),
    );
    WidgetsBinding.instance.addObserver(this);
  }

  List<String> resolveAppsForSchedule(FocusSchedule schedule) {
    if (!schedule.syncFocusApps) return schedule.distractingApps;
    final focusApps = _ref.read(focusModeProvider).focusProfile.distractingApps;
    if (focusApps.isNotEmpty) return focusApps;
    return _ref.read(focusModeProvider.notifier).getDefaultDistractingApps();
  }

  Future<void> _syncToNativeAndEvaluate() async {
    final list = state.valueOrNull ?? const <FocusSchedule>[];
    final payload = list
        .map(
          (s) => serializeScheduleForNative(
            s,
            resolvedApps: resolveAppsForSchedule(s),
          ),
        )
        .toList();

    await MethodChannelService.instance.updateFocusSchedules(payload);
    await evaluateAndTriggerActiveSchedule();
  }

  /// Automatically turns on Focus Mode for any currently active enabled schedule
  /// when no manual or scheduled session is already running.
  Future<void> evaluateAndTriggerActiveSchedule() async {
    final list = state.valueOrNull;
    if (list == null || list.isEmpty) return;

    final focusState = _ref.read(focusModeProvider);
    if (focusState.activeSession.isLoading ||
        focusState.activeSession.value != null) {
      return;
    }

    final now = DateTime.now();
    for (final schedule in list) {
      final remainingSecs = remainingSecondsIfScheduleActive(schedule, now);
      if (remainingSecs <= 0) continue;

      final apps = resolveAppsForSchedule(schedule);
      if (apps.isEmpty) continue;

      await _ref.read(focusModeProvider.notifier).startScheduledFocusSession(
            schedule,
            resolvedApps: apps,
            remainingSecs: remainingSecs,
          );
      break;
    }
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

    final next = [...(state.valueOrNull ?? <FocusSchedule>[]), created]
      ..sort((a, b) => a.startTime.toMinutes.compareTo(b.startTime.toMinutes));
    state = AsyncData(next);
    await _syncToNativeAndEvaluate();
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
    final normalized = schedule.copyWith(
      durationInMins: schedule.endTime.difference(schedule.startTime).inMinutes,
    );
    await _dao.updateFocusScheduleById(normalized);

    final next = (state.valueOrNull ?? <FocusSchedule>[])
        .map((e) => e.id == normalized.id ? normalized : e)
        .toList()
      ..sort((a, b) => a.startTime.toMinutes.compareTo(b.startTime.toMinutes));
    state = AsyncData(next);

    if (!normalized.isEnabled) {
      await _ref
          .read(focusModeProvider.notifier)
          .stopScheduledFocusSessionIfMatching(normalized.id);
    }

    await _syncToNativeAndEvaluate();
  }

  /// Enables or disables [schedule]. Turning off stops an active matching scheduled session.
  Future<void> toggleScheduleEnabled(FocusSchedule schedule) async =>
      updateSchedule(schedule.copyWith(isEnabled: !schedule.isEnabled));

  /// Deletes [schedule], cancels its alarms, and stops a matching active scheduled session.
  Future<void> removeSchedule(FocusSchedule schedule) async {
    await _ref
        .read(focusModeProvider.notifier)
        .stopScheduledFocusSessionIfMatching(schedule.id);
    await _dao.removeFocusScheduleById(schedule);

    final next = (state.valueOrNull ?? <FocusSchedule>[])
        .where((e) => e.id != schedule.id)
        .toList();
    state = AsyncData(next);
    await _syncToNativeAndEvaluate();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState appState) {
    if (appState == AppLifecycleState.resumed) {
      evaluateAndTriggerActiveSchedule();
    }
  }

  @override
  void dispose() {
    _focusAppsSub?.close();
    _windowCheckTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
