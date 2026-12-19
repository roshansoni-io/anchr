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
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mindful/core/enums/item_position.dart';
import 'package:mindful/core/enums/platform_features.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/providers/restrictions/wellbeing_provider.dart';
import 'package:mindful/providers/apps/apps_info_provider.dart';
import 'package:mindful/providers/system/parental_controls_provider.dart';
import 'package:mindful/ui/common/default_expandable_list_tile.dart';
import 'package:mindful/ui/common/default_list_tile.dart';
import 'package:mindful/ui/common/sliver_shimmer_list.dart';
import 'package:mindful/ui/common/styled_text.dart';
import 'package:mindful/ui/dialogs/add_youtube_channel_dialog.dart';
import 'package:mindful/ui/transitions/default_hero.dart';

class SliverShortsQuickActions extends ConsumerWidget {
  const SliverShortsQuickActions({
    super.key,
    required this.haveNecessaryPerms,
  });

  final bool haveNecessaryPerms;

  void _toggleFeature(
    BuildContext context,
    WidgetRef ref,
    List<PlatformFeatures> blockedFeatures,
    PlatformFeatures feature,
  ) {
    final isInvincibleRestricted = ref.read(parentalControlsProvider
            .select((v) => v.isInvincibleModeOn && v.includeShortsTimer)) &&
        !ref
            .read(parentalControlsProvider.notifier)
            .isBetweenInvincibleWindow &&
        ref.read(wellBeingProvider.select((v) => v.allowedShortsTimeSec > 0));

    /// If restricted by invincible mode
    if (isInvincibleRestricted && blockedFeatures.contains(feature)) {
      context.showSnackAlert(context.locale.invincible_mode_snack_alert);
      return;
    }

    ref.read(wellBeingProvider.notifier).insertRemoveBlockedFeature(feature);
  }

  static const _addChannelHeroTag = 'add_youtube_channel_dialog';

  Future<void> _addYoutubeChannel(BuildContext context, WidgetRef ref) async {
    final channel = await showAddYoutubeChannelDialog(
      context: context,
      heroTag: _addChannelHeroTag,
    );
    if (channel == null) return;
    ref.read(wellBeingProvider.notifier).addYoutubeChannel(
          handle: channel.handle,
          name: channel.name,
        );
  }

