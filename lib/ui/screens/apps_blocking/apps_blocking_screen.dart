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
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/core/extensions/ext_widget.dart';
import 'package:mindful/ui/common/content_section_header.dart';
import 'package:mindful/ui/common/scaffold_shell.dart';
import 'package:mindful/ui/common/sliver_tabs_bottom_padding.dart';
import 'package:mindful/ui/common/styled_text.dart';
import 'package:mindful/ui/permissions/accessibility_permission_card.dart';
import 'package:mindful/ui/screens/apps_blocking/add_apps_sheet.dart';
import 'package:mindful/ui/screens/apps_blocking/sliver_blocked_apps_list.dart';
import 'package:mindful/ui/screens/apps_blocking/sliver_suggested_apps_list.dart';

class AppsBlockingScreen extends StatelessWidget {
  const AppsBlockingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ScaffoldShell(
      items: [
        NavbarItem(
          icon: FluentIcons.prohibited_20_regular,
          filledIcon: FluentIcons.prohibited_20_filled,
          fab: const AddAppsFAB(),
          titleText: context.locale.apps_blocking_tile_title,
          sliverBody: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              /// Information about app blocking
              StyledText(context.locale.apps_blocking_tab_info).sliver,

              12.vSliverBox,

              const AccessibilityPermissionCard(),

              /// Apps which currently have a daily limit
              ContentSectionHeader(
                title: context.locale.blocked_apps_heading,
              ).sliver,

              const SliverBlockedAppsList(),

              /// Recommended distracting apps
              const SliverSuggestedAppsList(),

              const SliverTabsBottomPadding(),
            ],
          ),
        )
      ],
    );
  }
}
