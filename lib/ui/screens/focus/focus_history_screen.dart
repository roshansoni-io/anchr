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
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/ui/common/scaffold_shell.dart';
import 'package:mindful/ui/screens/focus/focus_timeline/tab_focus_timeline.dart';

/// Single-tab screen displaying past focus sessions and calendar heatmap.
class FocusHistoryScreen extends StatelessWidget {
  const FocusHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ScaffoldShell(
      items: [
        NavbarItem(
          icon: FluentIcons.history_20_regular,
          filledIcon: FluentIcons.history_20_filled,
          titleText: context.locale.focus_history_tab_title,
          sliverBody: const TabFocusTimeline(),
        ),
      ],
    );
  }
}