  Widget _buildIcon(BuildContext context, String path) => Opacity(
        opacity: haveNecessaryPerms ? 1 : 0.5,
        child: SvgPicture.asset(
          path,
          colorFilter: ColorFilter.mode(
            Theme.of(context).iconTheme.color ?? Colors.grey,
            BlendMode.srcIn,
          ),
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blockedFeatures =
        ref.watch(wellBeingProvider.select((v) => v.blockedFeatures));
    final productiveMode =
        ref.watch(wellBeingProvider.select((v) => v.youtubeProductiveMode));
    final allowedChannels = ref.watch(
      wellBeingProvider.select((v) => v.allowedYoutubeChannels),
    );
    final appsInfo = ref.watch(appsInfoProvider);

    /// Show shimmer placeholders while installed apps are still being fetched.
    if (appsInfo.isLoading) {
      return const SliverShimmerList(
        includeSubtitle: true,
        includeTrailing: true,
      );
    }

    final installedPackages = appsInfo.value?.keys.toSet() ?? const <String>{};

    /// Show a platform's tile only when its app is installed.
    final hasInstagram = installedPackages.contains('com.instagram.android');
    final hasInstagramLite = installedPackages.contains('com.instagram.lite');
    final hasSnapchat = installedPackages.contains('com.snapchat.android');
    final hasYoutube =
        installedPackages.any((p) => p.contains('.android.youtube'));
    final hasReddit = installedPackages.contains('com.reddit.frontpage');
    final hasFacebook = installedPackages.contains('com.facebook.katana');

    return SliverList.list(
      children: [
        /// Block instagram features
        if (hasInstagram) DefaultExpandableListTile(
          position: ItemPosition.top,
          leading: _buildIcon(context, "assets/vectors/instagram.svg"),
          enabled: haveNecessaryPerms,
          titleText: context.locale.instagram_features_tile_title,
          subtitleText: context.locale.instagram_features_tile_subtitle,
          content: Column(
            children: [
              /// Reels
              DefaultListTile(
                position: ItemPosition.mid,
                titleText: context.locale.instagram_features_block_reels,
                switchValue:
                    blockedFeatures.contains(PlatformFeatures.instagramReels),
                onPressed: () => _toggleFeature(
                  context,
                  ref,
                  blockedFeatures,
                  PlatformFeatures.instagramReels,
                ),
              ),

              /// Explore
              DefaultListTile(
                position: ItemPosition.mid,
                titleText: context.locale.instagram_features_block_explore,
                switchValue:
                    blockedFeatures.contains(PlatformFeatures.instagramExplore),
                onPressed: () => _toggleFeature(
                  context,
                  ref,
                  blockedFeatures,
                  PlatformFeatures.instagramExplore,
                ),
              ),
            ],
          ),
        ),

        if (hasInstagramLite) DefaultExpandableListTile(
          position: ItemPosition.mid,
          leading: _buildIcon(context, "assets/vectors/instagram.svg"),
          enabled: haveNecessaryPerms,
          titleText: 'Instagram Lite',
          subtitleText: context.locale.instagram_features_tile_subtitle,
          content: Column(
            children: [
              DefaultListTile(
                position: ItemPosition.mid,
                titleText: context.locale.instagram_features_block_reels,
                switchValue: blockedFeatures.contains(PlatformFeatures.instagramLiteReels),
                onPressed: () => _toggleFeature(context, ref, blockedFeatures, PlatformFeatures.instagramLiteReels),
              ),
              DefaultListTile(
                position: ItemPosition.mid,
                titleText: context.locale.instagram_features_block_explore,
                switchValue: blockedFeatures.contains(PlatformFeatures.instagramLiteExplore),
                onPressed: () => _toggleFeature(context, ref, blockedFeatures, PlatformFeatures.instagramLiteExplore),
              ),
            ],
          ),
        ),

        /// Block snapchat features
        if (hasSnapchat) DefaultExpandableListTile(
          position: ItemPosition.mid,
          leading: _buildIcon(context, "assets/vectors/snapchat.svg"),
          enabled: haveNecessaryPerms,
          titleText: context.locale.snapchat_features_tile_title,
          subtitleText: context.locale.snapchat_features_tile_subtitle,
          content: Column(
            children: [
              /// Spotlight
              DefaultListTile(
                position: ItemPosition.mid,
                titleText: context.locale.snapchat_features_block_spotlight,
                switchValue: blockedFeatures
                    .contains(PlatformFeatures.snapchatSpotlight),
                onPressed: () => _toggleFeature(
                  context,
                  ref,
                  blockedFeatures,
                  PlatformFeatures.snapchatSpotlight,
                ),
              ),

              /// Discover
              DefaultListTile(
                position: ItemPosition.mid,
                titleText: context.locale.snapchat_features_block_discover,
                switchValue:
                    blockedFeatures.contains(PlatformFeatures.snapchatDiscover),
                onPressed: () => _toggleFeature(
                  context,
                  ref,
                  blockedFeatures,
                  PlatformFeatures.snapchatDiscover,
                ),
              )
            ],
          ),
        ),

        /// YouTube Shorts blocking and productive mode
        if (hasYoutube) DefaultExpandableListTile(
          position: ItemPosition.mid,
          leading: _buildIcon(context, "assets/vectors/youtube.svg"),
          enabled: haveNecessaryPerms,
          titleText: context.locale.youtube_features_tile_title,
          subtitleText: context.locale.youtube_features_tile_subtitle,
          content: Column(
            children: [
              /// Block Shorts
              DefaultListTile(
                position: ItemPosition.mid,
                titleText: context.locale.youtube_shorts_block_tile_title,
                subtitleText:
                    context.locale.youtube_shorts_block_tile_subtitle,
                switchValue: blockedFeatures
                    .contains(PlatformFeatures.youtubeShorts),
                onPressed: () => _toggleFeature(
                  context,
                  ref,
                  blockedFeatures,
                  PlatformFeatures.youtubeShorts,
                ),
              ),

              /// Productive mode
              DefaultListTile(
                position: ItemPosition.mid,
                titleText: context.locale.youtube_productive_mode_tile_title,
                subtitleText:
                    context.locale.youtube_productive_mode_tile_subtitle,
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
              ),

              /// Allowed channels heading
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: StyledText(
                    context.locale.youtube_allowed_channels_heading,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

              /// Allowed channels list
              if (allowedChannels.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: StyledText(
                    context.locale.youtube_allowed_channels_empty,
                    fontSize: 13,
                    isSubtitle: true,
                  ),
                )
              else
                ...allowedChannels.map(
                  (channel) => DefaultListTile(
                    position: ItemPosition.mid,
                    titleText: channel.displayHandle,
                    subtitleText: channel.name.isEmpty ? null : channel.name,
                    trailing: IconButton(
                      tooltip: context.locale.youtube_channel_remove_tooltip,
                      icon: const Icon(FluentIcons.delete_20_regular),
                      onPressed: () => ref
                          .read(wellBeingProvider.notifier)
                          .removeYoutubeChannel(channel.handle),
                    ),
                  ),
                ),

              /// Add channel
              DefaultHero(
                tag: _addChannelHeroTag,
                child: DefaultListTile(
                  position: ItemPosition.bottom,
                  leadingIcon: FluentIcons.add_20_filled,
                  titleText: context.locale.youtube_add_channel_tile_title,
                  onPressed: () => _addYoutubeChannel(context, ref),
                ),
              ),
            ],
          ),
        ),

        /// Block facebook reels
        if (hasFacebook) DefaultListTile(
          position: ItemPosition.mid,
          leading: _buildIcon(context, "assets/vectors/facebook.svg"),
          enabled: haveNecessaryPerms,
          titleText: context.locale.facebook_features_tile_title,
          subtitleText: context.locale.facebook_features_tile_subtitle,
          switchValue: blockedFeatures.contains(PlatformFeatures.facebookReels),
          onPressed: () => _toggleFeature(
            context,
            ref,
            blockedFeatures,
            PlatformFeatures.facebookReels,
          ),
        ),

        /// Block reddit shorts
        if (hasReddit) DefaultListTile(
          position: ItemPosition.bottom,
          leading: _buildIcon(context, "assets/vectors/reddit.svg"),
          enabled: haveNecessaryPerms,
          titleText: context.locale.reddit_features_tile_title,
          subtitleText: context.locale.reddit_features_tile_subtitle,
          switchValue: blockedFeatures.contains(PlatformFeatures.redditShorts),
          onPressed: () => _toggleFeature(
            context,
            ref,
            blockedFeatures,
            PlatformFeatures.redditShorts,
          ),
        ),
      ],
    );
  }
}
