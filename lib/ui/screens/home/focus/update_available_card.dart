/*
 *
 *  * Copyright (c) 2026 anchr (https://github.com/roshansoni-io/anchr)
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
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/core/services/method_channel_service.dart';
import 'package:mindful/providers/system/app_update_provider.dart';
import 'package:mindful/ui/common/rounded_container.dart';
import 'package:mindful/ui/common/styled_text.dart';

/// Compact dismissible banner shown on Home when a newer release is available.
class UpdateAvailableCard extends ConsumerWidget {
  const UpdateAvailableCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final updateInfo = ref.watch(appUpdateProvider).valueOrNull;
    final dismissedAsync = ref.watch(dismissedUpdateVersionProvider);
    final latestVersion = updateInfo?.latestVersion ?? '';

    if (updateInfo == null ||
        !updateInfo.isAvailable ||
        latestVersion.isEmpty ||
        dismissedAsync.isLoading ||
        dismissedAsync.valueOrNull == latestVersion) {
      return const SizedBox.shrink();
    }

    final colorScheme = Theme.of(context).colorScheme;
    return RoundedContainer(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      circularRadius: 20,
      color: colorScheme.secondaryContainer,
      onPressed: () => MethodChannelService.instance.launchUrl(
        updateInfo.releaseUrl ?? AppConstants.githubUrl,
      ),
      child: Row(
        children: [
          Icon(
            FluentIcons.arrow_download_20_regular,
            color: colorScheme.onSecondaryContainer,
          ),
          12.hBox,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StyledText(
                  context.locale.app_update_tile_title,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSecondaryContainer,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                2.vBox,
                StyledText(
                  context.locale.app_update_available_subtitle(latestVersion),
                  fontSize: 13,
                  color: colorScheme.onSecondaryContainer.withValues(alpha: 0.8),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: context.locale.development_dialog_button_close,
            icon: Icon(
              FluentIcons.dismiss_16_regular,
              color: colorScheme.onSecondaryContainer,
            ),
            onPressed: () => ref
                .read(dismissedUpdateVersionProvider.notifier)
                .dismiss(latestVersion),
          ),
        ],
      ),
    );
  }
}
