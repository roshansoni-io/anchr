/*
 *
 *  * Copyright (c) 2024 Mindful (https://github.com/akaMrNagar/Mindful)
 *  * Author : Pawan Nagar (https://github.com/akaMrNagar)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'dart:math';

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/config/navigation/app_routes.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/services/method_channel_service.dart';
import 'package:mindful/config/app_constants.dart';
import 'package:mindful/config/hero_tags.dart';
import 'package:mindful/providers/system/mindful_settings_provider.dart';
import 'package:mindful/ui/common/default_fab_button.dart';
import 'package:mindful/ui/common/scaffold_shell.dart';
import 'package:mindful/ui/dialogs/confirmation_dialog.dart';
import 'package:mindful/ui/screens/home/blocks/tab_blocks.dart';
import 'package:mindful/ui/screens/home/dashboard/greetings_username.dart';
import 'package:mindful/ui/screens/home/focus/tab_focus_home.dart';
import 'package:mindful/ui/screens/home/schedule/tab_schedule.dart';
import 'package:mindful/ui/screens/home/statistics/tab_statistics.dart';
import 'package:mindful/ui/transitions/default_hero.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
    super.key,
    this.initialTabIndex,
  });

  final int? initialTabIndex;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showDonationDialog());
  }

  void _showDonationDialog() async {
    if (AppConstants.gitHubDonationSectionUrl.isEmpty) return;
    await Future.delayed(10.seconds);

    /// Add randomness (1 out of 10) to skip showing sometimes whenever possible
    final prob = Random().nextInt(10);
    debugPrint("Show donation dialog? : ${prob == 1}");
    if (!mounted || prob != 1) return;

    final isConfirm = await showConfirmationDialog(
      context: context,
      heroTag: HeroTags.donationDialogTag,
      title: context.locale.donation_card_title,
      info: context.locale.donation_card_info,
      icon: FluentIcons.handshake_20_regular,
      positiveLabel: context.locale.donation_card_button_donate,
    );

    if (!isConfirm) return;
    MethodChannelService.instance
        .launchUrl(AppConstants.gitHubDonationSectionUrl);
  }

  @override
  Widget build(BuildContext context) {
    final homeTab =
        ref.watch((mindfulSettingsProvider.select((v) => v.defaultHomeTab)));

    return ScaffoldShell(
      initialTab: widget.initialTabIndex ?? homeTab.index,
      canGoBack: false,
      items: [
        NavbarItem(
          titleText: context.locale.focus_tab_title,
          icon: FluentIcons.target_arrow_20_regular,
          filledIcon: FluentIcons.target_arrow_20_filled,
          sliverBody: const TabFocusHome(),
          titleBuilder: (_) => const GreetingsUsername(),
          actions: const [
            _NotificationsButton(),
            _SettingsButton(useHero: true),
          ],
        ),
        NavbarItem(
          titleText: context.locale.statistics_tab_title,
          icon: FluentIcons.data_pie_24_regular,
          filledIcon: FluentIcons.data_pie_24_filled,
          sliverBody: const TabStatistics(),
          actions: const [
            _NotificationsButton(),
            _SettingsButton(),
          ],
        ),
        NavbarItem(
          titleText: context.locale.schedule_tab_title,
          icon: FluentIcons.calendar_20_regular,
          filledIcon: FluentIcons.calendar_20_filled,
          fab: DefaultFabButton(
            heroTag: HeroTags.createScheduleFABTag,
            label: context.locale.create_schedule_fab_button,
            icon: FluentIcons.add_20_filled,
            onPressed: () => Navigator.of(context)
                .pushNamed(AppRoutes.scheduleDashboardPath),
          ),
          sliverBody: const TabSchedule(),
        ),
        NavbarItem(
          titleText: context.locale.blocks_tab_title,
          icon: FluentIcons.prohibited_20_regular,
          filledIcon: FluentIcons.prohibited_20_filled,
          sliverBody: const TabBlocks(),
        ),
      ],
    );
  }
}

class _NotificationsButton extends StatelessWidget {
  const _NotificationsButton();

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(FluentIcons.alert_20_regular),
      onPressed: () =>
          Navigator.of(context).pushNamed(AppRoutes.notificationsPath),
    );
  }
}

class _SettingsButton extends StatelessWidget {
  const _SettingsButton({this.useHero = false});

  final bool useHero;

  @override
  Widget build(BuildContext context) {
    final button = IconButton(
      icon: const Icon(FluentIcons.settings_20_filled),
      onPressed: () =>
          Navigator.of(context).pushNamed(AppRoutes.settingsPath),
    );

    return useHero
        ? DefaultHero(
            tag: HeroTags.donationDialogTag,
            child: button,
          )
        : button;
  }
}
