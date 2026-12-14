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
import 'package:mindful/core/extensions/ext_date_time.dart';
import 'package:mindful/core/extensions/ext_duration.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/providers/restrictions/bedtime_provider.dart';
import 'package:mindful/ui/common/rounded_container.dart';
import 'package:mindful/ui/common/styled_text.dart';
import 'package:mindful/ui/controllers/tab_controller_provider.dart';

/// Card on the Focus home tab summarizing the next upcoming bedtime/schedule
/// window or showing a clean empty state. Tapping opens the Schedule tab.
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

  bool _isCurrentlyActive(BedtimeSchedule schedule, DateTime now) {
    final nowMins = now.hour * 60 + now.minute;
    final startMins = schedule.scheduleStartTime.toMinutes;
    final endMins = schedule.scheduleEndTime.toMinutes;
    final todayIdx = now.weekday % 7;

    if (endMins > startMins) {
      return schedule.scheduleDays[todayIdx] &&
          nowMins >= startMins &&
          nowMins < endMins;
    }

    if (nowMins >= startMins) {
      return schedule.scheduleDays[todayIdx];
    }

    if (nowMins < endMins) {
      final yesterdayIdx = now.addCalendarDays(-1).weekday % 7;
      return schedule.scheduleDays[yesterdayIdx];
    }

    return false;
  }

  Duration? _timeUntilNextStart(BedtimeSchedule schedule, DateTime now) {
    if (!schedule.isScheduleOn || !schedule.scheduleDays.contains(true)) {
      return null;
    }

    if (_isCurrentlyActive(schedule, now)) {
      return Duration.zero;
    }

    final start = schedule.scheduleStartTime;
    for (var dayOffset = 0; dayOffset <= 7; dayOffset++) {
      final candidateDay = now.addCalendarDays(dayOffset);
      final dayIndex = candidateDay.weekday % 7;
      if (!schedule.scheduleDays[dayIndex]) continue;

      final candidateStart = DateTime(
        candidateDay.year,
        candidateDay.month,
        candidateDay.day,
        start.hour,
        start.minute,
      );

      if (candidateStart.isAfter(now)) {
        return candidateStart.difference(now);
      }
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final schedule = ref.watch(bedtimeScheduleProvider);
    final untilStart = _timeUntilNextStart(schedule, DateTime.now());
    final hasUpcoming = untilStart != null;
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
          if (!hasUpcoming) ...[
            StyledText(
              context.locale.no_upcoming_schedule_title,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
            2.vBox,
            StyledText(
              context.locale.no_upcoming_schedule_subtitle,
              fontSize: 13,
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
                        context.locale.bedtime_tab_title,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                      2.vBox,
                      StyledText(
                        '${schedule.scheduleStartTime.format(context)} – ${schedule.scheduleEndTime.format(context)}',
                        fontSize: 13,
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
                    fontSize: 12,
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
