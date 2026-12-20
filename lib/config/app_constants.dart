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
import 'package:intl/intl.dart';
import 'package:mindful/core/enums/app_theme_mode.dart';

class AppConstants {
  // App Defaults
  static const defaultThemeMode = AppThemeMode.system;
  static const defaultMaterialColor = "Indigo";
  static const defaultLocale = "en";
  static const defaultUsername = "Achiever";
  static const defaultDailyFocusGoalSecs = 8 * 3600;

  /// Default daily time limit suggested when adding an app to App blocking.
  static const defaultAppBlockingTimerSec = 30 * 60;
  static const minDailyFocusGoalSecs = 15 * 60;
  static const defaultCurve = Curves.fastEaseInToSlowEaseOut;
  static const defaultAnimDuration = Duration(milliseconds: 350);

  // Custom packages
  static const removedAppPackage = "com.android.removed";
  static const tetheringAppPackage = "com.android.tethering";

  // Assets
  static const appCategoriesAsset = "assets/data/app_categories.json";

  /// Project links
  static const upstreamGithubUrl = "https://github.com/akaMrNagar/Mindful";
  static const githubUrl = "https://github.com/roshansoni-io/anchr";
  static const githubLatestReleaseApiUrl =
      "https://api.github.com/repos/roshansoni-io/anchr/releases/latest";

  static const privacyPolicyUrl =
      "https://roshansoni-io.github.io/anchr/privacy-policy.html";

  /// Links this fork does not provide yet. Keep them blank instead of
  /// pointing users to the upstream project's pages.
  static const bmcUrl = "";
  static const instagramUrl = "";
  static const telegramUrl = "";
  static const supportEmailUrl = "";
  static const faqsUrl = "";

  static String githubChangeLogUrl(String appVersion) =>
      "https://github.com/roshansoni-io/anchr/releases/tag/$appVersion";

  static const githubIssueDirectUrl =
      "https://github.com/roshansoni-io/anchr/issues/new?template=bug_report.yml";

  static const githubSuggestionDirectUrl =
      "https://github.com/roshansoni-io/anchr/issues/new?template=feature_request.yml";

  static const gitHubDonationSectionUrl = "";
  static const githubFeedbackSectionUrl = "";

  /// Returns localized list of days in a week in short
  ///  e.g., ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
  static List<String> daysShort(BuildContext context) {
    List<String> shortDays = [];

    final firstMonday = DateTime(0, 1, 2);
    for (int i = 1; i <= 7; i++) {
      String shortDay =
          DateFormat.E(Localizations.localeOf(context).languageCode)
              .format(firstMonday.add(i.days));
      shortDays.add(shortDay);
    }

    return shortDays;
  }
}
