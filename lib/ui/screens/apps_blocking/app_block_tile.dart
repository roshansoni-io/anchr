/*
 *
 *  * Copyright (c) 2026 Roshan Soni (https://github.com/roshansoni-io/anchr)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/config/app_constants.dart';
import 'package:mindful/config/hero_tags.dart';
import 'package:mindful/config/navigation/app_routes.dart';
import 'package:mindful/core/enums/item_position.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_duration.dart';
import 'package:mindful/models/app_info.dart';
import 'package:mindful/providers/restrictions/apps_restrictions_provider.dart';
import 'package:mindful/providers/system/parental_controls_provider.dart';
import 'package:mindful/ui/common/application_icon.dart';
import 'package:mindful/ui/common/default_list_tile.dart';
import 'package:mindful/ui/common/default_slide_to_remove.dart';
import 'package:mindful/ui/dialogs/timer_picker_dialog.dart';
import 'package:mindful/ui/transitions/default_hero.dart';

/// Tile used for an app on the App blocking page.
///
/// When [isSuggestion] is true the tile represents one of the recommended
/// distracting apps and sets a default limit when tapped. Otherwise it shows
/// an app which already has a daily limit and can be removed by swiping.
class AppBlockTile extends ConsumerWidget {
  const AppBlockTile({
    super.key,
    required this.appInfo,
    required this.timerSec,
    required this.position,
    this.isSuggestion = false,
  });

  final AppInfo appInfo;
  final int timerSec;
  final ItemPosition position;
  final bool isSuggestion;

  bool get _hasLimit => timerSec > 0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;

    final tile = DefaultListTile(
      position: isSuggestion ? position : ItemPosition.fit,
      margin: isSuggestion ? null : EdgeInsets.zero,
      leading: ApplicationIcon(appInfo: appInfo),
      titleText: appInfo.name,
      subtitleText: _hasLimit
          ? Duration(seconds: timerSec).toTimeFull(context)
          : context.locale.app_limit_status_not_set,
      trailing: _hasLimit
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  FluentIcons.timer_20_filled,
                  color: colorScheme.primary,
                ),
                IconButton(
                  icon: const Icon(FluentIcons.chevron_right_20_regular),
                  onPressed: () => Navigator.of(context).pushNamed(
                    AppRoutes.appDashboardPath,
                    arguments: {"package": appInfo.packageName},
                  ),
                ),
              ],
            )
          : const Icon(FluentIcons.add_20_regular),
      onPressed: () => _pickAppTimer(context, ref),
    );

    return DefaultHero(
      tag: isSuggestion
          ? HeroTags.suggestedAppTileTag(appInfo.packageName)
          : HeroTags.blockedAppTileTag(appInfo.packageName),
      child: isSuggestion
          ? tile
          : DefaultSlideToRemove(
              key: Key(appInfo.packageName),
              position: position,
              onDismiss: () => _removeLimit(context, ref),
              child: tile,
            ),
    );
  }

  /// Opens the daily limit picker and saves the selected duration.
  Future<void> _pickAppTimer(BuildContext context, WidgetRef ref) async {
    if (_hasLimit && _isRestrictedByInvincibleMode(ref)) {
      context.showSnackAlert(context.locale.invincible_mode_snack_alert);
      return;
    }

    final newTimer = await showAppTimerPicker(
      context: context,
      appInfo: appInfo,
      heroTag: isSuggestion
          ? HeroTags.suggestedAppTileTag(appInfo.packageName)
          : HeroTags.blockedAppTileTag(appInfo.packageName),
      initialTime:
          isSuggestion ? AppConstants.defaultAppBlockingTimerSec : timerSec,
    );

    if (newTimer == null || newTimer == timerSec) return;

    await ref
        .read(appsRestrictionsProvider.notifier)
        .updateAppTimer(appInfo.packageName, newTimer);
  }

  /// Clears the daily limit, keeping any other app restrictions intact.
  void _removeLimit(BuildContext context, WidgetRef ref) {
    if (_isRestrictedByInvincibleMode(ref)) {
      context.showSnackAlert(context.locale.invincible_mode_snack_alert);
      return;
    }

    ref
        .read(appsRestrictionsProvider.notifier)
        .updateAppTimer(appInfo.packageName, 0);
  }

  bool _isRestrictedByInvincibleMode(WidgetRef ref) =>
      ref.read(parentalControlsProvider.select(
        (v) => v.isInvincibleModeOn && v.includeAppsTimer,
      )) &&
      !ref.read(parentalControlsProvider.notifier).isBetweenInvincibleWindow;
}
