import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:mindful/config/navigation/app_routes.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/services/method_channel_service.dart';

@immutable
class ChangeLog {
  final IconData icon;
  final String label;
  final List<String> bulletPoints;
  final void Function(BuildContext context)? onTap;

  const ChangeLog({
    required this.icon,
    required this.label,
    this.onTap,
    this.bulletPoints = const [],
  });
}

class ChangeLogsData {
  /// Returns a formatted list with version headers and their respective logs
  List<dynamic> getFormattedChangeLogs() {
    List<dynamic> formattedList = [];
    _allChangeLogs.forEach((version, logs) {
      formattedList.add(version);
      formattedList.addAll(logs);
    });
    return formattedList;
  }

  /// Map of all app versions and the list of[ChangeLog]
  late final Map<String, List<ChangeLog>> _allChangeLogs = {
    MethodChannelService.instance.deviceInfo.mindfulVersion: _v1_3_0,
    "v1.2.0": _v1_2_0,
    "v1.1.0": _v1_1_0,
    "v1.0.2": _latest,
    "v1.2.8": _v1_2_8,
    "v1.2.4": _v1_2_4,
  };

  /// Change logs for 1.3.0
  final List<ChangeLog> _v1_3_0 = const [
    ChangeLog(
      icon: FluentIcons.apps_20_filled,
      label: "Focus Mode app sections",
      bulletPoints: [
        "Distracting and Others sections with selected/total counts.",
        "Distracting apps are auto-selected on fresh profiles.",
        "Sections stay in place while toggling and expand during search.",
      ],
    ),
    ChangeLog(
      icon: FluentIcons.alert_20_filled,
      label: "Live tracker notification",
      bulletPoints: [
        "See the active app and today's screen time at a glance.",
        "Daily total includes distracting YouTube screen time.",
      ],
    ),
    ChangeLog(
      icon: FluentIcons.app_title_20_filled,
      label: "Redesigned app-limit overlay",
      bulletPoints: [
        "Cleaner layout with a prompt to start YouTube productive mode.",
        "Button cooldowns break impulsive timer extensions.",
        "Non-repeating 15-minute timer picker.",
      ],
    ),
    ChangeLog(
      icon: FluentIcons.shield_keyhole_20_filled,
      label: "Reliability & fixes",
      bulletPoints: [
        "Fixed the Evening Wind-Down schedule edit crash.",
        "Reduced accessibility service kill risk and fixed app-switch tracking.",
        "Smoother tab switching without rebuilds or empty-state flashes.",
      ],
    ),
  ];

  /// Change logs for 1.2.0
  final List<ChangeLog> _v1_2_0 = const [
    ChangeLog(
      icon: FluentIcons.video_20_filled,
      label: "YouTube productive mode",
      bulletPoints: [
        "Allow only videos from your selected channels.",
        "Block Shorts and distracting YouTube content.",
        "Search channels with filters and manage the allowlist.",
        "Track productive YouTube time and enforce it in Focus Mode.",
      ],
    ),
    ChangeLog(
      icon: FluentIcons.alert_20_filled,
      label: "Full-screen schedule alarm",
      bulletPoints: [
        "Lock-screen alarm when a focus schedule starts.",
        "Slide to start, snooze, or dismiss the session.",
        "Start Focus manually from the upcoming schedule card.",
      ],
    ),
    ChangeLog(
      icon: FluentIcons.arrow_download_20_filled,
      label: "Update banner & privacy policy",
      bulletPoints: [
        "Dismissible update banner on Home with a Settings badge.",
        "Privacy policy page linked from About.",
        "Bottom nav and FAB now follow tab swipes in real time.",
      ],
    ),
  ];

  /// Change logs for 1.1.0
  final List<ChangeLog> _v1_1_0 = const [
    ChangeLog(
      icon: FluentIcons.apps_20_filled,
      label: "Apps blocking & timer allowance",
      bulletPoints: [
        "Dedicated Apps blocking page with suggested apps.",
        "Repeatable timer allowance when an app timer expires.",
      ],
    ),
    ChangeLog(
      icon: FluentIcons.data_pie_20_filled,
      label: "Category charts & focus heatmap",
      bulletPoints: [
        "Category-colored screen-time bars in Statistics and app dashboards.",
        "Goal-based Focus History calendar heatmap.",
        "Faster screen-time and app-category loading.",
      ],
    ),
    ChangeLog(
      icon: FluentIcons.arrow_download_20_filled,
      label: "App updates & polish",
      bulletPoints: [
        "GitHub release check in About with update notifications.",
        "AMOLED dark mode by default and theme-aware app logo.",
        "Scoped accessibility service to shorts-blocking apps only.",
      ],
    ),
  ];

