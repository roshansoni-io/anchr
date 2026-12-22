/*
 *
 *  * Copyright (c) 2024 Mindful (https://github.com/akaMrNagar/Mindful)
 *  * Author : Pawan Nagar (https://github.com/akaMrNagar)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/config/app_constants.dart';
import 'package:mindful/core/enums/app_category.dart';
import 'package:mindful/core/enums/item_position.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/models/app_info.dart';
import 'package:mindful/models/usage_filter_model.dart';
import 'package:mindful/providers/apps/app_categories_provider.dart';
import 'package:mindful/providers/apps/apps_info_provider.dart';
import 'package:mindful/providers/apps/filtered_packages_provider.dart';
import 'package:mindful/providers/focus/focus_mode_provider.dart';
import 'package:mindful/providers/restrictions/apps_restrictions_provider.dart';
import 'package:mindful/ui/common/application_icon.dart';
import 'package:mindful/ui/common/default_list_tile.dart';
import 'package:mindful/ui/common/search_filter_panel.dart';
import 'package:mindful/ui/common/sliver_shimmer_list.dart';
import 'package:mindful/ui/common/styled_text.dart';
import 'package:sliver_tools/sliver_tools.dart';

class FocusDistractingAppsList extends ConsumerStatefulWidget {
  const FocusDistractingAppsList({super.key});

  @override
  ConsumerState<FocusDistractingAppsList> createState() =>
      _FocusDistractingAppsListState();
}

class _FocusDistractingAppsListState
    extends ConsumerState<FocusDistractingAppsList> {
  UsageFilterModel _filter = UsageFilterModel.constant();
  bool _isDistractingExpanded = true;
  bool _isOthersExpanded = false;

  void _onFilterChanged(UsageFilterModel filter) {
    if (!mounted) return;
    setState(() => _filter = filter);
  }

  void _updateSelection(Iterable<String> packages, bool isSelected) {
    if (!isSelected &&
        ref.read(focusModeProvider).activeSession.value != null) {
      context.showSnackAlert(
        context.locale.focus_distracting_apps_removal_snack_alert,
      );
      return;
    }

    ref
        .read(focusModeProvider.notifier)
        .updateDistractingApps(packages, isSelected);
  }

  @override
  Widget build(BuildContext context) {
    final allApps = ref.watch(filteredPackagesProvider(_filter));
    final appInfos = ref.watch(appsInfoProvider).valueOrNull;
    final restrictions = ref.watch(appsRestrictionsProvider);
    final knownCategories = ref.watch(appCategoriesProvider).valueOrNull;
    final selectedSet = ref
        .watch(focusModeProvider.select((v) => v.focusProfile.distractingApps))
        .toSet();

    final distractingPackages = <String>[];
    final otherPackages = <String>[];
    final selectablePackages = <String>[];

    if (appInfos != null) {
      for (final pkg in allApps.value ?? const <String>[]) {
        final info = appInfos[pkg];
        if (info == null) continue;

        if (!info.isImpSysApp) selectablePackages.add(pkg);

        // Pass empty distractingApps so checking an app keeps it in its section.
        final isDistracting = AppCategory.classify(
              packageName: pkg,
              distractingApps: const {},
              userCategory: restrictions[pkg]?.category,
              knownCategory: knownCategories?[pkg],
              androidCategory: info.category,
            ) ==
            AppCategory.distracting;

        if (isDistracting) {
          distractingPackages.add(pkg);
        } else {
          otherPackages.add(pkg);
        }
      }
    }

    final isAllSelected = selectablePackages.isNotEmpty &&
        selectablePackages.every(selectedSet.contains);
    final isSearching = _filter.query.isNotEmpty;
    final showDistracting = _isDistractingExpanded || isSearching;
    final showOthers = _isOthersExpanded || isSearching;

    return MultiSliver(
      children: [
        SearchFilterPanel(
          filter: _filter,
          isSelectedAll: isAllSelected,
          onFilterChanged: _onFilterChanged,
          onToggleSelectAll: (select) =>
              _updateSelection(selectablePackages, select),
        ),
        SliverAnimatedSwitcher(
          duration: AppConstants.defaultAnimDuration,
          switchInCurve: AppConstants.defaultCurve,
          switchOutCurve: AppConstants.defaultCurve.flipped,
          child: allApps.hasValue && appInfos != null
              ? MultiSliver(
                  children: [
                    if (distractingPackages.isNotEmpty)
                      ..._buildSection(
                        title: context.locale.category_distracting_label,
                        packages: distractingPackages,
                        appInfos: appInfos,
                        selectedSet: selectedSet,
                        isExpanded: showDistracting,
                        onToggleExpand: isSearching
                            ? null
                            : () => setState(
                                  () => _isDistractingExpanded =
                                      !_isDistractingExpanded,
                                ),
                      ),
                    if (otherPackages.isNotEmpty)
                      ..._buildSection(
                        title: context.locale.category_others_label,
                        packages: otherPackages,
                        appInfos: appInfos,
                        selectedSet: selectedSet,
                        isExpanded: showOthers,
                        onToggleExpand: isSearching
                            ? null
                            : () => setState(
                                  () => _isOthersExpanded = !_isOthersExpanded,
                                ),
                      ),
                  ],
                )
              : const SliverShimmerList(),
        ),
      ],
    );
  }

  List<Widget> _buildSection({
    required String title,
    required List<String> packages,
    required Map<String, AppInfo> appInfos,
    required Set<String> selectedSet,
    required bool isExpanded,
    required VoidCallback? onToggleExpand,
  }) {
    var selectableCount = 0;
    var selectedCount = 0;
    for (final pkg in packages) {
      if (appInfos[pkg]?.isImpSysApp ?? true) continue;
      selectableCount++;
      if (selectedSet.contains(pkg)) selectedCount++;
    }

    return [
      _CollapsibleSectionHeader(
        key: ValueKey('header_$title'),
        title: '$title ($selectedCount/$selectableCount)',
        isExpanded: isExpanded,
        onTap: onToggleExpand,
      ),
      if (isExpanded)
        SliverList.builder(
          key: ValueKey('list_$title'),
          itemCount: packages.length,
          itemBuilder: (context, index) {
            final packageName = packages[index];
            final appInfo = appInfos[packageName]!;
            final isSelected = selectedSet.contains(packageName);

            return DefaultListTile(
              isSelected: appInfo.isImpSysApp ? null : isSelected,
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              position: _resolvePosition(index, packages.length),
              leading: ApplicationIcon(appInfo: appInfo, size: 16),
              titleText: appInfo.name,
              onPressed: () {
                if (appInfo.isImpSysApp) {
                  context.showSnackAlert(
                    context.locale.imp_distracting_apps_snack_alert,
                  );
                  return;
                }

                _updateSelection([packageName], !isSelected);
              },
            );
          },
        ),
    ];
  }

  ItemPosition _resolvePosition(int index, int length) {
    if (length == 1) return ItemPosition.none;
    if (index == 0) return ItemPosition.top;
    if (index == length - 1) return ItemPosition.bottom;
    return ItemPosition.mid;
  }
}

class _CollapsibleSectionHeader extends StatelessWidget {
  const _CollapsibleSectionHeader({
    super.key,
    required this.title,
    required this.isExpanded,
    required this.onTap,
  });

  final String title;
  final bool isExpanded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Row(
            children: [
              Expanded(
                child: StyledText(
                  title,
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (onTap != null)
                AnimatedRotation(
                  turns: isExpanded ? 0.5 : 0,
                  duration: AppConstants.defaultAnimDuration,
                  curve: AppConstants.defaultCurve,
                  child: Icon(
                    FluentIcons.chevron_down_20_regular,
                    size: 18,
                    color: primaryColor,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
