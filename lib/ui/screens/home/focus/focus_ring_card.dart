/*
 *
 *  * Copyright (c) 2026 Roshan Soni (https://github.com/roshansoni-io/Mindful)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/config/app_constants.dart';
import 'package:mindful/config/navigation/app_routes.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_duration.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/core/utils/date_time_utils.dart';
import 'package:mindful/providers/focus/dated_focus_provider.dart';
import 'package:mindful/providers/focus/focus_mode_provider.dart';
import 'package:mindful/ui/common/pill_button.dart';
import 'package:mindful/ui/common/progress_ring.dart';
import 'package:mindful/ui/common/rounded_container.dart';
import 'package:mindful/ui/common/styled_text.dart';

/// Hero card on the Focus home tab displaying today's focus progress ring
/// against the configured daily goal and a primary focus session CTA.
class FocusRingCard extends ConsumerWidget {
  const FocusRingCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final goalSecs = ref.watch(
      focusModeProvider.select((v) => v.focusMode.dailyFocusGoalSecs),
    );
    final activeSession = ref.watch(
      focusModeProvider.select((v) => v.activeSession.valueOrNull),
    );
    final elapsedSecs = ref.watch(
      focusModeProvider.select((v) => v.elapsedTimeSec),
    );
    final focusedToday = ref.watch(
      datedFocusProvider(dateToday).select((v) => v.selectedDaysFocusedTime),
    );

    final hasActiveSession = activeSession != null;
    final isFiniteSession = hasActiveSession && activeSession.durationSecs > 0;
    final remainingSecs = isFiniteSession
        ? (activeSession.durationSecs - elapsedSecs)
            .clamp(0, activeSession.durationSecs)
        : elapsedSecs;
    final totalFocusedSecs =
        focusedToday.inSeconds + (hasActiveSession ? elapsedSecs : 0);
    final safeGoalSecs =
        goalSecs > 0 ? goalSecs : AppConstants.defaultDailyFocusGoalSecs;
    final progress = (totalFocusedSecs / safeGoalSecs).clamp(0.0, 1.0);

    final focusedDuration = Duration(seconds: totalFocusedSecs);
    final goalDuration = Duration(seconds: safeGoalSecs);

    final ctaLabel = !hasActiveSession
        ? context.locale.start_focus_timer_button
        : isFiniteSession
            ? context.locale.view_active_session_left_button(
                Duration(seconds: remainingSecs).toTimeShort(context),
              )
            : context.locale.view_active_session_button(
                Duration(seconds: elapsedSecs).toTimeShort(context),
              );

    return RoundedContainer(
      padding: const EdgeInsets.all(20),
      circularRadius: 24,
      onPressed: () =>
          Navigator.of(context).pushNamed(AppRoutes.focusHistoryPath),
      child: Column(
        children: [
          ProgressRing(
            progress: progress,
            size: 196,
            strokeWidth: 14,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasActiveSession) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: StyledText(
                        context.locale.active_session_running_label,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                    6.vBox,
                  ],
                  StyledText(
                    focusedDuration.toTimeShort(context),
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                  ),
                  4.vBox,
                  StyledText(
                    context.locale
                        .focus_goal_label(goalDuration.toTimeShort(context)),
                    fontSize: 13,
                    isSubtitle: true,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          20.vBox,
          PillButton(
            label: ctaLabel,
            icon: hasActiveSession
                ? FluentIcons.timer_20_filled
                : FluentIcons.play_20_filled,
            onPressed: () => Navigator.of(context).pushNamed(
              hasActiveSession
                  ? AppRoutes.activeSessionPath
                  : AppRoutes.focusModePath,
            ),
          ),
        ],
      ),
    );
  }
}
