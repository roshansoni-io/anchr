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
import 'package:mindful/core/utils/string_utils.dart';
import 'package:mindful/providers/notifications/dated_notifications_provider.dart';

/// Groups dated notifications by package and conversation, preserving loading
/// and error states from [datedNotificationsProvider].
final datedConversationProvider = Provider.family<
    AsyncValue<Map<String, List<Notification>>>, m.DateTimeRange>(
  (ref, range) => ref
      .watch(datedNotificationsProvider(range))
      .whenData(_groupNotificationsByPackage),
);

Map<String, List<Notification>> _groupNotificationsByPackage(
  List<Notification> notifications,
) {
  final Map<String, List<Notification>> mapByPackages = {};

  for (final notification in notifications) {
    mapByPackages
        .putIfAbsent(notification.packageName, () => [])
        .add(notification);
  }

  mapByPackages.forEach((packageName, packageNotifications) {
    mapByPackages[packageName] =
        _groupAndSortNotifications(packageNotifications);
  });

  final sortedEntries = mapByPackages.entries.toList()
    ..sort(
      (a, b) => b.value.first.timeStamp.compareTo(a.value.first.timeStamp),
    );

  return Map.fromEntries(sortedEntries);
}

List<Notification> _groupAndSortNotifications(
  List<Notification> notifications,
) {
  final Map<String, Notification> grouped = {};

  for (final notification in notifications) {
    grouped.update(
      notification.key,
      (existing) => existing.copyWith(
        content: '$dotSpaced${notification.content}\n${existing.content}',
      ),
      ifAbsent: () =>
          notification.copyWith(content: '$dotSpaced${notification.content}'),
    );
  }

  final sorted = grouped.values.toList()
    ..sort((a, b) => b.timeStamp.compareTo(a.timeStamp));
  return sorted;
}
