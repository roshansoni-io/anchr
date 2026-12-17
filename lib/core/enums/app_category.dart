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
import 'package:mindful/core/extensions/ext_build_context.dart';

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
