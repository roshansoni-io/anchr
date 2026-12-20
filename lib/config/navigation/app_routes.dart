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
import 'package:mindful/core/database/app_database.dart';
import 'package:mindful/core/enums/usage_type.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/utils/schedule_utils.dart';
import 'package:mindful/ui/onboarding/onboarding_screen.dart';
import 'package:mindful/ui/screens/active_session/active_session_screen.dart';
import 'package:mindful/ui/screens/app_dashboard/app_dashboard_screen.dart';
import 'package:mindful/ui/screens/apps_blocking/apps_blocking_screen.dart';
import 'package:mindful/ui/screens/change_logs/change_logs_screen.dart';
import 'package:mindful/ui/screens/focus/focus_history_screen.dart';
import 'package:mindful/ui/screens/focus/focus_screen.dart';
import 'package:mindful/ui/screens/home/home_screen.dart';
import 'package:mindful/ui/screens/parental_controls/parental_controls_screen.dart';
import 'package:mindful/ui/screens/restriction_groups/restriction_groups_screen.dart';
import 'package:mindful/ui/screens/schedule/schedule_dashboard_screen.dart';
import 'package:mindful/ui/screens/settings/settings_screen.dart';
import 'package:mindful/ui/screens/shorts_blocking/shorts_blocking_screen.dart';
import 'package:mindful/ui/screens/notifications/notifications_screen.dart';
import 'package:mindful/ui/screens/websites_blocking/websites_blocking_screen.dart';
import 'package:mindful/ui/screens/youtube_productive_mode/youtube_productive_mode_screen.dart';
import 'package:mindful/ui/splash_screen.dart';

class AppRoutes {
  static const String rootSplashPath = '/';
  static const String onboardingPath = '/onboarding';
  static const String changeLogsPath = '/changeLogs';
  static const String settingsPath = '/settings';

  static const String homePath = '/home';
  static const String activeSessionPath = '/activeSession';
  static const String focusModePath = '/focus';
  static const String focusHistoryPath = '/focusHistory';
  static const String scheduleDashboardPath = '/scheduleDashboard';

  static const String parentalControlsPath = '/parentalControls';
  static const String restrictionGroupsPath = '/restrictionGroups';
  static const String appsBlockingPath = '/appsBlocking';
  static const String shortsBlockingPath = '/shortsBlocking';
  static const String youtubeProductiveModePath = '/youtubeProductiveMode';
  static const String websitesBlockingPath = '/websitesBlocking';

  static const String appDashboardPath = '/appDashboard';
  static const String notificationsPath = '/notifications';

  static final Map<String, Widget Function(BuildContext)> routes = {
    /// Root
    rootSplashPath: (context) => const SplashScreen(),

    /// Onboarding screen
    onboardingPath: (context) => OnboardingScreen(
          isOnboardingDone:
              context.resolveParam<bool>("isOnboardingDone") ?? false,
        ),

    /// Change logs screen
    changeLogsPath: (context) => const ChangeLogsScreen(),

    /// Settings screen
    settingsPath: (context) => SettingsScreen(
          initialTabIndex: context.resolveParam<int>("tab"),
        ),

    /// Home screen
    homePath: (context) => HomeScreen(
          initialTabIndex: context.resolveParam<int>("tab"),
          startScheduleId: context.resolveParam<int>("startScheduleId"),
        ),

    /// Parental controls screen
    parentalControlsPath: (context) => const ParentalControlsScreen(),

    /// Restriction groups screen
    restrictionGroupsPath: (context) => const RestrictionGroupsScreen(),

    /// Apps blocking screen
    appsBlockingPath: (context) => const AppsBlockingScreen(),

    /// Shorts blocking screen
    shortsBlockingPath: (context) => const ShortsBlockingScreen(),

    /// YouTube productive mode screen
    youtubeProductiveModePath: (context) => const YoutubeProductiveModeScreen(),

    /// Websites blocking screen
    websitesBlockingPath: (context) => const WebsitesBlockingScreen(),

    /// Notifications list screen
    notificationsPath: (context) => NotificationsScreen(
          initialTabIndex: context.resolveParam<int>("tab"),
        ),

    /// Focus mode screen
    focusModePath: (context) => const FocusScreen(),

    /// Focus history screen
    focusHistoryPath: (context) => const FocusHistoryScreen(),

    /// Active focus session screen
    activeSessionPath: (context) => const ActiveSessionScreen(),

    /// Schedule dashboard screen
    scheduleDashboardPath: (context) => ScheduleDashboardScreen(
          schedule: context.resolveParam<FocusSchedule>("schedule"),
          preset: context.resolveParam<SuggestedSchedulePreset>("preset"),
        ),

    /// App dashboard screen
    appDashboardPath: (context) => AppDashboardScreen(
          packageName: context.resolveParam<String>("package") ?? "",
          initialUsageType:
              UsageType.values[(context.resolveParam<int>("usageType") ?? 0) % 2],
          selectedDay: context.resolveParam<DateTime>("day"),
        ),
  };
}
