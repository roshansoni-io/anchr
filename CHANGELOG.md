# Changelog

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
