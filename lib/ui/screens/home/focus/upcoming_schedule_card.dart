/*
 *
 *  * Copyright (c) 2026 Roshan Soni (https://github.com/roshansoni-io/Mindful)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'dart:async';

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/core/database/app_database.dart';
import 'package:mindful/core/enums/default_home_tab.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_duration.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/core/utils/schedule_utils.dart';
import 'package:mindful/providers/focus/focus_schedules_provider.dart';
import 'package:mindful/ui/common/rounded_container.dart';
import 'package:mindful/ui/common/styled_text.dart';
import 'package:mindful/ui/controllers/tab_controller_provider.dart';

/// Card on the Focus home tab summarizing the currently running or next
/// upcoming focus schedule, or showing a clean empty state.
class UpcomingScheduleCard extends ConsumerStatefulWidget {
  const UpcomingScheduleCard({super.key});

  @override
  ConsumerState<UpcomingScheduleCard> createState() =>
      _UpcomingScheduleCardState();
}

class _UpcomingScheduleCardState extends ConsumerState<UpcomingScheduleCard>
    with WidgetsBindingObserver {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final schedules =
        ref.watch(focusSchedulesProvider).valueOrNull ?? const <FocusSchedule>[];
    final nextEntry = findActiveOrNextSchedule(schedules, DateTime.now());
    final hasUpcoming = nextEntry != null;
    final schedule = nextEntry?.$1;
    final untilStart = nextEntry?.$2;
    final isActiveNow = untilStart == Duration.zero;

    return RoundedContainer(
      padding: const EdgeInsets.all(18),
      circularRadius: 20,
      onPressed: () => TabControllerProvider.maybeOf(context)
          ?.animateToTab(DefaultHomeTab.schedule.index),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                FluentIcons.calendar_20_regular,
                size: 18,
                color: colorScheme.primary,
              ),
              8.hBox,
              Expanded(
                child: StyledText(
                  context.locale.upcoming_schedule_heading,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Icon(
                FluentIcons.chevron_right_20_regular,
                size: 18,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          12.vBox,
          if (!hasUpcoming || schedule == null || untilStart == null) ...[
            StyledText(
              context.locale.no_upcoming_schedule_title,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
            4.vBox,
            StyledText(
              context.locale.no_upcoming_schedule_subtitle,
              fontSize: 14,
              height: 1.35,
              isSubtitle: true,
            ),
          ] else
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StyledText(
                        schedule.title,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      3.vBox,
                      StyledText(
                        '${schedule.startTime.format(context)} – ${schedule.endTime.format(context)}',
                        fontSize: 14,
                        isSubtitle: true,
                      ),
                    ],
                  ),
                ),
                12.hBox,
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isActiveNow
                        ? colorScheme.primaryContainer
                        : colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: StyledText(
                    isActiveNow
                        ? context.locale.active_now_label
                        : context.locale
                            .starts_in_label(untilStart.toTimeShort(context)),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: isActiveNow
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onSecondaryContainer,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
