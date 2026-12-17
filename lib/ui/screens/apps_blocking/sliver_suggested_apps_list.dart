/*
 *
 *  * Copyright (c) 2026 Roshan Soni (https://github.com/roshansoni-io/anchr)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_widget.dart';
import 'package:mindful/models/app_info.dart';
import 'package:mindful/providers/apps/apps_info_provider.dart';
import 'package:mindful/providers/restrictions/apps_restrictions_provider.dart';
import 'package:mindful/ui/common/content_section_header.dart';
import 'package:mindful/ui/common/sliver_implicitly_animated_list.dart';
import 'package:mindful/ui/screens/apps_blocking/app_block_tile.dart';
import 'package:mindful/ui/screens/apps_blocking/suggested_apps.dart';
import 'package:sliver_tools/sliver_tools.dart';

/// Shows the recommended distracting apps which are installed on the device
/// and do not have a daily limit or a restriction group yet.
class SliverSuggestedAppsList extends ConsumerWidget {
  const SliverSuggestedAppsList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appsAsync = ref.watch(appsInfoProvider);
    final restrictions = ref.watch(appsRestrictionsProvider);

    final apps = <AppInfo>[];

    for (final package in suggestedBlockingAppPackages) {
      final app = appsAsync.valueOrNull?[package];
      if (app == null || app.isImpSysApp) continue;

      final restriction = restrictions[package];
      if ((restriction?.timerSec ?? 0) > 0) continue;
      if (restriction?.associatedGroupId != null) continue;

      apps.add(app);
    }

    if (apps.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());

    return MultiSliver(
      children: [
        ContentSectionHeader(
          title: context.locale.suggested_apps_heading,
        ).sliver,
        SliverImplicitlyAnimatedList<AppInfo>(
          items: apps,
          keyBuilder: (app) => app.packageName,
          itemBuilder: (context, index, app, position) => AppBlockTile(
            appInfo: app,
            timerSec: 0,
            position: position,
            isSuggestion: true,
          ),
        ),
      ],
    );
  }
}
