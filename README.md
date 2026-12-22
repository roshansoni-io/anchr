<div align="center">
  <img src="docs/assets/anchr.png" width="112" alt="anchr app icon" />

  <h1>anchr</h1>
  <p>A private, open-source focus and digital wellbeing app for Android — no ads, no accounts, no tracking.</p>

  <p>
    <a href="https://github.com/roshansoni-io/anchr/releases/latest">
      <img src="https://github.com/machiav3lli/oandbackupx/raw/034b226cea5c1b30eb4f6a6f313e4dadcbb0ece4/badge_github.png" alt="Get it on GitHub" height="72" />
    </a>
    <a href="https://apps.obtainium.imranr.dev/redirect?r=obtainium://add/https://github.com/roshansoni-io/anchr">
      <img src="https://raw.githubusercontent.com/ImranR98/Obtainium/main/assets/graphics/badge_obtainium.png" alt="Get it on Obtainium" height="72" />
    </a>
  </p>

  <p>
    <a href="https://github.com/roshansoni-io/anchr/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/roshansoni-io/anchr?color=3b6f66&label=Release" /></a>
    <a href="https://github.com/roshansoni-io/anchr/releases"><img alt="Downloads" src="https://img.shields.io/github/downloads/roshansoni-io/anchr/total?color=3b6f66&label=Downloads" /></a>
    <a href="LICENSE"><img alt="GPL-2.0 license" src="https://img.shields.io/badge/License-GPL--2.0-3b6f66.svg" /></a>
  </p>
</div>

## Features

- **Focus sessions** — Countdown or stopwatch timers with session categories and a focus timeline.
- **Screen-time limits** — Daily limits for individual apps or groups, with Invincible Mode to lock restrictions once a limit is hit.
- **Usage insights** — Weekly breakdowns of screen time, app usage, and network data usage.
- **App & internet blocking** — Block distracting apps, cut off their internet access via Android's local VPN, and filter adult content.
- **Shorts & Reels blocking** — Block reels from instagram, shorts from all youtube clients and other apps.
- **YouTube Productive mode** — Keep YouTube useful: allow videos only from a list of channels you choose, while Shorts are blocked and browsing stays available.
- **Notification controls** — Batch, schedule, or mute notifications to cut down interruptions.
- **Automatic schedules** — Day-and-time focus rules with DND, reminders, alarms, and per-schedule app lists.
- **Parental controls** — Lock restrictions with device-admin permissions, biometrics, and tamper-resistant settings.

### YouTube Productive mode

Productive mode restricts the YouTube app and other clients like revanced and morphe to an allowlist of channels. Shorts and videos from channels not on your list are blocked, while browsing and channel search stay available. Focus Mode enforces productive mode, and productive YouTube time is tracked separately from distracting screen time.

## Install

Requires **Android 7.0 (API 24)** or newer.

- **Obtainium (recommended for auto-updates):** Tap the **Get it on Obtainium** badge above on Android, or add `https://github.com/roshansoni-io/anchr` manually in Obtainium.
- **GitHub Releases:** Download an APK from [Releases](https://github.com/roshansoni-io/anchr/releases/latest). Every release includes `SHA256SUMS.txt` for checksum verification.

| APK | Device |
| --- | --- |
| `arm64-v8a` | Most modern Android phones (recommended) |
| `armeabi-v7a` | Older 32-bit devices |
| `x86_64` | Emulators and some Chromebooks |
| `universal` | Any device (larger download) |

## Privacy

anchr works entirely offline and collects no personal data. The Android `INTERNET` permission is used strictly by the local VPN service to block network access for selected apps—no traffic leaves your device. Release APK signing fingerprints are published in [VERIFICATION.md](docs/VERIFICATION.md).

## Build from source

Requires Flutter (stable), JDK 17, and the Android SDK.

```sh
git clone https://github.com/roshansoni-io/anchr.git
cd anchr
bash tool/fetch_sqlite.sh
flutter pub get
flutter build apk --release --split-per-abi
```

SQLite is compiled from source—`tool/fetch_sqlite.sh` downloads and verifies the SQLite amalgamation at build time rather than vendoring binaries. For release signing, full setup, and deep-link documentation, see [CONTRIBUTING.md](docs/CONTRIBUTING.md) and [API.md](docs/API.md).

## Contributing

- [Report a bug](https://github.com/roshansoni-io/anchr/issues/new?template=bug_report.yml)
- [Request a feature](https://github.com/roshansoni-io/anchr/issues/new?template=feature_request.yml)
- [Report a security issue](https://github.com/roshansoni-io/anchr/security/advisories/new)
- [Contributing guide](docs/CONTRIBUTING.md)

## Credits & license

anchr is a fork of [Mindful](https://github.com/akaMrNagar/Mindful) by [Pawan Nagar](https://github.com/akaMrNagar), with upstream copyright notices preserved in [NOTICE](NOTICE) and translations inherited from the upstream Crowdin contributors.

Licensed under the [GNU General Public License v2.0](LICENSE). anchr does not accept donations—support the original project via [upstream channels](https://github.com/akaMrNagar/Mindful).
