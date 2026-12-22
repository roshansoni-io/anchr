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
import 'package:mindful/core/database/adapters/time_of_day_adapter.dart';
import 'package:mindful/core/database/app_database.dart';
import 'package:mindful/core/database/daos/dynamic_records_dao.dart';
import 'package:mindful/core/services/drift_db_service.dart';
import 'package:mindful/core/services/method_channel_service.dart';
import 'package:mindful/providers/apps/apps_info_provider.dart';

/// A Riverpod provider that manages a map of group IDs and [RestrictionGroup].
final restrictionGroupsProvider =
    NotifierProvider<RestrictionGroupsNotifier, Map<int, RestrictionGroup>>(
  RestrictionGroupsNotifier.new,
);

class RestrictionGroupsNotifier extends Notifier<Map<int, RestrictionGroup>> {
  late DynamicRecordsDao _dao;

  Set<String> get _installedApps =>
      ref.read(appsInfoProvider).value?.keys.toSet() ?? const {};

  @override
  Map<int, RestrictionGroup> build() {
    _dao = DriftDbService.instance.driftDb.dynamicRecordsDao;
    _init();
    ref.listen(appsInfoProvider, (_, _) => updateGroupsInTrackerService());
    return {};
  }

  /// Initializes the state by loading data from the database.
  Future<void> _init() async {
    final groupsList = await _dao.fetchRestrictionGroups();
    if (!ref.mounted) return;
    state = Map.fromEntries(groupsList.map((e) => MapEntry(e.id, e)));
    await updateGroupsInTrackerService();
  }

  /// Creates a new restriction group and adds it to the state.
  Future<RestrictionGroup> createNewGroup({
    required String groupName,
    required int timerSec,
    required TimeOfDayAdapter activePeriodStart,
    required TimeOfDayAdapter activePeriodEnd,
    required int periodDurationInMins,
    required List<String> distractingApps,
  }) async {
    final newGroup = await _dao.insertRestrictionGroup(
      groupName: groupName,
      timerSec: timerSec,
      activePeriodStart: activePeriodStart,
      activePeriodEnd: activePeriodEnd,
      periodDurationInMins: periodDurationInMins,
      distractingApps: distractingApps,
    );

    if (!ref.mounted) return newGroup;
    state = {...state}..update(
        newGroup.id,
        (value) => newGroup,
        ifAbsent: () => newGroup,
      );
    await updateGroupsInTrackerService();

    return newGroup;
  }

  /// Updates an existing restriction group in the database and state.
  Future<void> updateGroup({required RestrictionGroup group}) async {
    await _dao.updateRestrictionGroupById(group);
    if (!ref.mounted) return;
    state = {...state}..update(
        group.id,
        (value) => group,
        ifAbsent: () => group,
      );
    await updateGroupsInTrackerService();
  }

  /// Removes a restriction group from the database and state.
  Future<void> removeGroup({required RestrictionGroup group}) async {
    await _dao.removeRestrictionGroupById(group);
    if (!ref.mounted) return;
    state = {...state}..remove(group.id);
    await updateGroupsInTrackerService();
  }

  /// Updates the tracker service with the filtered restriction groups.
  ///
  /// This method filters the restriction groups based on installed apps and
  /// their timer settings and updates the tracker service accordingly.
  Future<void> updateGroupsInTrackerService() async {
    if (_installedApps.isEmpty) return;

    final filteredGroups = state.values
        .where(
          (e) =>
              (e.timerSec > 0 || e.periodDurationInMins > 0) &&
              e.distractingApps
                  .where((e) => _installedApps.contains(e))
                  .isNotEmpty,
        )
        .toList();

    await MethodChannelService.instance
        .updateRestrictionsGroups(filteredGroups);
  }
}
