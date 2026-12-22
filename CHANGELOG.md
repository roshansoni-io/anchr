# Changelog

## 1.3.0 - 2026-12-22

### Added

- **Distracting & Others sections on Focus:** Focus Mode now separates apps into collapsible **Distracting** (expanded) and **Others** (collapsed) sections with per-section `selected/total` counts, auto-selects distracting apps on fresh profiles, keeps apps in place while toggling, and auto-expands both sections during search.
- **Live usage notification:** Replaced the static "anchr is running" notification with a live notification showing the active app and total daily screen time, including distracting YouTube screen time.

### Changed

- **Redesigned app-limit overlay:** Cleaner layout with a prompt to start YouTube productive mode on YouTube, plus button cooldowns (`5s` for `2m`/`5m`, `8s` for `10m`/`20m`) to break impulsive extensions.
- **15-minute non-repeating timer picker:** Timer picker wheels now show non-looping 15-minute increments (`0, 15, 30, 45`) and snap existing values cleanly on open.
- **Permissions & Play Protect hardening:** Made Device Admin opt-in (disabled by default with empty policies), replaced `QUERY_ALL_PACKAGES` with scoped `<queries>`, capped `USE_FINGERPRINT` to API 27, and added missing `specialUse` foreground service subtypes.
- **Riverpod 3 & dependencies:** Upgraded `flutter_riverpod` to `^3.5.0` (with global retry disabled to match local DB behavior), updated the Dart SDK constraint to `^3.12.0`, refreshed dependencies, extracted shared `PersistentSettingsNotifier` and `_BaseTodaysUsageNotifier` helpers, and updated README with YouTube productive mode details.

### Fixed

- **Accessibility reliability & app tracking:** Reduced accessibility kill risk (`notificationTimeout=100`, `stopWithTask=false`, connection/service checks, tracker keepalive) and fixed active-app switch tracking in `LaunchTrackingManager`.
- **Schedule edit crash:** Added the missing `10`-minute reminder option to `ScheduleDashboardScreen`, fixing the crash when editing the Evening Wind-Down schedule.
- **Tab-switching lag & UI flashes:** Removed full `ScaffoldShell` rebuilds during tab transitions using `ValueNotifier`, kept multi-tab views alive with `RepaintBoundary` layers, switched dependent chart/timeline/group providers to `ref.listen` to prevent empty-state flashes, preserved loading/error states in `datedConversationProvider`, fixed `removeSchedule` in-place list mutation, and added `ref.mounted` guards across async notifiers.

## 1.2.0 - 2026-12-20

### Added

- **YouTube productive mode** with a channel allowlist, a dedicated screen, and channel search with filters. Shorts and videos from non-allowed channels are blocked, productive YouTube time is tracked separately, and Focus Mode enforces productive mode while prompting for Accessibility when needed.
- **Full-screen focus schedule alarm** on the lock screen with slide-to-start, snooze, dismiss, and motivational quotes. The upcoming schedule card can also start Focus manually during an active window.
- **Dismissible update banner** on Home and a Settings badge dot, backed by the cached GitHub release check.
- **Privacy policy page** hosted on GitHub Pages and linked from About.

### Changed

- Consolidated YouTube Shorts and productive mode settings, and simplified the About tab.
- Refreshed the README, moved GitHub issue templates to YAML forms, and added Fastlane phone screenshots.

### Fixed

- Bottom navigation and the floating action button now follow tab swipes in real time.

## 1.1.0 - 2026-12-17

### Added

- Dedicated **Apps blocking** screen with suggested apps and a repeatable app-timer allowance flow when a timer expires.
- **App updates** status tile in About that checks the latest GitHub release (cached for 24 hours) and posts a one-time notification when a newer version is available.
- Category-colored screen-time bars (Productive, Distracting, Others) with horizontal gradients in Statistics and on individual app dashboards.
- Goal-based Focus History calendar heatmap that scales each day's heat against your daily focus goal.

### Changed

- Enabled AMOLED dark mode by default.
- Switched to theme-aware `anchr.svg` app logos in About, Splash, and Permission screens so light mode renders dark ink on a light container.
- Simplified Focus, Schedule, and Statistics UI cards, and optimized screen-time and app-category queries to load faster without fetching full app icons or network stats.
- Updated build and release pipelines to compile SQLite from source at build time, publish universal APKs, include changelog notes in releases, and document F-Droid build metadata.

### Fixed

- Scoped the accessibility service to shorts-blocking apps only (keeping manual app-launch tracking active).
- Completed `anchr` rebranding in notifications, credits, and database export filenames.

## 1.0.2 - 2026-12-15

### Fixed

- Focus schedules now start Focus Mode only when a schedule begins. Opening or resuming the app during an active schedule window no longer starts a session.
- Overlapping schedules resolve to the earliest-starting occurrence. A later overlapping schedule stays inactive even after the winner's session ends.
- Scheduled sessions end at the scheduled time even when the start alarm is delivered late.
- Stale scheduled-session metadata no longer restores a session after force-stop or natural completion.
- Schedule end alerts are no longer skipped when the session was already finished in the app.

### Changed

- Simplified the schedule card layout with plain day letters and inline status text.
- Shorts platform tiles are hidden until their configuration finishes loading.
- Upgraded dependencies and regenerated the Drift database code.
