/*
 *
 *  * Copyright (c) 2024 Mindful (https://github.com/akaMrNagar/Mindful)
 *  * Author : Pawan Nagar (https://github.com/akaMrNagar)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/core/database/app_database.dart';
import 'package:mindful/providers/focus/focus_mode_provider.dart';
import 'package:mindful/providers/focus/focus_schedules_provider.dart';

/// Apps treated as distracting for categorization: Focus Mode's global list
/// plus any custom app lists defined by Focus schedules.
final distractingAppsProvider = Provider<Set<String>>((ref) {
  final focusApps = ref.watch(
    focusModeProvider.select((v) => v.focusProfile.distractingApps),
  );
  final schedules = ref.watch(focusSchedulesProvider).valueOrNull ??
      const <FocusSchedule>[];

  return {
    ...focusApps,
    for (final schedule in schedules)
      if (!schedule.syncFocusApps) ...schedule.distractingApps,
  };
});
