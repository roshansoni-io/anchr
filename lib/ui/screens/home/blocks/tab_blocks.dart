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
import 'package:mindful/config/navigation/app_routes.dart';
import 'package:mindful/core/enums/item_position.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/core/extensions/ext_widget.dart';
import 'package:mindful/ui/common/content_section_header.dart';
import 'package:mindful/ui/common/default_list_tile.dart';
import 'package:mindful/ui/common/sliver_tabs_bottom_padding.dart';
import 'package:mindful/ui/common/styled_text.dart';
import 'package:mindful/ui/permissions/admin_permission_tile.dart';

/// Phase 1 placeholder for the Blocks hub tab until Phase 5 expands inline controls.
class TabBlocks extends StatelessWidget {
  const TabBlocks({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        StyledText(context.locale.blocks_tab_info).sliver,
        12.vSliverBox,
        ContentSectionHeader(
          title: context.locale.restrictions_heading,
        ).sliver,
        DefaultListTile(
          position: ItemPosition.top,
          leadingIcon: FluentIcons.app_title_20_regular,
          titleText: context.locale.apps_blocking_tile_title,
          subtitleText: context.locale.apps_blocking_tile_subtitle,
          trailing: const Icon(FluentIcons.chevron_right_20_regular),
          onPressed: () =>
              Navigator.of(context).pushNamed(AppRoutes.appsBlockingPath),
        ).sliver,
        DefaultListTile(
          position: ItemPosition.mid,
          leadingIcon: FluentIcons.app_recent_20_regular,
          titleText: context.locale.grouped_apps_blocking_tile_title,
          subtitleText: context.locale.grouped_apps_blocking_tile_subtitle,
          trailing: const Icon(FluentIcons.chevron_right_20_regular),
          onPressed: () =>
              Navigator.of(context).pushNamed(AppRoutes.restrictionGroupsPath),
        ).sliver,
        DefaultListTile(
          position: ItemPosition.mid,
          leadingIcon: FluentIcons.resize_video_20_regular,
          titleText: context.locale.shorts_blocking_tab_title,
          subtitleText: context.locale.shorts_blocking_tile_subtitle,
          trailing: const Icon(FluentIcons.chevron_right_20_regular),
          onPressed: () =>
              Navigator.of(context).pushNamed(AppRoutes.shortsBlockingPath),
        ).sliver,
        DefaultListTile(
          position: ItemPosition.mid,
          leadingIcon: FluentIcons.video_person_20_regular,
          titleText: context.locale.youtube_productive_mode_page_title,
          subtitleText: context.locale.youtube_productive_mode_tile_subtitle,
          trailing: const Icon(FluentIcons.chevron_right_20_regular),
          onPressed: () => Navigator.of(context)
              .pushNamed(AppRoutes.youtubeProductiveModePath),
        ).sliver,
        DefaultListTile(
          position: ItemPosition.bottom,
          leadingIcon: FluentIcons.earth_20_regular,
          titleText: context.locale.websites_blocking_tab_title,
          subtitleText: context.locale.websites_blocking_tile_subtitle,
          trailing: const Icon(FluentIcons.chevron_right_20_regular),
          onPressed: () =>
              Navigator.of(context).pushNamed(AppRoutes.websitesBlockingPath),
        ).sliver,
        12.vSliverBox,
        ContentSectionHeader(
          title: context.locale.parental_controls_tab_title,
        ).sliver,
        DefaultListTile(
          position: ItemPosition.top,
          leadingIcon: FluentIcons.shield_keyhole_20_regular,
          titleText: context.locale.parental_controls_tab_title,
          subtitleText: context.locale.parental_controls_tile_subtitle,
          trailing: const Icon(FluentIcons.chevron_right_20_regular),
          onPressed: () =>
              Navigator.of(context).pushNamed(AppRoutes.parentalControlsPath),
        ).sliver,
        const AdminPermissionTile(position: ItemPosition.bottom).sliver,
        const SliverTabsBottomPadding(),
      ],
    );
  }
}
