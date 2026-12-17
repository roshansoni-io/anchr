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
import 'package:mindful/config/app_constants.dart';
import 'package:mindful/config/hero_tags.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/core/utils/widget_utils.dart';
import 'package:mindful/models/app_info.dart';
import 'package:mindful/providers/apps/apps_info_provider.dart';
import 'package:mindful/providers/restrictions/apps_restrictions_provider.dart';
import 'package:mindful/ui/common/application_icon.dart';
import 'package:mindful/ui/common/default_fab_button.dart';
import 'package:mindful/ui/common/default_list_tile.dart';
import 'package:mindful/ui/common/styled_text.dart';
import 'package:mindful/ui/dialogs/timer_picker_dialog.dart';
import 'package:mindful/ui/screens/apps_blocking/suggested_apps.dart';
import 'package:mindful/ui/transitions/default_hero.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Opens the searchable picker used to add an app to App blocking.
Future<void> showAddAppsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _AddAppsSheet(),
  );
}

class AddAppsFAB extends StatelessWidget {
  const AddAppsFAB({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultFabButton(
      heroTag: HeroTags.addAppsFABTag,
      label: context.locale.add_app_fab_button,
      icon: FluentIcons.add_20_filled,
      onPressed: () => showAddAppsSheet(context),
    );
  }
}

class _AddAppsSheet extends ConsumerStatefulWidget {
  const _AddAppsSheet();

  @override
  ConsumerState<_AddAppsSheet> createState() => _AddAppsSheetState();
}

class _AddAppsSheetState extends ConsumerState<_AddAppsSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _pickAppTimer(AppInfo app) async {
    final newTimer = await showAppTimerPicker(
      context: context,
      appInfo: app,
      heroTag: HeroTags.addAppsSheetTileTag(app.packageName),
      initialTime: AppConstants.defaultAppBlockingTimerSec,
    );

    if (newTimer == null || newTimer <= 0) return;

    await ref
        .read(appsRestrictionsProvider.notifier)
        .updateAppTimer(app.packageName, newTimer);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appsAsync = ref.watch(appsInfoProvider);
    final restrictions = ref.watch(appsRestrictionsProvider);

    final allApps = (appsAsync.valueOrNull?.values ?? const <AppInfo>[])
        .where((app) => !app.isImpSysApp)
        .where(
          (app) => !suggestedBlockingAppPackages.contains(app.packageName),
        )
        .where(
          (app) => (restrictions[app.packageName]?.timerSec ?? 0) == 0,
        )
        .where(
          (app) =>
              _query.isEmpty ||
              app.name.toLowerCase().contains(_query) ||
              app.packageName.toLowerCase().contains(_query),
        )
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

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
                    context.locale.add_app_fab_button,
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
                : allApps.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: StyledText(
                            context.locale.add_apps_empty_list_hint,
                            fontSize: 16,
                            isSubtitle: true,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                        itemCount: allApps.length,
                        itemBuilder: (context, index) {
                          final app = allApps[index];

                          return DefaultHero(
                            tag: HeroTags.addAppsSheetTileTag(app.packageName),
                            child: DefaultListTile(
                              position:
                                  getItemPositionInList(index, allApps.length),
                              leading: ApplicationIcon(appInfo: app),
                              titleText: app.name,
                              subtitleText:
                                  context.locale.app_limit_status_not_set,
                              trailing: const Icon(FluentIcons.add_20_regular),
                              onPressed: () => _pickAppTimer(app),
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
