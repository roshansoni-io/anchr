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
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/config/app_constants.dart';
import 'package:mindful/core/database/app_database.dart';
import 'package:mindful/core/database/daos/dynamic_records_dao.dart';
import 'package:mindful/core/database/daos/unique_records_dao.dart';
import 'package:mindful/core/enums/app_category.dart';
import 'package:mindful/core/enums/session_state.dart';
import 'package:mindful/core/enums/session_type.dart';
import 'package:mindful/core/extensions/ext_date_time.dart';
import 'package:mindful/core/services/drift_db_service.dart';
import 'package:mindful/core/services/method_channel_service.dart';
import 'package:mindful/core/utils/default_models_utils.dart';
import 'package:mindful/models/app_info.dart';
import 'package:mindful/models/focus_mode_model.dart';
import 'package:mindful/providers/apps/app_categories_provider.dart';
import 'package:mindful/providers/apps/apps_info_provider.dart';
import 'package:mindful/providers/restrictions/apps_restrictions_provider.dart';

/// A Riverpod provider that manages [FocusModeModel].
final focusModeProvider = NotifierProvider<FocusModeNotifier, FocusModeModel>(
  FocusModeNotifier.new,
);

class FocusModeNotifier extends Notifier<FocusModeModel>
    with WidgetsBindingObserver {
  late DynamicRecordsDao _dynamicDao;
  late UniqueRecordsDao _uniqueDao;
  Timer? _activeSessionTimer;
  VoidCallback? _sessionSuccessCallback;
  FocusProfile? _activeProfileOverride;
  bool _isAppPaused = false;
  bool _awaitingDefaultAppsSeed = false;
  bool _syncingNativeSessions = false;

  @override
  FocusModeModel build() {
    _dynamicDao = DriftDbService.instance.driftDb.dynamicRecordsDao;
    _uniqueDao = DriftDbService.instance.driftDb.uniqueRecordsDao;
    ref.onDispose(() {
      _activeSessionTimer?.cancel();
      WidgetsBinding.instance.removeObserver(this);
    });

    ref.listen<AsyncValue<Map<String, AppInfo>>>(
      appsInfoProvider,
      (_, next) {
        if (!_awaitingDefaultAppsSeed) return;
        if ((next.value ?? {}).isEmpty) return;
        _seedDefaultAppsIfNeeded();
      },
    );

    _init();
    return FocusModeModel(
      focusMode: defaultFocusModeModel,
      focusProfile: defaultFocusProfileModel,
    );
  }

  /// Returns all installed non-important-system packages classified as distracting.
  List<String> getDefaultDistractingApps() {
    final appInfos = ref.read(appsInfoProvider).value;
    if (appInfos == null || appInfos.isEmpty) return const [];
    final restrictions = ref.read(appsRestrictionsProvider);
    final knownCategories = ref.read(appCategoriesProvider).value;

    return appInfos.entries
        .where(
          (e) =>
              !e.value.isImpSysApp &&
              AppCategory.classify(
                    packageName: e.key,
                    distractingApps: const {},
                    userCategory: restrictions[e.key]?.category,
                    knownCategory: knownCategories?[e.key],
                    androidCategory: e.value.category,
                  ) ==
                  AppCategory.distracting,
        )
        .map((e) => e.key)
        .toList();
  }

  Future<FocusProfile> _loadOrSeedFocusProfile(SessionType sessionType) async {
    final saved =
        await _dynamicDao.fetchSavedFocusProfileBySessionType(sessionType);
    if (saved != null) {
      _awaitingDefaultAppsSeed = false;
      return saved;
    }

    final defaultApps = getDefaultDistractingApps();
    if (defaultApps.isEmpty && ref.read(appsInfoProvider).value == null) {
      _awaitingDefaultAppsSeed = true;
      return defaultFocusProfileModel.copyWith(sessionType: sessionType);
    }

    _awaitingDefaultAppsSeed = false;
    final seeded = defaultFocusProfileModel.copyWith(
      sessionType: sessionType,
      distractingApps: defaultApps,
    );
    await _dynamicDao.insertFocusProfileBySessionType(seeded);
    return seeded;
  }

  Future<void> _seedDefaultAppsIfNeeded() async {
    final sessionType = state.focusMode.sessionType;
    final saved =
        await _dynamicDao.fetchSavedFocusProfileBySessionType(sessionType);
    if (!ref.mounted) return;
    if (saved != null) {
      _awaitingDefaultAppsSeed = false;
      return;
    }

    final defaultApps = getDefaultDistractingApps();
    if (defaultApps.isEmpty) return;

    _awaitingDefaultAppsSeed = false;
    final seeded = state.focusProfile.copyWith(
      sessionType: sessionType,
      distractingApps: defaultApps,
    );
    state = state.copyWith(focusProfile: seeded);
    await _dynamicDao.insertFocusProfileBySessionType(seeded);
  }

  /// Initializes state by loading data from the database and setting up listeners.
  /// If an active session is found, resumes the session timer.
  Future<void> _init() async {
    /// load from database
    final focusMode = await _uniqueDao.loadFocusModeSettings();
    final focusProfile = await _loadOrSeedFocusProfile(focusMode.sessionType);
    final activeSession = await _dynamicDao.fetchLastActiveFocusSession();
    if (!ref.mounted) return;

    /// update state
    state = state.copyWith(
      focusMode: focusMode,
      focusProfile: focusProfile,
      activeSession: activeSession,
    );

    /// Run after a delay to avoid database deadlock
    await Future.delayed(1.seconds, () async {
      if (!ref.mounted) return;
      await syncNativeScheduledSessions();
      if (!ref.mounted) return;

      /// restart session service if needed
      if (state.activeSession.value != null) {
        _startSessionServiceAndTimer(
          state.activeSession.value!,
          syncService: state.activeScheduleId == null ||
              _activeProfileOverride != null,
        );
      }

      /// Reset streak if needed
      _incrementOrResetStreaks(shouldIncrement: false);
    });

    if (ref.mounted) WidgetsBinding.instance.addObserver(this);
  }

  /// Starts a session timer and service for managing focus sessions.
  ///
  /// If the session duration is set to zero, an infinite timer is started.
  void _startSessionServiceAndTimer(
    FocusSession session, {
    FocusProfile? profileOverride,
    bool syncService = true,
  }) async {
    _activeSessionTimer?.cancel();
    final isFiniteSession = session.durationSecs > 0;
    final elapsedSeconds =
        DateTime.now().difference(session.startDateTime).inSeconds;

    /// check if it is already completed
    if (isFiniteSession && elapsedSeconds >= session.durationSecs) {
      giveUpOrFinishFocusSession(
        isTheSessionSuccessful: true,
        isFiniteSession: isFiniteSession,
      );
      return;
    }

    if (profileOverride != null) {
      _activeProfileOverride = profileOverride;
    }

    /// Start service
    if (syncService) {
      await MethodChannelService.instance.updateFocusSession(
        session: session,
        profile:
            profileOverride ?? _activeProfileOverride ?? state.focusProfile,
      );
    }

    /// Start timer
    _activeSessionTimer = Timer.periodic(
      1.seconds,
      (timer) async {
        if (!ref.mounted) {
          timer.cancel();
          return;
        }

        /// Update elapsed time
        state = state.copyWith(
          elapsedTimeSec:
              DateTime.now().difference(session.startDateTime).inSeconds,
        );

        /// Check for completion if session is finite
        if (isFiniteSession && state.elapsedTimeSec >= session.durationSecs) {
          giveUpOrFinishFocusSession(
            isTheSessionSuccessful: true,
            isFiniteSession: isFiniteSession,
          );
        }
      },
    );
  }

  /// Sets a callback function to be executed when a session completes successfully.
  void setSessionSuccessCallback(VoidCallback callback) =>
      _sessionSuccessCallback = callback;

  /// set the duration for the session
  void setSessionDuration(int durationSec) {
    state = state.copyWith(
      focusProfile: state.focusProfile.copyWith(sessionDuration: durationSec),
    );

    _updateFocusProfileInDb();
  }

  /// Enables or disables Do Not Disturb during the Focus Session.
  void setShouldStartDnd(bool shouldStartDnd) async {
    state = state.copyWith(
      focusProfile: state.focusProfile.copyWith(shouldStartDnd: shouldStartDnd),
    );

    _updateFocusProfileInDb();
  }

  /// Enables or disables enforced mode for session.
  void setEnforceFocus(bool shouldEnforce) async {
    state = state.copyWith(
      focusProfile: state.focusProfile.copyWith(enforceSession: shouldEnforce),
    );

    _updateFocusProfileInDb();
  }

  /// Sets the daily focus goal in seconds (0 resets to default 8h; otherwise
  /// clamped to a minimum of 15 minutes).
  void setDailyFocusGoal(int goalSecs) {
    final sanitizedGoal = goalSecs <= 0
        ? AppConstants.defaultDailyFocusGoalSecs
        : goalSecs.clamp(AppConstants.minDailyFocusGoalSecs, 24 * 3600);
    state = state.copyWith(
      focusMode: state.focusMode.copyWith(dailyFocusGoalSecs: sanitizedGoal),
    );

    _updateFocusModeInDb();
  }

  /// Updates session reflection.
  void updateActiveSessionReflection(String reflection) async {
    if (state.activeSession.value != null) {
      state = state.copyWith(
        activeSession: state.activeSession.value?.copyWith(
          reflection: reflection,
        ),
      );

      /// Update session in database
      await _dynamicDao.updateFocusSessionById(state.activeSession.value!);
    }
  }

  /// Adds or removes an app from the distracting apps list.
  /// Updates the session service if an active session is present.
  void insertRemoveDistractingApp(String appPackage, bool shouldInsert) =>
      updateDistractingApps([appPackage], shouldInsert);

  /// Adds or removes multiple apps from the distracting apps list in one update.
  /// Updates the session service if an active session is present.
  void updateDistractingApps(
    Iterable<String> appPackages,
    bool shouldInsert,
  ) async {
    final targets = appPackages.toSet();
    if (targets.isEmpty) return;

    final current = state.focusProfile.distractingApps;
    final currentSet = current.toSet();
    final next = shouldInsert
        ? [
            ...current,
            ...targets.where((pkg) => !currentSet.contains(pkg)),
          ]
        : current.where((pkg) => !targets.contains(pkg)).toList();

    if (next.length == current.length) return;

    state = state.copyWith(
      focusProfile: state.focusProfile.copyWith(distractingApps: next),
    );

    _updateFocusProfileInDb();

    /// Update service if session is active
    if (state.activeSession.value != null) {
      await MethodChannelService.instance.updateFocusSession(
        session: state.activeSession.value!,
        profile: state.focusProfile,
      );
    }
  }

  /// Set session type for current focus session.
  void setSessionType(SessionType sessionType) async {
    final profile = await _loadOrSeedFocusProfile(sessionType);
    if (!ref.mounted) return;
    state = state.copyWith(
      focusMode: state.focusMode.copyWith(sessionType: sessionType),
      focusProfile: profile,
    );

    /// Update db
    _updateFocusModeInDb();
  }

  /// Starts a new focus session, either finite or infinite, and saves it to the database.
  ///
  /// Returns a [FocusSession] object representing the newly started session.
  Future<void> startNewSession() async {
    _activeProfileOverride = null;

    /// Insert session to database
    final session = await _dynamicDao.insertFocusSession(
      type: state.focusMode.sessionType,
      durationSecs: state.focusProfile.sessionDuration,
    );
    if (!ref.mounted) return;

    /// Update state and start service and timer
    state = state.copyWith(
      activeSession: session,
      elapsedTimeSec: 0,
    );
    _startSessionServiceAndTimer(session);
  }

  /// Starts a manual-stop (infinite) focus session configured from [schedule].
  /// Returns `false` if another session is already active or [resolvedApps] is empty.
  Future<bool> startSessionForSchedule(
    FocusSchedule schedule, {
    required List<String> resolvedApps,
  }) async {
    if (state.activeSession.value != null || resolvedApps.isEmpty) {
      return false;
    }

    final scheduleProfile = FocusProfile(
      sessionType: schedule.sessionType,
      sessionDuration: 0,
      shouldStartDnd: schedule.shouldStartDnd,
      enforceSession: schedule.enforceSession,
      distractingApps: resolvedApps,
    );
    _activeProfileOverride = scheduleProfile;

    final session = await _dynamicDao.insertFocusSession(
      type: schedule.sessionType,
      durationSecs: 0,
    );
    if (!ref.mounted) return false;

    state = state.copyWith(
      activeSession: session,
      elapsedTimeSec: 0,
      activeScheduleId: schedule.id,
      activeScheduleTitle: schedule.title,
      activeScheduleEnforce: schedule.enforceSession,
    );

    _startSessionServiceAndTimer(
      session,
      profileOverride: scheduleProfile,
      syncService: true,
    );
    return true;
  }

  /// Stops an auto-started scheduled session if its originating schedule was disabled or deleted.
  Future<void> stopScheduledFocusSessionIfMatching(int scheduleId) async {
    if (state.activeScheduleId != scheduleId) return;
    final active = state.activeSession.value;
    if (active == null) return;

    await giveUpOrFinishFocusSession(
      isTheSessionSuccessful: false,
      isFiniteSession: active.durationSecs > 0,
    );
  }

  /// Imports completed or ongoing schedule-triggered sessions started natively
  /// while Flutter was in the background.
  Future<void> syncNativeScheduledSessions() async {
    if (_syncingNativeSessions) return;
    _syncingNativeSessions = true;
    try {
      await _importNativeScheduledSessions();
    } finally {
      _syncingNativeSessions = false;
    }
  }

  Future<void> _importNativeScheduledSessions() async {
    final events =
        await MethodChannelService.instance.consumeScheduledFocusSessionEvents();
    if (events.isEmpty) return;

    final completed = events['completed'] as List<dynamic>? ?? const [];
    bool incremented = false;
    for (final raw in completed) {
      if (raw is! Map) continue;
      final startMs = (raw['startTimeMsEpoch'] as num?)?.toInt() ?? 0;
      final durationSecs = (raw['durationSeconds'] as num?)?.toInt() ?? 0;
      final typeIdx = (raw['sessionTypeIndex'] as num?)?.toInt() ?? 0;
      if (startMs <= 0 || durationSecs <= 0) continue;

      final startDt = DateTime.fromMillisecondsSinceEpoch(startMs);
      final existing = await _dynamicDao.fetchAllSessionsForInterval(
        start: startDt.subtract(const Duration(seconds: 60)),
        end: startDt.add(const Duration(seconds: 60)),
      );
      if (existing.isNotEmpty) {
        final match = existing.first;
        if (match.state != SessionState.successful) {
          await _dynamicDao.updateFocusSessionById(
            match.copyWith(state: SessionState.successful),
          );
          incremented = true;
        }
        continue;
      }

      final sessionType =
          SessionType.values[typeIdx % SessionType.values.length];
      final inserted = await _dynamicDao.insertFocusSession(
        type: sessionType,
        durationSecs: durationSecs,
      );
      await _dynamicDao.updateFocusSessionById(
        inserted.copyWith(
          state: SessionState.successful,
          startDateTime: startDt,
        ),
      );
      incremented = true;
    }

    if (incremented && ref.mounted) {
      _incrementOrResetStreaks();
    }
    if (!ref.mounted) return;

    final activeRaw = events['active'];
    if (activeRaw is Map && state.activeSession.value == null) {
      final startMs = (activeRaw['startTimeMsEpoch'] as num?)?.toInt() ?? 0;
      final durationSecs =
          (activeRaw['durationSeconds'] as num?)?.toInt() ?? 0;
      final typeIdx = (activeRaw['sessionTypeIndex'] as num?)?.toInt() ?? 0;
      final scheduleId = (activeRaw['scheduleId'] as num?)?.toInt();
      final title = activeRaw['title'] as String?;
      final enforce = activeRaw['enforceSession'] as bool?;

      if (startMs > 0 && durationSecs > 0) {
        final startDt = DateTime.fromMillisecondsSinceEpoch(startMs);
        final elapsed = DateTime.now().difference(startDt).inSeconds;
        if (elapsed < durationSecs && state.activeSession.value == null) {
          final sessionType =
              SessionType.values[typeIdx % SessionType.values.length];
          final inserted = await _dynamicDao.insertFocusSession(
            type: sessionType,
            durationSecs: durationSecs,
          );
          final synced = inserted.copyWith(startDateTime: startDt);
          await _dynamicDao.updateFocusSessionById(synced);
          if (!ref.mounted) return;

          state = state.copyWith(
            activeSession: synced,
            elapsedTimeSec: elapsed,
            activeScheduleId: scheduleId,
            activeScheduleTitle: title,
            activeScheduleEnforce: enforce,
          );
          _startSessionServiceAndTimer(synced, syncService: false);
        }
      }
    }
  }

  /// Ends the active focus session, updating its status based on success or failure.
  ///
  /// Updates the session in the database and stops the focus session service.
  Future<void> giveUpOrFinishFocusSession({
    required bool isTheSessionSuccessful,
    required bool isFiniteSession,
  }) async {
    if (state.activeSession.value == null) return;

    /// Cancel active session timer
    _activeSessionTimer?.cancel();

    /// The difference from the session start and now
    final diffFromNow = DateTime.now()
        .difference(state.activeSession.value!.startDateTime)
        .inSeconds;

    /// Valid duration for finite session must be <= active session's duration
    final validDuration = isFiniteSession
        ? min(state.activeSession.value!.durationSecs, diffFromNow)
        : diffFromNow;

    final updatedSession = state.activeSession.value!.copyWith(
      state: isTheSessionSuccessful
          ? SessionState.successful
          : SessionState.failed,
      durationSecs: validDuration,
    );

    /// Update session in database and stop service
    await _dynamicDao.updateFocusSessionById(updatedSession);
    await MethodChannelService.instance.giveUpOrFinishFocusSession(
      isTheSessionSuccessful: isTheSessionSuccessful,
    );
    if (!ref.mounted) return;

    /// Set active session to null
    _activeProfileOverride = null;
    state = state.removeActiveSession();

    if (isTheSessionSuccessful) {
      _incrementOrResetStreaks();
      _sessionSuccessCallback?.call();
    }
  }

  /// Updates the user's streak count in the database.
  /// Increments the streak if it hasn’t been updated today or resets if there is a gap day.
  void _incrementOrResetStreaks({bool shouldIncrement = true}) async {
    /// If streak is already updated then return
    final today = DateTime.now().dateOnly;
    final lastUpdatedDay = state.focusMode.lastTimeStreakUpdated.dateOnly;

    /// Return if already updated today
    if (lastUpdatedDay == today) return;

    /// Reset if have gap in streak
    final oldStreak = state.focusMode.currentStreak;
    final newStreak = shouldIncrement
        ? oldStreak + 1
        : today.difference(lastUpdatedDay).inDays > 1
            ? 0
            : oldStreak;

    state = state.copyWith(
      focusMode: state.focusMode.copyWith(
        currentStreak: newStreak,
        longestStreak: max(newStreak, state.focusMode.longestStreak),
        lastTimeStreakUpdated: shouldIncrement ? today : null,
      ),
    );

    _updateFocusModeInDb();
  }

  /// Saves the current focus mode configuration to the database.
  void _updateFocusModeInDb() async =>
      await _uniqueDao.saveFocusModeSettings(state.focusMode);

  /// Saves the current focus profile configuration to the database.
  void _updateFocusProfileInDb() async =>
      await _dynamicDao.insertFocusProfileBySessionType(state.focusProfile);

  /// Synchronize timer when the app resumes from background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState appState) async {
    /// Mark app as invisible or paused
    if (appState == AppLifecycleState.paused) {
      _isAppPaused = true;
    }

    /// Synchronize timer if resumed after pause or not
    if (appState == AppLifecycleState.resumed && _isAppPaused) {
      _isAppPaused = false;
      await syncNativeScheduledSessions();
      if (!ref.mounted) return;
      if (state.activeSession.value != null) {
        _startSessionServiceAndTimer(
          state.activeSession.value!,
          syncService: state.activeScheduleId == null ||
              _activeProfileOverride != null,
        );
      }
    }
  }
}
