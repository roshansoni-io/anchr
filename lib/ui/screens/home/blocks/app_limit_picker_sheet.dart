/*
 *
 *  * Copyright (c) 2026 Roshan Soni (https://github.com/roshansoni-io/Mindful)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/config/navigation/app_routes.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_duration.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/core/utils/widget_utils.dart';
import 'package:mindful/models/app_info.dart';
import 'package:mindful/providers/apps/apps_info_provider.dart';
import 'package:mindful/providers/restrictions/apps_restrictions_provider.dart';
import 'package:mindful/ui/common/application_icon.dart';
import 'package:mindful/ui/common/default_list_tile.dart';
import 'package:mindful/ui/common/styled_text.dart';
import 'package:mindful/ui/dialogs/timer_picker_dialog.dart';
import 'package:mindful/ui/transitions/default_hero.dart';

/// Opens a searchable bottom sheet listing installed apps so the user can
/// add or edit daily usage limits directly from the Blocks tab.
Future<void> showAppLimitPickerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _AppLimitPickerSheet(),
  );
}

class _AppLimitPickerSheet extends ConsumerStatefulWidget {
  const _AppLimitPickerSheet();

  @override
  ConsumerState<_AppLimitPickerSheet> createState() =>
      _AppLimitPickerSheetState();
}

class _AppLimitPickerSheetState extends ConsumerState<_AppLimitPickerSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _pickAppTimer(AppInfo app, int currentTimerSec) async {
    final newTimer = await showAppTimerPicker(
      context: context,
      appInfo: app,
      heroTag: 'blocks.appLimit.${app.packageName}',
      initialTime: currentTimerSec,
    );

    if (newTimer != null && newTimer != currentTimerSec) {
      await ref
          .read(appsRestrictionsProvider.notifier)
          .updateAppTimer(app.packageName, newTimer);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appsAsync = ref.watch(appsInfoProvider);
    final restrictions = ref.watch(appsRestrictionsProvider);

    final allApps = (appsAsync.valueOrNull?.values ?? const <AppInfo>[])
        .where((app) => !app.isImpSysApp)
        .where(
          (app) =>
              _query.isEmpty ||
              app.name.toLowerCase().contains(_query) ||
              app.packageName.toLowerCase().contains(_query),
        )
        .toList()
      ..sort((a, b) {
        final aHasTimer = (restrictions[a.packageName]?.timerSec ?? 0) > 0;
        final bHasTimer = (restrictions[b.packageName]?.timerSec ?? 0) > 0;
        if (aHasTimer != bHasTimer) return aHasTimer ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) => Column(
        children: [
          12.vBox,
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          14.vBox,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: StyledText(
                    context.locale.apps_blocking_tile_title,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                IconButton(
                  icon: const Icon(FluentIcons.dismiss_20_regular),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: TextField(
              controller: _searchController,
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: context.locale.search_apps_hint,
                prefixIcon: const Icon(FluentIcons.search_20_regular),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(FluentIcons.dismiss_circle_20_regular),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: colorScheme.surfaceContainerLow,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: appsAsync.isLoading && allApps.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                    itemCount: allApps.length,
                    itemBuilder: (context, index) {
                      final app = allApps[index];
                      final timerSec = restrictions[app.packageName]?.timerSec ?? 0;
                      final hasLimit = timerSec > 0;

                      return DefaultHero(
                        tag: 'blocks.appLimit.${app.packageName}',
                        child: DefaultListTile(
                          position: getItemPositionInList(index, allApps.length),
                          leading: ApplicationIcon(appInfo: app),
                          titleText: app.name,
                          subtitleText: hasLimit
                              ? Duration(seconds: timerSec).toTimeFull(context)
                              : context.locale.permission_status_off,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                hasLimit
                                    ? FluentIcons.timer_20_filled
                                    : FluentIcons.timer_20_regular,
                                color: hasLimit
                                    ? colorScheme.primary
                                    : colorScheme.onSurfaceVariant,
                              ),
                              IconButton(
                                icon: const Icon(
                                  FluentIcons.chevron_right_20_regular,
                                ),
                                onPressed: () => Navigator.of(context).pushNamed(
                                  AppRoutes.appDashboardPath,
                                  arguments: {'package': app.packageName},
                                ),
                              ),
                            ],
                          ),
                          onPressed: () => _pickAppTimer(app, timerSec),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
