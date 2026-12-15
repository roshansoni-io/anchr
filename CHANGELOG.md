# Changelog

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
