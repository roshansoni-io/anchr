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

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/config/app_constants.dart';
import 'package:mindful/config/navigation/app_routes.dart';
import 'package:mindful/core/database/app_database.dart';
import 'package:mindful/core/enums/schedule_alarm_mode.dart';
import 'package:mindful/core/enums/session_type.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_duration.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/core/extensions/ext_widget.dart';
import 'package:mindful/core/utils/schedule_utils.dart';
import 'package:mindful/providers/focus/focus_mode_provider.dart';
import 'package:mindful/providers/focus/focus_schedules_provider.dart';
import 'package:mindful/providers/system/parental_controls_provider.dart';
import 'package:mindful/ui/common/content_section_header.dart';
import 'package:mindful/ui/common/dashed_card.dart';
import 'package:mindful/ui/common/rounded_container.dart';
import 'package:mindful/ui/common/sliver_tabs_bottom_padding.dart';
import 'package:mindful/ui/common/styled_text.dart';

class TabSchedule extends ConsumerStatefulWidget {
  const TabSchedule({super.key});

  @override
  ConsumerState<TabSchedule> createState() => _TabScheduleState();
}

class _TabScheduleState extends ConsumerState<TabSchedule>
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

  bool _canModifySchedule(FocusSchedule schedule) {
    final isActive =
        remainingSecondsIfScheduleActive(schedule, DateTime.now()) > 0;
    if (!isActive) return true;

    final isLockedByEnforce = schedule.enforceSession;
    final isInvincibleRestricted = ref.read(parentalControlsProvider.select(
          (v) => v.isInvincibleModeOn && v.includeFocusSchedules,
        )) &&
        !ref.read(parentalControlsProvider.notifier).isBetweenInvincibleWindow;

    if (isLockedByEnforce || isInvincibleRestricted) {
      context.showSnackAlert(context.locale.invincible_mode_snack_alert);
      return false;
    }
    return true;
  }

  void _openDashboard({
    FocusSchedule? schedule,
    SuggestedSchedulePreset? preset,
  }) {
    if (schedule != null && !_canModifySchedule(schedule)) return;
    Navigator.of(context).pushNamed(
      AppRoutes.scheduleDashboardPath,
      arguments: {
        if (schedule != null) 'schedule': schedule,
        if (preset != null) 'preset': preset,
      },
    );
  }

  void _quickAddPreset(SuggestedSchedulePreset preset) async {
    await ref.read(focusSchedulesProvider.notifier).addFromPreset(preset);
    if (!mounted) return;
    context.showSnackAlert(
      context.locale.schedule_added_snack_alert(preset.title),
      icon: FluentIcons.checkmark_circle_20_filled,
    );
  }

  bool _isPresetAdded(
    SuggestedSchedulePreset preset,
    List<FocusSchedule> existing,
  ) =>
      existing.any(
        (s) =>
            s.title.toLowerCase() == preset.title.toLowerCase() ||
            (s.startTime == preset.startTime && s.endTime == preset.endTime),
      );

  @override
  Widget build(BuildContext context) {
    final schedulesAsync = ref.watch(focusSchedulesProvider);
    final schedules = schedulesAsync.valueOrNull ?? const <FocusSchedule>[];
    final focusAppsCount = ref.watch(
      focusModeProvider.select((v) => v.focusProfile.distractingApps.length),
    );
    final remainingPresets = suggestedSchedulePresets
        .where((p) => !_isPresetAdded(p, schedules))
        .toList();
    final conflictTitlesById = {
      for (final s in schedules)
        if (findConflictingSchedule(s, schedules) case final conflict?)
          s.id: conflict.title,
    };

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        StyledText(
          context.locale.schedule_tab_info,
          fontSize: 14,
          isSubtitle: true,
          height: 1.4,
        ).sliver,

        8.vSliverBox,
        ContentSectionHeader(title: context.locale.your_schedules_heading)
            .sliver,

        if (schedulesAsync.isLoading && schedules.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(child: CircularProgressIndicator()),
            ),
          )
        else if (schedules.isEmpty)
          DashedCard(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: Column(
              children: [
                Icon(
                  FluentIcons.calendar_20_regular,
                  size: 36,
                  color: Theme.of(context).colorScheme.primary,
                ),
                12.vBox,
                StyledText(
                  context.locale.schedules_empty_title,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
                6.vBox,
                StyledText(
                  context.locale.schedules_empty_subtitle,
                  fontSize: 14,
                  height: 1.4,
                  isSubtitle: true,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ).sliver
        else
          SliverList.separated(
            itemCount: schedules.length,
            separatorBuilder: (_, __) => 12.vBox,
            itemBuilder: (context, index) {
              final schedule = schedules[index];
              return _ScheduleCard(
                schedule: schedule,
                conflictTitle: conflictTitlesById[schedule.id],
                focusAppsCount: focusAppsCount,
                onTap: () => _openDashboard(schedule: schedule),
                onToggle: () {
                  if (schedule.isEnabled && !_canModifySchedule(schedule)) {
                    return;
                  }
                  ref
                      .read(focusSchedulesProvider.notifier)
                      .toggleScheduleEnabled(schedule);
                },
              );
            },
          ),

        if (remainingPresets.isNotEmpty) ...[
          12.vSliverBox,
          ContentSectionHeader(
            title: context.locale.suggested_schedules_heading,
          ).sliver,
          SliverList.separated(
            itemCount: remainingPresets.length,
            separatorBuilder: (_, __) => 12.vBox,
            itemBuilder: (context, index) {
              final preset = remainingPresets[index];
              return _SuggestedScheduleCard(
                preset: preset,
                onTapCard: () => _openDashboard(preset: preset),
                onQuickAdd: () => _quickAddPreset(preset),
              );
            },
          ),
        ],

        const SliverTabsBottomPadding(),
      ],
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({
    required this.schedule,
    required this.focusAppsCount,
    required this.onTap,
    required this.onToggle,
    this.conflictTitle,
  });

  final FocusSchedule schedule;
  final int focusAppsCount;
  final String? conflictTitle;
  final VoidCallback onTap;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final untilStart = timeUntilScheduleStart(schedule, now);
    final isActive = untilStart == Duration.zero;
    final appsCount = schedule.syncFocusApps
        ? focusAppsCount
        : schedule.distractingApps.length;
    final dayLabels = AppConstants.daysShort(context);

    return RoundedContainer(
      circularRadius: 20,
      padding: const EdgeInsets.all(16),
      color: isActive
          ? colorScheme.primaryContainer.withValues(alpha: 0.42)
          : colorScheme.surfaceContainer,
      onPressed: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /// Header: Icon, Title, Time & Switch
          Row(
            children: [
              RoundedContainer(
                circularRadius: 14,
                padding: const EdgeInsets.all(11),
                color: schedule.isEnabled
                    ? colorScheme.primaryContainer
                    : colorScheme.surfaceContainerHighest,
                child: Icon(
                  sessionTypeIcons[schedule.sessionType] ??
                      FluentIcons.calendar_20_regular,
                  size: 22,
                  color: schedule.isEnabled
                      ? colorScheme.onPrimaryContainer
                      : colorScheme.onSurfaceVariant,
                ),
              ),
              14.hBox,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StyledText(
                      schedule.title,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    3.vBox,
                    StyledText(
                      '${schedule.startTime.format(context)} – ${schedule.endTime.format(context)} · ${Duration(minutes: schedule.durationInMins).toTimeShort(context)}',
                      fontSize: 14,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
              8.hBox,
              Switch(
                value: schedule.isEnabled,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onChanged: (_) => onToggle(),
              ),
            ],
          ),

          14.vBox,

          /// Status pill + quiet inline metadata
          Wrap(
            spacing: 14,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (untilStart != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isActive
                        ? colorScheme.primary
                        : colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isActive
                            ? FluentIcons.play_circle_20_filled
                            : FluentIcons.clock_20_regular,
                        size: 14,
                        color: isActive
                            ? colorScheme.onPrimary
                            : colorScheme.onSecondaryContainer,
                      ),
                      5.hBox,
                      StyledText(
                        isActive
                            ? context.locale.active_now_label
                            : context.locale
                                .starts_in_label(untilStart.toTimeShort(context)),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: isActive
                            ? colorScheme.onPrimary
                            : colorScheme.onSecondaryContainer,
                      ),
                    ],
                  ),
                ),
              _InlineMeta(
                icon: schedule.alarmMode == ScheduleAlarmMode.alarm
                    ? FluentIcons.alert_20_filled
                    : schedule.alarmMode == ScheduleAlarmMode.chime
                        ? FluentIcons.music_note_1_20_regular
                        : FluentIcons.alert_20_regular,
                label: scheduleAlarmModeLabel(context, schedule.alarmMode),
              ),
              if (schedule.shouldStartDnd)
                const _InlineMeta(
                  icon: FluentIcons.alert_off_20_regular,
                  label: 'DND',
                ),
              _InlineMeta(
                icon: FluentIcons.app_title_20_regular,
                label: context.locale.schedule_apps_count_label(appsCount),
              ),
            ],
          ),

          if (conflictTitle != null) ...[
            12.vBox,
            RoundedContainer(
              circularRadius: 12,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              color: colorScheme.errorContainer.withValues(alpha: 0.7),
              child: Row(
                children: [
                  Icon(
                    FluentIcons.warning_20_regular,
                    size: 16,
                    color: colorScheme.onErrorContainer,
                  ),
                  8.hBox,
                  Expanded(
                    child: StyledText(
                      context.locale.schedule_overlap_warning(conflictTitle!),
                      fontSize: 13,
                      color: colorScheme.onErrorContainer,
                    ),
                  ),
                ],
              ),
            ),
          ],

          14.vBox,

          /// Minimal weekday strip: highlight only active days
          Row(
            children: List.generate(7, (i) {
              final active = i < schedule.days.length && schedule.days[i];
              return Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: active
                      ? BoxDecoration(
                          color: schedule.isEnabled
                              ? colorScheme.primary.withValues(alpha: 0.14)
                              : colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(10),
                        )
                      : null,
                  alignment: Alignment.center,
                  child: StyledText(
                    dayLabels[i],
                    fontSize: 12.5,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    color: active
                        ? (schedule.isEnabled
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant)
                        : colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _SuggestedScheduleCard extends StatelessWidget {
  const _SuggestedScheduleCard({
    required this.preset,
    required this.onTapCard,
    required this.onQuickAdd,
  });

  final SuggestedSchedulePreset preset;
  final VoidCallback onTapCard;
  final VoidCallback onQuickAdd;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final daysSummary = listEquals(preset.days, weekdayScheduleMask)
        ? context.locale.schedule_days_weekdays
        : listEquals(preset.days, weekendScheduleMask)
            ? context.locale.schedule_days_weekends
            : context.locale.schedule_days_everyday;

    return RoundedContainer(
      circularRadius: 20,
      padding: const EdgeInsets.all(16),
      onPressed: onTapCard,
      child: Row(
        children: [
          RoundedContainer(
            circularRadius: 14,
            padding: const EdgeInsets.all(11),
            color: colorScheme.secondaryContainer,
            child: Icon(
              sessionTypeIcons[preset.sessionType] ??
                  FluentIcons.calendar_20_regular,
              size: 22,
              color: colorScheme.onSecondaryContainer,
            ),
          ),
          14.hBox,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StyledText(
                  preset.title,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
                3.vBox,
                StyledText(
                  '${preset.startTime.format(context)} – ${preset.endTime.format(context)} · $daysSummary',
                  fontSize: 13.5,
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w500,
                ),
                4.vBox,
                StyledText(
                  preset.subtitle,
                  fontSize: 13,
                  height: 1.35,
                  isSubtitle: true,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          8.hBox,
          IconButton.filledTonal(
            onPressed: onQuickAdd,
            tooltip: context.locale.create_schedule_fab_button,
            icon: const Icon(FluentIcons.add_20_filled),
          ),
        ],
      ),
    );
  }
}

class _InlineMeta extends StatelessWidget {
  const _InlineMeta({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        5.hBox,
        StyledText(
          label,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: color,
        ),
      ],
    );
  }
}
