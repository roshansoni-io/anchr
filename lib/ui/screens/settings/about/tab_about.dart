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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mindful/config/navigation/app_routes.dart';
import 'package:mindful/core/enums/item_position.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/core/extensions/ext_widget.dart';
import 'package:mindful/core/services/method_channel_service.dart';
import 'package:mindful/models/app_update_info.dart';
import 'package:mindful/providers/system/app_update_provider.dart';
import 'package:mindful/config/app_constants.dart';
import 'package:mindful/core/utils/widget_utils.dart';
import 'package:mindful/ui/common/breathing_widget.dart';
import 'package:mindful/ui/common/default_list_tile.dart';
import 'package:mindful/ui/common/rounded_container.dart';
import 'package:mindful/ui/common/content_section_header.dart';
import 'package:mindful/ui/common/sliver_primary_action_container.dart';
import 'package:mindful/ui/common/sliver_app_version_info.dart';
import 'package:mindful/ui/common/styled_text.dart';
import 'package:mindful/ui/common/sliver_tabs_bottom_padding.dart';

class TabAbout extends ConsumerWidget {
  const TabAbout({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        const SliverAppVersionInfo(),

        /// Breathing logo
        BreathingWidget(
          dimension: min(360, MediaQuery.of(context).size.width * 0.7),
          child: RoundedContainer(
            width: 192,
            height: 192,
            circularRadius: 120,
            child: SvgPicture.asset(
              'assets/vectors/anchr.svg',
              colorFilter: Theme.of(context).brightness == Brightness.light
                  ? ColorFilter.mode(
                      Theme.of(context).colorScheme.onSurface,
                      BlendMode.srcIn,
                    )
                  : null,
            ),
          ),
        ).sliver,

        /// Title
        const StyledText(
          "anchr",
          fontSize: 32,
          fontWeight: FontWeight.bold,
        ).centered.sliver,

        /// Tag line about focus
        StyledText(
          context.locale.mindful_tagline,
          fontSize: 16,
          isSubtitle: true,
        ).centered.sliver,

        24.vSliverBox,

        /// Donation box
        SliverPrimaryActionContainer(
          isVisible: AppConstants.githubFeedbackSectionUrl.isNotEmpty,
          radius: getBorderRadiusFromPosition(ItemPosition.top),
          icon: FluentIcons.handshake_20_regular,
          title: context.locale.donation_card_title,
          information: context.locale.donation_card_info,
          positiveBtn: FilledButton.icon(
            icon: const Icon(FluentIcons.heart_20_filled),
            label: Text(context.locale.donation_card_button_donate),
            onPressed: () => MethodChannelService.instance
                .launchUrl(AppConstants.githubFeedbackSectionUrl),
          ),
        ),

        /// App update status
        _AppUpdateTile(update: ref.watch(appUpdateProvider)).sliver,

        /// Change log
        DefaultListTile(
          position: ItemPosition.bottom,
          leadingIcon: FluentIcons.slide_text_20_regular,
          titleText: context.locale.changelog_tile_title,
          subtitleText: context.locale.changelog_tile_subtitle,
          trailing: const Icon(FluentIcons.chevron_right_20_regular),
          onPressed: () =>
              Navigator.of(context).pushNamed(AppRoutes.changeLogsPath),
        ).sliver,

        /// Contribute
        ContentSectionHeader(title: context.locale.contribute_heading).sliver,

        /// Source code
        DefaultListTile(
          position: ItemPosition.top,
          leadingIcon: FluentIcons.code_20_regular,
          titleText: context.locale.github_tile_title,
          subtitleText: context.locale.github_tile_subtitle,
          onPressed: () =>
              MethodChannelService.instance.launchUrl(AppConstants.githubUrl),
        ).sliver,

        /// Issue
        DefaultListTile(
          position: ItemPosition.mid,
          leadingIcon: FluentIcons.bug_20_regular,
          titleText: context.locale.report_issue_tile_title,
          subtitleText: context.locale.redirected_to_github_subtitle,
          onPressed: () => MethodChannelService.instance
              .launchUrl(AppConstants.githubIssueDirectUrl),
        ).sliver,

        /// Idea
        DefaultListTile(
          position: AppConstants.supportEmailUrl.isEmpty
              ? ItemPosition.bottom
              : ItemPosition.mid,
          leadingIcon: FluentIcons.lightbulb_filament_20_regular,
          titleText: context.locale.suggest_idea_tile_title,
          subtitleText: context.locale.redirected_to_github_subtitle,
          onPressed: () => MethodChannelService.instance
              .launchUrl(AppConstants.githubSuggestionDirectUrl),
        ).sliver,

        /// Email
        if (AppConstants.supportEmailUrl.isNotEmpty)
          DefaultListTile(
            position: ItemPosition.bottom,
            leadingIcon: FluentIcons.mail_20_regular,
            titleText: context.locale.write_email_tile_title,
            subtitleText: context.locale.write_email_tile_subtitle,
            onPressed: () => MethodChannelService.instance
                .launchUrl(AppConstants.supportEmailUrl),
          ).sliver,

        /// Privacy policy
        ContentSectionHeader(title: context.locale.privacy_policy_heading)
            .sliver,
        StyledText(context.locale.privacy_policy_info).sliver,
        if (AppConstants.privacyPolicyUrl.isNotEmpty) ...[
          12.vSliverBox,
          FilledButton.tonalIcon(
            icon: const Icon(FluentIcons.info_20_regular),
            label: Text(context.locale.more_details_button),
            onPressed: () => MethodChannelService.instance
                .launchUrl(AppConstants.privacyPolicyUrl),
          ).rightCentered.sliver,
        ],

        /// Fork attribution
        ContentSectionHeader(title: context.locale.fork_notice_heading).sliver,
        StyledText(context.locale.fork_notice_info).sliver,
        DefaultListTile(
          position: ItemPosition.top,
          leadingIcon: FluentIcons.code_20_regular,
          titleText: context.locale.original_project_tile_title,
          subtitleText: context.locale.original_project_tile_subtitle,
          onPressed: () => MethodChannelService.instance
              .launchUrl(AppConstants.upstreamGithubUrl),
        ).sliver,
        DefaultListTile(
          position: ItemPosition.bottom,
          leadingIcon: FluentIcons.info_20_regular,
          titleText: context.locale.maintainer_tile_title,
          subtitleText: context.locale.maintainer_tile_subtitle,
          onPressed: () =>
              MethodChannelService.instance.launchUrl(AppConstants.githubUrl),
        ).sliver,

        const SliverTabsBottomPadding(),
      ],
    );
  }
}

