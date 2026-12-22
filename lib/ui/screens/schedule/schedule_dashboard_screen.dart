/*
 *
 *  * Copyright (c) 2026 Anchr (https://github.com/roshansoni-io/anchr)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io/anchr)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/config/app_constants.dart';
import 'package:mindful/config/hero_tags.dart';
import 'package:mindful/core/database/app_database.dart';
import 'package:mindful/core/enums/item_position.dart';
import 'package:mindful/core/enums/schedule_alarm_mode.dart';
import 'package:mindful/core/enums/session_type.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_duration.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/core/extensions/ext_widget.dart';
import 'package:mindful/core/utils/default_models_utils.dart';
import 'package:mindful/core/utils/schedule_utils.dart';
import 'package:mindful/core/utils/widget_utils.dart';
import 'package:mindful/providers/focus/focus_mode_provider.dart';
import 'package:mindful/providers/focus/focus_schedules_provider.dart';
import 'package:mindful/ui/common/content_section_header.dart';
import 'package:mindful/ui/common/default_dropdown_tile.dart';
import 'package:mindful/ui/common/default_fab_button.dart';
import 'package:mindful/ui/common/default_list_tile.dart';
import 'package:mindful/ui/common/device_dnd_tile.dart';
import 'package:mindful/ui/common/rounded_container.dart';
import 'package:mindful/ui/common/scaffold_shell.dart';
import 'package:mindful/ui/common/sliver_distracting_apps_list.dart';
import 'package:mindful/ui/common/sliver_tabs_bottom_padding.dart';
import 'package:mindful/ui/common/styled_text.dart';
import 'package:mindful/ui/common/time_period_start_end_cards.dart';
import 'package:mindful/ui/dialogs/confirmation_dialog.dart';
import 'package:mindful/ui/dialogs/input_field_dialog.dart';
import 'package:mindful/ui/permissions/dnd_switch_tile.dart';
import 'package:mindful/ui/transitions/default_hero.dart';

class ScheduleDashboardScreen extends ConsumerStatefulWidget {
  const ScheduleDashboardScreen({
    super.key,
    this.schedule,
    this.preset,
  });

  final FocusSchedule? schedule;
  final SuggestedSchedulePreset? preset;

  @override
  ConsumerState<ScheduleDashboardScreen> createState() =>
      _ScheduleDashboardScreenState();
}

class _ScheduleDashboardScreenState
    extends ConsumerState<ScheduleDashboardScreen> {
  late FocusSchedule _draft;
  bool _isSaving = false;

  bool get _isEditing => widget.schedule != null;

  @override
  void initState() {
    super.initState();
    _draft = widget.schedule ??
        widget.preset?.toDraftSchedule() ??
        defaultFocusScheduleModel;
  }

  void _updateDuration() {
    _draft = _draft.copyWith(
      durationInMins: _draft.endTime.difference(_draft.startTime).inMinutes,
    );
  }

  void _editTitle() async {
    final nextTitle = await showScheduleTitleInputDialog(
      context: context,
      heroTag: HeroTags.scheduleTitleTileTag,
      initialText: _draft.title,
    );
    if (nextTitle == null || nextTitle.trim().isEmpty) return;
    setState(() => _draft = _draft.copyWith(title: nextTitle.trim()));
  }

  void _toggleDay(int index) {
    final days = _draft.days.toList();
    days[index] = !days[index];
    setState(() => _draft = _draft.copyWith(days: days));
  }

  void _applyDayMask(List<bool> mask) =>
      setState(() => _draft = _draft.copyWith(days: List<bool>.from(mask)));

  void _saveSchedule() async {
    if (_isSaving) return;

    if (!_draft.days.contains(true)) {
      context.showSnackAlert(context.locale.schedule_no_days_snack_alert);
      return;
    }

    if (_draft.durationInMins < 5) {
      context.showSnackAlert(
        context.locale.schedule_minimum_duration_snack_alert,
      );
      return;
    }

    if (!_draft.syncFocusApps && _draft.distractingApps.isEmpty) {
      context.showSnackAlert(
        context.locale.focus_session_minimum_apps_snack_alert,
      );
      return;
    }

    setState(() => _isSaving = true);
    final notifier = ref.read(focusSchedulesProvider.notifier);

    if (_isEditing) {
      await notifier.updateSchedule(_draft);
    } else {
      await notifier.createSchedule(
        title: _draft.title,
        sessionType: _draft.sessionType,
        startTime: _draft.startTime,
        endTime: _draft.endTime,
        days: _draft.days,
        isEnabled: _draft.isEnabled,
        shouldStartDnd: _draft.shouldStartDnd,
        enforceSession: _draft.enforceSession,
        alarmMode: _draft.alarmMode,
        reminderMinsBefore: _draft.reminderMinsBefore,
        syncFocusApps: _draft.syncFocusApps,
        distractingApps: _draft.distractingApps,
      );
    }

    if (mounted) Navigator.of(context).pop();
  }

  void _deleteSchedule() async {
    if (widget.schedule == null) return;
    final confirm = await showConfirmationDialog(
      context: context,
      heroTag: HeroTags.createScheduleFABTag,
      title: context.locale.delete_schedule_dialog_title,
      info: context.locale.delete_schedule_dialog_info(_draft.title),
      icon: FluentIcons.delete_20_filled,
      positiveLabel: context.locale.dialog_button_remove,
    );
    if (!confirm || !mounted) return;
    await ref
        .read(focusSchedulesProvider.notifier)
        .removeSchedule(widget.schedule!);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final allSchedules =
        ref.watch(focusSchedulesProvider).value ?? const <FocusSchedule>[];
    final conflict = findConflictingSchedule(_draft, allSchedules);
    final focusAppsCount = ref.watch(
      focusModeProvider.select((v) => v.focusProfile.distractingApps.length),
    );
    final dayLabels = AppConstants.daysShort(context);

    return ScaffoldShell(
      canGoBack: true,
      items: [
        NavbarItem(
          icon: FluentIcons.calendar_20_regular,
          filledIcon: FluentIcons.calendar_20_filled,
          titleText: _isEditing
              ? _draft.title
              : context.locale.schedule_dashboard_title,
          actions: [
            if (_isEditing)
              IconButton(
                icon: Icon(
                  FluentIcons.delete_20_regular,
                  color: colorScheme.error,
                ),
                onPressed: _deleteSchedule,
              ),
          ],
          fab: DefaultFabButton(
            heroTag: HeroTags.createScheduleFABTag,
            label: _isEditing
                ? context.locale.update_button
                : context.locale.create_button,
            icon: FluentIcons.checkmark_20_filled,
            onPressed: _saveSchedule,
          ),
          sliverBody: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              StyledText(
                context.locale.schedule_dashboard_info,
                fontSize: 14,
                isSubtitle: true,
                height: 1.4,
              ).sliver,
              4.vSliverBox,

              /// Identity & status
              ContentSectionHeader(
                title: context.locale.schedule_details_heading,
              ).sliver,

              DefaultHero(
                tag: HeroTags.scheduleTitleTileTag,
                child: DefaultListTile(
                  position: ItemPosition.top,
                  leadingIcon: sessionTypeIcons[_draft.sessionType] ??
                      FluentIcons.calendar_20_regular,
                  titleText: context.locale.schedule_title_tile_title,
                  subtitleText: _draft.title,
                  trailing: const Icon(FluentIcons.edit_20_regular),
                  onPressed: _editTitle,
                ),
              ).sliver,

              DefaultDropdownTile<SessionType>(
                position: ItemPosition.mid,
                leadingIcon: FluentIcons.door_tag_20_regular,
                titleText: context.locale.focus_profile_tile_title,
                dialogIcon: FluentIcons.door_tag_20_filled,
                value: _draft.sessionType,
                onSelected: (type) => setState(
                  () => _draft = _draft.copyWith(sessionType: type),
                ),
                items: sessionTypeLabels(context)
                    .entries
                    .map((e) => DefaultDropdownItem(label: e.value, value: e.key))
                    .toList(),
              ).sliver,

              DefaultListTile(
                position: ItemPosition.bottom,
                isPrimary: true,
                switchValue: _draft.isEnabled,
                leadingIcon: FluentIcons.power_20_regular,
                titleText: context.locale.schedule_enable_tile_title,
                subtitleText: context.locale.schedule_enable_tile_subtitle,
                onPressed: () => setState(
                  () => _draft = _draft.copyWith(isEnabled: !_draft.isEnabled),
                ),
              ).sliver,

              /// Time & Days
              8.vSliverBox,
              ContentSectionHeader(
                title: context.locale.schedule_time_heading,
              ).sliver,

              RoundedContainer(
                borderRadius: getBorderRadiusFromPosition(ItemPosition.none),
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    TimePeriodStartEndCards(
                      startTime: _draft.startTime,
                      endTime: _draft.endTime,
                      onStartTimeChanged: (t) => setState(() {
                        _draft = _draft.copyWith(startTime: t);
                        _updateDuration();
                      }),
                      onEndTimeChanged: (t) => setState(() {
                        _draft = _draft.copyWith(endTime: t);
                        _updateDuration();
                      }),
                    ),
                    16.vBox,
                    Row(
                      children: [
                        Expanded(
                          child: Divider(color: Theme.of(context).focusColor),
                        ),
                        12.hBox,
                        StyledText(
                          Duration(minutes: _draft.durationInMins)
                              .toTimeFull(context),
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                        if (_draft.endTime.toMinutes <
                            _draft.startTime.toMinutes) ...[
                          6.hBox,
                          StyledText(
                            '(${context.locale.schedule_overnight_label})',
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: colorScheme.primary,
                          ),
                        ],
                        12.hBox,
                        Expanded(
                          child: Divider(color: Theme.of(context).focusColor),
                        ),
                      ],
                    ),
                    16.vBox,
                    Row(
                      children: List.generate(7, (index) {
                        final selected = _draft.days[index];
                        return Expanded(
                          child: RoundedContainer(
                            circularRadius: 200,
                            height: 42,
                            margin: const EdgeInsets.symmetric(horizontal: 2.5),
                            color: selected
                                ? colorScheme.primary
                                : colorScheme.surfaceContainerHigh,
                            onPressed: () => _toggleDay(index),
                            child: StyledText(
                              dayLabels[index],
                              fontSize: 13,
                              isSubtitle: !selected,
                              fontWeight: FontWeight.w600,
                              color: selected ? colorScheme.onPrimary : null,
                            ),
                          ),
                        );
                      }),
                    ),
                    14.vBox,
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        ChoiceChip(
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            context.locale.schedule_days_everyday,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          selected: listEquals(_draft.days, everyDayScheduleMask),
                          onSelected: (_) => _applyDayMask(everyDayScheduleMask),
                        ),
                        ChoiceChip(
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            context.locale.schedule_days_weekdays,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          selected: listEquals(_draft.days, weekdayScheduleMask),
                          onSelected: (_) => _applyDayMask(weekdayScheduleMask),
                        ),
                        ChoiceChip(
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            context.locale.schedule_days_weekends,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          selected: listEquals(_draft.days, weekendScheduleMask),
                          onSelected: (_) => _applyDayMask(weekendScheduleMask),
                        ),
                      ],
                    ),
                  ],
                ),
              ).sliver,

              if (conflict != null) ...[
                10.vSliverBox,
                RoundedContainer(
                  color: colorScheme.errorContainer,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Icon(
                        FluentIcons.warning_20_filled,
                        color: colorScheme.onErrorContainer,
                        size: 20,
                      ),
                      10.hBox,
                      Expanded(
                        child: StyledText(
                          context.locale
                              .schedule_overlap_warning(conflict.title),
                          color: colorScheme.onErrorContainer,
                          fontSize: 13.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ).sliver,
              ],

              /// Alarm & Focus Mode behavior
              8.vSliverBox,
              ContentSectionHeader(
                title: context.locale.schedule_alarm_and_focus_heading,
              ).sliver,

              DefaultDropdownTile<ScheduleAlarmMode>(
                position: ItemPosition.top,
                leadingIcon: FluentIcons.alert_20_regular,
                titleText: context.locale.schedule_alarm_mode_tile_title,
                dialogIcon: FluentIcons.alert_20_filled,
                value: _draft.alarmMode,
                onSelected: (mode) =>
                    setState(() => _draft = _draft.copyWith(alarmMode: mode)),
                items: ScheduleAlarmMode.values
                    .map(
                      (m) => DefaultDropdownItem(
                        label: scheduleAlarmModeLabel(context, m),
                        value: m,
                      ),
                    )
                    .toList(),
              ).sliver,

              DefaultDropdownTile<int>(
                position: ItemPosition.mid,
                leadingIcon: FluentIcons.alert_snooze_20_regular,
                titleText: context.locale.schedule_reminder_tile_title,
                dialogIcon: FluentIcons.alert_snooze_20_filled,
                value: _draft.reminderMinsBefore,
                onSelected: (mins) => setState(
                  () => _draft = _draft.copyWith(reminderMinsBefore: mins),
                ),
                items: [
                  DefaultDropdownItem(
                    label: context.locale.schedule_reminder_off_label,
                    value: 0,
                  ),
                  DefaultDropdownItem(
                    label: context.locale.schedule_reminder_mins_label(5),
                    value: 5,
                  ),
                  DefaultDropdownItem(
                    label: context.locale.schedule_reminder_mins_label(10),
                    value: 10,
                  ),
                  DefaultDropdownItem(
                    label: context.locale.schedule_reminder_mins_label(15),
                    value: 15,
                  ),
                  DefaultDropdownItem(
                    label: context.locale.schedule_reminder_mins_label(30),
                    value: 30,
                  ),
                ],
              ).sliver,

              DndSwitchTile(
                position: ItemPosition.mid,
                switchValue: _draft.shouldStartDnd,
                onPressed: () => setState(
                  () => _draft =
                      _draft.copyWith(shouldStartDnd: !_draft.shouldStartDnd),
                ),
              ).sliver,

              const DeviceDndTile(position: ItemPosition.mid).sliver,

              DefaultListTile(
                position: ItemPosition.bottom,
                switchValue: _draft.enforceSession,
                leadingIcon: FluentIcons.lock_closed_20_regular,
                titleText: context.locale.focus_enforce_tile_title,
                subtitleText: context.locale.schedule_enforce_tile_subtitle,
                onPressed: () => setState(
                  () => _draft =
                      _draft.copyWith(enforceSession: !_draft.enforceSession),
                ),
              ).sliver,

              /// Blocked apps
              8.vSliverBox,
              ContentSectionHeader(
                title: context.locale.schedule_blocked_apps_heading,
              ).sliver,

              DefaultListTile(
                position: ItemPosition.none,
                switchValue: _draft.syncFocusApps,
                leadingIcon: FluentIcons.target_arrow_20_regular,
                titleText: context.locale.schedule_sync_focus_apps_tile_title,
                subtitleText: context.locale
                    .schedule_sync_focus_apps_tile_subtitle(focusAppsCount),
                onPressed: () => setState(() {
                  final nextSync = !_draft.syncFocusApps;
                  final seededApps = !nextSync && _draft.distractingApps.isEmpty
                      ? ref
                          .read(focusModeProvider)
                          .focusProfile
                          .distractingApps
                      : _draft.distractingApps;
                  _draft = _draft.copyWith(
                    syncFocusApps: nextSync,
                    distractingApps: seededApps,
                  );
                }),
              ).sliver,

              if (!_draft.syncFocusApps) ...[
                12.vSliverBox,
                SliverDistractingAppsList(
                  distractingApps: _draft.distractingApps,
                  isInsideModalSheet: false,
                  onSelectionChanged: (package, isSelected) {
                    setState(() {
                      final nextApps = isSelected
                          ? [..._draft.distractingApps, package]
                          : _draft.distractingApps
                              .where((e) => e != package)
                              .toList();
                      _draft = _draft.copyWith(distractingApps: nextApps);
                    });
                  },
                ),
              ],

              if (_isEditing) ...[
                16.vSliverBox,
                DefaultListTile(
                  position: ItemPosition.none,
                  leadingIcon: FluentIcons.delete_20_regular,
                  titleText: context.locale.delete_schedule_dialog_title,
                  subtitleText: context.locale.delete_schedule_tile_subtitle,
                  color: colorScheme.errorContainer,
                  accent: colorScheme.onErrorContainer,
                  onPressed: _deleteSchedule,
                ).sliver,
              ],

              const SliverTabsBottomPadding(),
            ],
          ),
        ),
      ],
    );
  }
}