  /// Change logs for this latest version
  final List<ChangeLog> _latest = [
    ChangeLog(
      icon: FluentIcons.target_arrow_20_filled,
      label: "Quick Focus Tile",
      onTap: (ctx) async {
        final isSuccess = await MethodChannelService.instance
            .promptForQuickTile();

        if (!ctx.mounted) return;

        ctx.showSnackAlert(
          isSuccess
              ? "Quick tile added successfully."
              : "Tile is already added or something went wrong!",
          icon: FluentIcons.target_arrow_20_filled,
        );
      },
      bulletPoints: const [
        "One tap to focus mode.",
        "Directly open focus mode.",
        "Use pre-configured profiles.",
        "Reflect on focus sessions.",
      ],
    ),
    ChangeLog(
      icon: FluentIcons.data_pie_20_filled,
      label: "Usage history",
      onTap: (ctx) => Navigator.of(ctx).pushNamed(AppRoutes.settingsPath),
      bulletPoints: const [
        "Monitor usage trends over time.",
        "Customize how long usage history is stored.",
      ],
    ),
    const ChangeLog(
      icon: FluentIcons.open_20_filled,
      label: "App shortcuts",
      bulletPoints: [
        "One tap to Parental Controls.",
        "One tap to Batched Notifications.",
        "One tap to Focus Mode.",
        "Automate with third party apps.",
        "Press and hold app icon for options.",
      ],
    ),
    const ChangeLog(
      icon: FluentIcons.app_title_20_filled,
      label: "anchr overlay",
      bulletPoints: [
        "New app paused overlay with more info.",
        "Clearly see why an app is blocked.",
        "Check how much time you have left for an app.",
        "Use emergency for urgent situation.",
        "More reminder options.",
      ],
    ),
    ChangeLog(
      icon: FluentIcons.shield_keyhole_20_filled,
      label: "Parental controls",
      onTap: (context) =>
          Navigator.of(context).pushNamed(AppRoutes.parentalControlsPath),
      bulletPoints: const [
        "Invincible mode for distractions.",
        "Prevent restriction changes outside the Invincible window.",
        "Tamper protection for sneaky workarounds.",
        "Biometric lock for added security.",
      ],
    ),
    ChangeLog(
      icon: FluentIcons.earth_20_filled,
      label: "Websites blocker",
      onTap: (context) =>
          Navigator.of(context).pushNamed(AppRoutes.websitesBlockingPath),
      bulletPoints: const [
        "Mark custom websites as NSFW.",
        "NSFW websites can't be removed once added.",
      ],
    ),
  ];

  /// Change logs for v1.2.8
  final List<ChangeLog> _v1_2_8 = [
    const ChangeLog(
      icon: FluentIcons.alert_snooze_20_filled,
      label: "Notification batching",
      bulletPoints: [
        "Batch notifications from different apps.",
        "Schedule them for later.",
        "Stay focused without missing anything important.",
      ],
    ),
    const ChangeLog(
      icon: FluentIcons.box_multiple_20_filled,
      label: "Notification grouping",
      bulletPoints: [
        "Organizes notifications by app for easy browsing.",
        "Groups messages from the same conversation together.",
      ],
    ),
  ];

  /// Change logs for v1.2.4
  final List<ChangeLog> _v1_2_4 = [
    const ChangeLog(
      icon: FluentIcons.prohibited_20_filled,
      label: "App restrictions",
      bulletPoints: ["New app launch count limit.", "New active period limit."],
    ),
    ChangeLog(
      icon: FluentIcons.prohibited_multiple_20_filled,
      label: "Group restrictions",
      onTap: (context) =>
          Navigator.of(context).pushNamed(AppRoutes.restrictionGroupsPath),
      bulletPoints: const [
        "Add restrictions to group of apps.",
        "Combined time limit.",
        "Combined active period limit.",
      ],
    ),
    const ChangeLog(
      icon: FluentIcons.data_pie_20_filled,
      label: "Usage exclusion",
      bulletPoints: ["Exclude apps from total screen usage."],
    ),
  ];
}