class _AppUpdateTile extends ConsumerWidget {
  const _AppUpdateTile({required this.update});

  final AsyncValue<AppUpdateInfo> update;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return update.when(
      loading: () => DefaultListTile(
        position: ItemPosition.top,
        leadingIcon: FluentIcons.arrow_sync_20_regular,
        titleText: context.locale.app_update_tile_title,
        subtitleText: context.locale.app_update_checking_subtitle,
        trailing: const SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      error: (_, __) => _unavailableTile(context, ref),
      data: (info) {
        switch (info.state) {
          case AppUpdateState.available:
            return DefaultListTile(
              position: ItemPosition.top,
              leadingIcon: FluentIcons.arrow_download_20_regular,
              titleText: context.locale.app_update_tile_title,
              subtitleText: context.locale.app_update_available_subtitle(
                info.latestVersion ?? '',
              ),
              trailing: const Icon(FluentIcons.chevron_right_20_regular),
              onPressed: () => MethodChannelService.instance.launchUrl(
                info.releaseUrl ?? AppConstants.githubUrl,
              ),
            );
          case AppUpdateState.latest:
            return DefaultListTile(
              position: ItemPosition.top,
              leadingIcon: FluentIcons.checkmark_circle_20_regular,
              titleText: context.locale.app_update_tile_title,
              subtitleText: context.locale.app_update_latest_subtitle(
                info.latestVersion ?? info.currentVersion,
              ),
            );
          case AppUpdateState.unavailable:
            return _unavailableTile(context, ref);
        }
      },
    );
  }

  Widget _unavailableTile(BuildContext context, WidgetRef ref) =>
      DefaultListTile(
        position: ItemPosition.top,
        leadingIcon: FluentIcons.cloud_off_20_regular,
        titleText: context.locale.app_update_tile_title,
        subtitleText: context.locale.app_update_unavailable_subtitle,
        trailing: const Icon(FluentIcons.arrow_sync_20_regular),
        onPressed: () => ref.invalidate(appUpdateProvider),
      );
}
