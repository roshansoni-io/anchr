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
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/core/extensions/ext_widget.dart';
import 'package:mindful/ui/common/sliver_tabs_bottom_padding.dart';
import 'package:mindful/ui/screens/home/focus/focus_ring_card.dart';
import 'package:mindful/ui/screens/home/focus/screen_time_card.dart';
import 'package:mindful/ui/screens/home/focus/upcoming_schedule_card.dart';
import 'package:mindful/ui/screens/home/focus/update_available_card.dart';

/// Home Focus tab featuring the daily focus progress ring, screen-time
/// summary, and upcoming schedule preview.
class TabFocusHome extends StatelessWidget {
  const TabFocusHome({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        const UpdateAvailableCard().sliver,
        const FocusRingCard().sliver,
        12.vSliverBox,
        const ScreenTimeCard().sliver,
        12.vSliverBox,
        const UpcomingScheduleCard().sliver,
        const SliverTabsBottomPadding(),
      ],
    );
  }
}
