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
import 'package:mindful/core/enums/app_category.dart';
import 'package:mindful/core/enums/item_position.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_date_time.dart';
import 'package:mindful/core/extensions/ext_duration.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/core/extensions/ext_widget.dart';
import 'package:mindful/core/utils/date_time_utils.dart';
import 'package:mindful/core/utils/widget_utils.dart';
import 'package:mindful/providers/restrictions/wellbeing_provider.dart';
import 'package:mindful/providers/system/permissions_provider.dart';
import 'package:mindful/providers/usage/youtube_productive_time_provider.dart';
import 'package:mindful/ui/common/content_section_header.dart';
import 'package:mindful/ui/common/default_fab_button.dart';
import 'package:mindful/ui/common/default_list_tile.dart';
import 'package:mindful/ui/common/default_refresh_indicator.dart';
import 'package:mindful/ui/common/rounded_container.dart';
import 'package:mindful/ui/common/scaffold_shell.dart';
import 'package:mindful/ui/common/search_bar.dart';
import 'package:mindful/ui/common/styled_text.dart';
import 'package:mindful/ui/permissions/accessibility_permission_card.dart';
import 'package:mindful/ui/screens/youtube_productive_mode/add_youtube_channel_sheet.dart';

class YoutubeProductiveModeScreen extends ConsumerStatefulWidget {
  const YoutubeProductiveModeScreen({super.key});

  @override
  ConsumerState<YoutubeProductiveModeScreen> createState() =>
      _YoutubeProductiveModeScreenState();
}

