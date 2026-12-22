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
import 'package:mindful/core/database/app_database.dart';
import 'package:mindful/core/services/method_channel_service.dart';
import 'package:mindful/core/utils/default_models_utils.dart';
import 'package:mindful/providers/persistent_settings_notifier.dart';

/// A Riverpod provider that manages [SharedUniqueData].
final sharedUniqueDataProvider =
    NotifierProvider<SharedDataNotifier, SharedUniqueData>(
  SharedDataNotifier.new,
);

class SharedDataNotifier extends PersistentSettingsNotifier<SharedUniqueData> {
  @override
  SharedUniqueData get defaultState => defaultSharedUniqueDataModel;

  @override
  Future<SharedUniqueData> loadFromDb() => dao.loadSharedData();

  @override
  Future<void> onLoaded(SharedUniqueData loaded) =>
      MethodChannelService.instance.updateExcludedApps(loaded.excludedApps);

  @override
  void onPersist(SharedUniqueData next) => dao.saveSharedData(next);

  /// Include or Exclude an app from total usage statistics
  void includeExcludeApp(String appPackage, bool shouldInclude) async {
    state = state.copyWith(
      excludedApps: shouldInclude
          ? [...state.excludedApps, appPackage]
          : [...state.excludedApps.where((e) => e != appPackage)],
    );

    await MethodChannelService.instance.updateExcludedApps(state.excludedApps);
  }
}
