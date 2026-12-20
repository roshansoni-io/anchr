/*
 *
 *  * Copyright (c) 2026 Roshan Soni (https://github.com/roshansoni-io/anchr)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:flutter/material.dart';
import 'package:mindful/core/database/app_database.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/models/app_categories.dart';
import 'package:mindful/models/usage_model.dart';

/// High-level screen-time bucket for summarizing app usage on the Focus home tab.
enum AppCategory {
  productive,
  distracting,
  others;

  static AppCategory classify({
    required String packageName,
    required Set<String> distractingApps,
    AppCategory? userCategory,
    AppCategory? knownCategory,
    int? androidCategory,
  }) {
    if (userCategory != null) return userCategory;
    if (distractingApps.contains(packageName)) return AppCategory.distracting;
    if (knownCategory != null) return knownCategory;

    switch (androidCategory) {
      case 0: // CATEGORY_GAME
      case 1: // CATEGORY_AUDIO
      case 2: // CATEGORY_VIDEO
      case 4: // CATEGORY_SOCIAL
        return AppCategory.distracting;
      case 7: // CATEGORY_PRODUCTIVITY
        return AppCategory.productive;
    }

    return AppCategory.others;
  }

  /// Returns true for official and unofficial YouTube video client packages.
  static bool isYoutubePackage(String packageName) =>
      packageName == 'com.google.android.youtube' ||
      packageName.endsWith('.android.youtube');

  /// Splits YouTube screen time into clamped productive and remaining distracting seconds.
  static ({int productive, int distracting}) splitYoutubeScreenTime({
    required int totalSecs,
    required int productiveSecs,
  }) {
    if (totalSecs <= 0) return (productive: 0, distracting: 0);
    final clampedProductive = productiveSecs.clamp(0, totalSecs);
    return (
      productive: clampedProductive,
      distracting: totalSecs - clampedProductive,
    );
  }

  /// Aggregates per-package screen time (seconds) into [AppCategory] totals.
  static Map<AppCategory, int> aggregateByCategory({
    required Iterable<MapEntry<String, int>> screenTimeEntries,
    required Map<String, int> androidCategories,
    required Map<String, AppRestriction> restrictions,
    required Set<String> distractingApps,
    AppCategories? knownCategories,
    Map<String, int> youtubeProductiveSecs = const {},
  }) {
    final totals = {for (final category in AppCategory.values) category: 0};

    for (final entry in screenTimeEntries) {
      if (entry.value <= 0) continue;
      final ytProductive = isYoutubePackage(entry.key)
          ? (youtubeProductiveSecs[entry.key] ?? 0)
          : 0;
      if (ytProductive > 0) {
        final split = splitYoutubeScreenTime(
          totalSecs: entry.value,
          productiveSecs: ytProductive,
        );
        totals[AppCategory.productive] =
            (totals[AppCategory.productive] ?? 0) + split.productive;
        totals[AppCategory.distracting] =
            (totals[AppCategory.distracting] ?? 0) + split.distracting;
        continue;
      }
      final category = classify(
        packageName: entry.key,
        distractingApps: distractingApps,
        userCategory: restrictions[entry.key]?.category,
        knownCategory: knownCategories?[entry.key],
        androidCategory: androidCategories[entry.key],
      );
      totals[category] = (totals[category] ?? 0) + entry.value;
    }

    return totals;
  }

  /// Builds per-day [categoryData] for a single [AppCategory] from [weeklyUsages].
  static Map<DateTime, Map<AppCategory, int>> singleCategoryWeek(
    Map<DateTime, UsageModel> weeklyUsages,
    AppCategory category,
  ) =>
      {
        for (final entry in weeklyUsages.entries)
          entry.key: {category: entry.value.screenTime},
      };

  /// Localized label for this category.
  String label(BuildContext context) => switch (this) {
        AppCategory.productive => context.locale.category_productive_label,
        AppCategory.distracting => context.locale.category_distracting_label,
        AppCategory.others => context.locale.category_others_label,
      };

  /// High-contrast accent color for charts and legends.
  Color color(ColorScheme colorScheme) {
    final isDark = colorScheme.brightness == Brightness.dark;
    return switch (this) {
      AppCategory.productive =>
        isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D),
      AppCategory.distracting =>
        isDark ? const Color(0xFFFB923C) : const Color(0xFFC2410C),
      AppCategory.others =>
        isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280),
    };
  }
}