class _YoutubeProductiveModeScreenState
    extends ConsumerState<YoutubeProductiveModeScreen>
    with WidgetsBindingObserver {
  String _channelFilter = '';
  bool _isActive = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(_refreshProductiveTime);
  }

  @override
  void activate() {
    super.activate();
    _isActive = true;
  }

  @override
  void deactivate() {
    _isActive = false;
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && _isActive) {
      _refreshProductiveTime();
    }
  }

  Future<void> _refreshProductiveTime() async {
    if (!mounted || !_isActive) return;
    final range = dateToday.weekRange;
    ref.invalidate(youtubeProductiveWeeklyTimeProvider(range));
    await ref.read(youtubeProductiveWeeklyTimeProvider(range).future);
  }

  @override
  Widget build(BuildContext context) {
    final productiveMode =
        ref.watch(wellBeingProvider.select((v) => v.youtubeProductiveMode));
    final allowedChannels = ref.watch(
      wellBeingProvider.select((v) => v.allowedYoutubeChannels),
    );
    final filterQuery = _channelFilter.trim().toLowerCase();
    final filteredChannels = filterQuery.isEmpty
        ? allowedChannels
        : allowedChannels
            .where(
              (c) =>
                  c.displayHandle.toLowerCase().contains(filterQuery) ||
                  c.name.toLowerCase().contains(filterQuery),
            )
            .toList();
    final haveAccessibilityPermission = ref.watch(
      permissionProvider.select((v) => v.haveAccessibilityPermission),
    );
    final todayProductiveSecs = ref.watch(todayYoutubeProductiveTotalSecProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final productiveColor = AppCategory.productive.color(colorScheme);
    final isActivelyTracking =
        haveAccessibilityPermission && productiveMode && todayProductiveSecs > 0;
    final channelsHeading = allowedChannels.isEmpty
        ? context.locale.youtube_allowed_channels_heading
        : '${context.locale.youtube_allowed_channels_heading} · ${allowedChannels.length}';

    return ScaffoldShell(
      items: [
        NavbarItem(
          icon: FluentIcons.video_person_20_regular,
          filledIcon: FluentIcons.video_person_20_filled,
          titleText: context.locale.youtube_productive_mode_page_title,
          fab: DefaultFabButton(
            heroTag: 'add_youtube_channel_fab',
            label: context.locale.youtube_add_channel_tile_title,
            icon: FluentIcons.add_20_filled,
            onPressed: () => showAddYoutubeChannelSheet(context),
          ),
          sliverBody: DefaultRefreshIndicator(
            onRefresh: _refreshProductiveTime,
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                StyledText(context.locale.youtube_productive_mode_page_info)
                    .sliver,
                12.vSliverBox,

                RoundedContainer(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  circularRadius: 24,
                  child: Row(
                    children: [
                      Icon(
                        isActivelyTracking
                            ? FluentIcons.checkmark_circle_20_regular
                            : FluentIcons.clock_20_regular,
                        color: isActivelyTracking
                            ? productiveColor
                            : colorScheme.onSurfaceVariant,
                      ),
                      12.hBox,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            StyledText(
                              context
                                  .locale.youtube_productive_screen_time_today,
                              fontSize: 12,
                              isSubtitle: true,
                            ),
                            2.vBox,
                            StyledText(
                              Duration(seconds: todayProductiveSecs)
                                  .toTimeShort(context),
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ).sliver,

                8.vSliverBox,

                AccessibilityPermissionCard(
                  information:
                      context.locale.youtube_permission_accessibility_required,
                  positiveLabel: context.locale.youtube_grant_permission_button,
                ),

                8.vSliverBox,

                DefaultListTile(
                  position: ItemPosition.none,
                  enabled: haveAccessibilityPermission,
                  leadingIcon: FluentIcons.video_person_20_regular,
                  titleText: context.locale.youtube_productive_mode_tile_title,
                  subtitleText: haveAccessibilityPermission
                      ? context.locale.youtube_productive_mode_tile_subtitle
                      : context
                          .locale.youtube_productive_mode_requires_permission,
                  switchValue: productiveMode,
                  onPressed: () {
                    final changed = ref
                        .read(wellBeingProvider.notifier)
                        .toggleYoutubeProductiveMode();
                    if (!changed) {
                      context.showSnackAlert(
                        context.locale.youtube_productive_mode_empty_warning,
                      );
                    }
                  },
                ).sliver,

                12.vSliverBox,

                ContentSectionHeader(
                  title: channelsHeading,
                ).sliver,

                if (allowedChannels.isNotEmpty) ...[
                  DefaultSearchBar(
                    hintText:
                        context.locale.youtube_allowed_channels_filter_hint,
                    color: colorScheme.surfaceContainerHigh,
                    debounceDelay: const Duration(milliseconds: 120),
                    onSubmitted: (value) =>
                        setState(() => _channelFilter = value),
                  ).sliver,
                  8.vSliverBox,
                ],

                if (allowedChannels.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: StyledText(
                      context.locale.youtube_allowed_channels_empty,
                      fontSize: 13,
                      isSubtitle: true,
                    ),
                  ).sliver
                else if (filteredChannels.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: StyledText(
                      context.locale.youtube_allowed_channels_no_match,
                      fontSize: 13,
                      isSubtitle: true,
                    ),
                  ).sliver
                else
                  SliverList.builder(
                    itemCount: filteredChannels.length,
                    itemBuilder: (context, index) {
                      final channel = filteredChannels[index];
                      final displayName = channel.name.isEmpty
                          ? channel.displayHandle
                          : channel.name;
                      return DefaultListTile(
                        position: getItemPositionInList(
                          index,
                          filteredChannels.length,
                        ),
                        leading: YoutubeChannelAvatar(label: displayName),
                        title: StyledText(
                          displayName,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: channel.name.isEmpty
                            ? null
                            : StyledText(
                                channel.displayHandle,
                                fontSize: 13,
                                isSubtitle: true,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                        trailing: IconButton(
                          tooltip:
                              context.locale.youtube_channel_remove_tooltip,
                          icon: const Icon(FluentIcons.delete_20_regular),
                          onPressed: () => ref
                              .read(wellBeingProvider.notifier)
                              .removeYoutubeChannel(channel.handle),
                        ),
                      );
                    },
                  ),

                const SliverToBoxAdapter(child: SizedBox(height: 112)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
