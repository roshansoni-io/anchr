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
import 'package:mindful/models/app_info.dart';
import 'package:mindful/providers/apps/apps_info_provider.dart';
import 'package:mindful/providers/restrictions/apps_restrictions_provider.dart';
import 'package:mindful/ui/common/sliver_implicitly_animated_list.dart';
import 'package:mindful/ui/common/sliver_shimmer_list.dart';
import 'package:mindful/ui/common/styled_text.dart';
import 'package:mindful/ui/screens/apps_blocking/app_block_tile.dart';

/// Lists every installed app which currently has a daily time limit.
class SliverBlockedAppsList extends ConsumerWidget {
  const SliverBlockedAppsList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appsAsync = ref.watch(appsInfoProvider);
    final restrictions = ref.watch(appsRestrictionsProvider);

    final apps = (appsAsync.valueOrNull?.values ?? const <AppInfo>[])
        .where(
          (app) =>
              !app.isImpSysApp &&
              (restrictions[app.packageName]?.timerSec ?? 0) > 0,
        )
        .toList()
      ..sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );

    if (appsAsync.isLoading && apps.isEmpty) {
      return const SliverShimmerList(
        includeSubtitle: true,
        includeTrailing: true,
      );
    }

    if (apps.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: StyledText(
            context.locale.blocked_apps_empty_list_hint,
            fontSize: 14,
            isSubtitle: true,
          ),
        ),
      );
    }

    return SliverImplicitlyAnimatedList<AppInfo>(
      items: apps,
      keyBuilder: (app) => app.packageName,
      itemBuilder: (context, index, app, position) => AppBlockTile(
        appInfo: app,
        timerSec: restrictions[app.packageName]?.timerSec ?? 0,
        position: position,
      ),
    );
  }
}
