<div align="center">
  <img src="docs/assets/anchr.png" width="120" alt="anchr" />
  <h1>anchr</h1>
  <p><b>Stay anchored to what matters.</b></p>

  <a href="https://github.com/roshansoni-io/anchr/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/roshansoni-io/anchr?color=black&label=release" /></a>
  <a href="https://github.com/roshansoni-io/anchr/releases"><img alt="Downloads" src="https://img.shields.io/github/downloads/roshansoni-io/anchr/total?color=black" /></a>
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/badge/license-GPL--2.0-black" /></a>
  <a href="docs/API.md"><img alt="API" src="https://img.shields.io/badge/docs-API-black" /></a>
</div>

**anchr** is a free, open-source Android app for focus and digital wellbeing. It brings focus sessions, screen-time limits, app and internet blocking, notification control, and automatic focus schedules together in one place — with everything stored on your device.

## Features

- **Focus sessions** — Start a session with a countdown or stopwatch, choose a session type, and review your focus timeline.
- **Screen-time limits** — Set daily limits per app or per group. Invincible Mode keeps restrictions in place once a limit is reached.
- **Usage insights** — See screen time, app usage, and data usage across the week.
- **App & internet blocking** — Block distracting apps or cut their internet access through a local VPN, and filter adult content.
- **Notification control** — Batch, schedule, or mute app notifications, and keep interruptions low during focus.
- **Focus schedules** — Turn focus mode on automatically by time and day, with DND, reminders, alarms, and per-schedule app lists.
- **Parental controls** — Protect restrictions with device-admin permissions, biometrics, and tamper-resistant settings.
- **Private by design** — No ads, no accounts, and no tracking. anchr works offline and keeps your data on your device.

## Install

Download the APK for your device from [Releases](https://github.com/roshansoni-io/anchr/releases/latest):

| ABI | Use for |
| --- | --- |
| `arm64-v8a` | Most phones (recommended) |
| `armeabi-v7a` | Older 32-bit devices |
| `x86_64` | Emulators and Chromebooks |
| `universal` | One APK for any device (larger download) |

Every release includes a `SHA256SUMS.txt` file. anchr requires Android 7.0 (API 24) or newer.

## Build from source

You need Flutter (stable channel), JDK 17, and the Android SDK.

```sh
git clone https://github.com/roshansoni-io/anchr.git
cd anchr
bash tool/fetch_sqlite.sh   # downloads and verifies the SQLite amalgamation
flutter pub get
flutter build apk --release --split-per-abi
```

SQLite is compiled from source, not downloaded as a prebuilt library. The
amalgamation is fetched by the script above and is not committed to the repo.

To sign a release build, create `android/key.properties` (it is gitignored):

```properties
storeFile=release.jks
storePassword=your-store-password
keyAlias=your-key-alias
keyPassword=your-key-password
```

See [CONTRIBUTING](docs/CONTRIBUTING.md) for the full development setup and [API](docs/API.md) for deep links.

## Releases

Pushing a `v*` tag runs the [Release APKs](.github/workflows/release.yml) workflow. It builds signed APKs per ABI and publishes them, with checksums, to a GitHub Release.

## Privacy

anchr does not collect or transmit personal data. The `INTERNET` permission is required only for the local VPN that blocks internet access for selected apps; no traffic is sent to a remote server.

Release APKs are signed with the certificate listed in [Verification](docs/VERIFICATION.md).

## Feedback

- [Report a bug](https://github.com/roshansoni-io/anchr/issues/new?template=bug_report.md)
- [Request a feature](https://github.com/roshansoni-io/anchr/issues/new?template=feature_request.md)
- [Report a vulnerability](https://github.com/roshansoni-io/anchr/security/advisories/new)

## Credits & license

anchr is a fork of [Mindful](https://github.com/akaMrNagar/Mindful), originally created by [Pawan Nagar](https://github.com/akaMrNagar). Upstream copyright notices and attribution are kept intact; see [NOTICE](NOTICE). Translations are inherited from the upstream project and its Crowdin contributors.

Licensed under the [GNU General Public License v2.0](LICENSE).

anchr does not accept donations. To support the original project, use the [upstream channels](https://github.com/akaMrNagar/Mindful).
