/*
 *
 *  * Copyright (c) 2024 Mindful (https://github.com/akaMrNagar/Mindful)
 *  * Author : Pawan Nagar (https://github.com/akaMrNagar)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:mindful/core/database/adapters/time_of_day_adapter.dart';
import 'package:mindful/core/database/converters/bool_list_converter.dart';
import 'package:mindful/core/database/converters/enum_list_converter.dart';
import 'package:mindful/core/database/converters/notification_schedule_list_converter.dart';
import 'package:mindful/core/database/converters/string_list_converter.dart';
import 'package:mindful/core/database/converters/youtube_channel_list_converter.dart';
import 'package:mindful/core/database/daos/dynamic_records_dao.dart';
import 'package:mindful/core/database/daos/unique_records_dao.dart';
import 'package:mindful/core/database/tables/app_restriction_table.dart';
import 'package:mindful/core/database/tables/app_usage_table.dart';
import 'package:mindful/core/database/tables/crash_logs_table.dart';
import 'package:mindful/core/database/tables/focus_mode_table.dart';
import 'package:mindful/core/database/tables/focus_profile_table.dart';
import 'package:mindful/core/database/tables/focus_schedules_table.dart';
import 'package:mindful/core/database/tables/focus_sessions_table.dart';
import 'package:mindful/core/database/tables/notification_settings_table.dart';
import 'package:mindful/core/database/tables/notifications_table.dart';
import 'package:mindful/core/database/tables/parental_controls_table.dart';
import 'package:mindful/core/database/tables/mindful_settings_table.dart';
import 'package:mindful/core/database/tables/restriction_groups_table.dart';
import 'package:mindful/core/database/tables/shared_unique_data_table.dart';
import 'package:mindful/core/database/tables/wellbeing_table.dart';
import 'package:mindful/core/enums/app_category.dart';
import 'package:mindful/core/enums/app_theme_mode.dart';
import 'package:mindful/core/enums/default_home_tab.dart';
import 'package:mindful/core/enums/recap_type.dart';
import 'package:mindful/core/enums/reminder_type.dart';
import 'package:mindful/core/enums/schedule_alarm_mode.dart';
import 'package:mindful/core/enums/session_type.dart';
import 'package:mindful/core/enums/session_state.dart';
import 'package:mindful/config/app_constants.dart';
import 'package:mindful/core/enums/platform_features.dart';
import 'package:mindful/core/utils/default_models_utils.dart';
import 'package:mindful/models/notification_schedule.dart';
import 'package:mindful/models/youtube_channel.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    AppRestrictionTable,
    CrashLogsTable,
    FocusModeTable,
    FocusProfileTable,
    FocusSchedulesTable,
    FocusSessionsTable,
    MindfulSettingsTable,
    ParentalControlsTable,
    RestrictionGroupsTable,
    WellbeingTable,
    SharedUniqueDataTable,
    AppUsageTable,
    NotificationSettingsTable,
    NotificationsTable,
  ],
  daos: [UniqueRecordsDao, DynamicRecordsDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async => await m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await customStatement(
              'UPDATE mindful_settings_table SET use_amoled_dark = 1',
            );
          }
          if (from < 3) {
            await m.addColumn(
              wellbeingTable,
              wellbeingTable.youtubeProductiveMode,
            );
            await m.addColumn(
              wellbeingTable,
              wellbeingTable.allowedYoutubeChannels,
            );
          }
        },
      );
}
