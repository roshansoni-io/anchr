/*
 *
 *  * Copyright (c) 2026 Roshan Soni (https://github.com/roshansoni-io/anchr)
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
import 'package:mindful/config/navigation/app_routes.dart';
import 'package:mindful/core/database/app_database.dart';
import 'package:mindful/core/enums/default_home_tab.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_duration.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/core/utils/schedule_utils.dart';
import 'package:mindful/providers/focus/focus_mode_provider.dart';
import 'package:mindful/providers/focus/focus_schedules_provider.dart';
import 'package:mindful/ui/common/rounded_container.dart';
import 'package:mindful/ui/common/styled_text.dart';
import 'package:mindful/ui/controllers/tab_controller_provider.dart';

/// Card on the Focus home tab summarizing the currently active or next
/// upcoming focus schedule, and allowing manual start when in its window.
class UpcomingScheduleCard extends ConsumerStatefulWidget {
  const UpcomingScheduleCard({super.key});

  @override
  ConsumerState<UpcomingScheduleCard> createState() =>
      _UpcomingScheduleCardState();
}

class _UpcomingScheduleCardState extends ConsumerState<UpcomingScheduleCard>
    with WidgetsBindingObserver {
  Timer? _refreshTicker;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshTicker = Timer.periodic(const Duration(minutes: 1), (_) {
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
    _refreshTicker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _startScheduleFocus(FocusSchedule schedule) async {
    final resolvedApps =
        ref.read(focusSchedulesProvider.notifier).resolveAppsForSchedule(schedule);
    if (resolvedApps.isEmpty) {
      context.showSnackAlert(
        context.locale.focus_session_minimum_apps_snack_alert,
      );
      return;
    }

    final started = await ref
        .read(focusModeProvider.notifier)
        .startSessionForSchedule(schedule, resolvedApps: resolvedApps);

    if (started && mounted) {
      Navigator.of(context).pushNamed(AppRoutes.activeSessionPath);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final schedules = ref.watch(focusSchedulesProvider).valueOrNull ??
        const <FocusSchedule>[];
    final activeSession = ref.watch(
      focusModeProvider.select((v) => v.activeSession.valueOrNull),
    );
    final activeScheduleId = ref.watch(
      focusModeProvider.select((v) => v.activeScheduleId),
    );

    final nextEntry = findActiveOrNextSchedule(schedules, DateTime.now());
    if (nextEntry == null) return const SizedBox.shrink();

    final schedule = nextEntry.$1;
    final waitDuration = nextEntry.$2;
    final isActiveNow = waitDuration == Duration.zero;
    final isRunning =
        activeSession != null && activeScheduleId == schedule.id;
    final canStartNow = isActiveNow && activeSession == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: StyledText(
            context.locale.upcoming_schedule_heading,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            isSubtitle: true,
          ),
        ),
        RoundedContainer(
          padding: const EdgeInsets.all(16),
          circularRadius: 20,
          onPressed: () {
            if (isRunning) {
              Navigator.of(context).pushNamed(AppRoutes.activeSessionPath);
            } else {
              TabControllerProvider.maybeOf(context)
                  ?.animateToTab(DefaultHomeTab.schedule.index);
            }
          },
          child: Row(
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
              if (canStartNow)
                FilledButton.icon(
                  onPressed: () => _startScheduleFocus(schedule),
                  icon: const Icon(
                    FluentIcons.play_20_filled,
                    size: 16,
                  ),
                  label: const Text('Start Focus'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    visualDensity: VisualDensity.compact,
                    shape: const StadiumBorder(),
                  ),
                )
              else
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
                    isRunning
                        ? context.locale.active_session_running_label
                        : isActiveNow
                            ? context.locale.active_now_label
                            : context.locale.starts_in_label(
                                waitDuration.toTimeShort(context),
                              ),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: isActiveNow
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onSecondaryContainer,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
