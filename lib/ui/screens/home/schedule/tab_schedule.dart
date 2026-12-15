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
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_duration.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/core/extensions/ext_widget.dart';
import 'package:mindful/core/utils/schedule_utils.dart';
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
    required this.onTap,
    required this.onToggle,
    this.conflictTitle,
  });

  final FocusSchedule schedule;
  final String? conflictTitle;
  final VoidCallback onTap;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final untilStart = timeUntilScheduleStart(schedule, now);
    final isActive = untilStart == Duration.zero;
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
          /// Title, time range and enable switch
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StyledText(
                      schedule.title,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w600,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    4.vBox,
                    StyledText(
                      '${schedule.startTime.format(context)} – ${schedule.endTime.format(context)} · ${Duration(minutes: schedule.durationInMins).toTimeShort(context)}',
                      fontSize: 13.5,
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

          12.vBox,

          /// Active days + status, text only
          Row(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  children: List.generate(7, (i) {
                    final active =
                        i < schedule.days.length && schedule.days[i];
                    return Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: StyledText(
                        dayLabels[i],
                        fontSize: 12,
                        fontWeight:
                            active ? FontWeight.w600 : FontWeight.w500,
                        color: active
                            ? (schedule.isEnabled
                                ? colorScheme.primary
                                : colorScheme.onSurfaceVariant)
                            : colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.35),
                      ),
                    );
                  }),
                ),
              ),
              12.hBox,
              if (untilStart != null)
                Expanded(
                  child: StyledText(
                    isActive
                        ? context.locale.active_now_label
                        : context.locale.starts_in_label(
                            untilStart.toTimeShort(context),
                          ),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    color: isActive
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),

          if (conflictTitle != null) ...[
            10.vBox,
            Row(
              children: [
                Icon(
                  FluentIcons.warning_20_regular,
                  size: 14,
                  color: colorScheme.error,
                ),
                6.hBox,
                Expanded(
                  child: StyledText(
                    context.locale.schedule_overlap_warning(conflictTitle!),
                    fontSize: 12,
                    color: colorScheme.error,
                  ),
                ),
              ],
            ),
          ],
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StyledText(
                  preset.title,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
                4.vBox,
                StyledText(
                  '${preset.startTime.format(context)} – ${preset.endTime.format(context)} · $daysSummary',
                  fontSize: 13,
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w500,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                4.vBox,
                StyledText(
                  preset.subtitle,
                  fontSize: 12.5,
                  height: 1.3,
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
