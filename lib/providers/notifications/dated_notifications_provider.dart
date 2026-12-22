/*
 *
 *  * Copyright (c) 2024 Mindful (https://github.com/akaMrNagar/Mindful)
 *  * Author : Pawan Nagar (https://github.com/akaMrNagar)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:flutter/material.dart' as m;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/core/database/app_database.dart';
import 'package:mindful/core/database/daos/dynamic_records_dao.dart';
import 'package:mindful/core/services/drift_db_service.dart';

final datedNotificationsProvider = AsyncNotifierProvider.family<
    NotificationsNotifier, List<Notification>, m.DateTimeRange>(
  NotificationsNotifier.new,
);

class NotificationsNotifier extends AsyncNotifier<List<Notification>> {
  final m.DateTimeRange range;
  late DynamicRecordsDao _dao;

  NotificationsNotifier(this.range);

  @override
  Future<List<Notification>> build() async {
    _dao = DriftDbService.instance.driftDb.dynamicRecordsDao;
    return _dao.fetchAllNotificationsForInterval(range: range);
  }

  /// Fetches and updates the state with the latest list of notifications in the provided range.
  Future<bool> refreshNotifications() async {
    final notifications =
        await _dao.fetchAllNotificationsForInterval(range: range);

    if (ref.mounted) state = AsyncData(notifications);
    return true;
  }

  Future<void> markNotificationsAsRead() async {
    final notifications = state.value;
    if (notifications == null) return;

    final ids = notifications.map((e) => e.id).toList();
    await _dao.markNotificationsAsRead(ids);
    if (!ref.mounted) return;
    state = AsyncData(
      notifications.map((e) => e.copyWith(isRead: true)).toList(),
    );
  }

  Future<void> deleteNotification(Notification notification) async {
    final deleted = await _dao.removeNotificationWithId(notification.id);
    if (deleted > 0 && ref.mounted) {
      state = AsyncData(
        [...(state.value ?? []).where((e) => e.id != notification.id)],
      );
    }
  }
}
