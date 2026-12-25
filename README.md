<div align="center">
  <img src="docs/assets/anchr.png" width="112" alt="anchr app icon" />

  <h1>anchr</h1>
  <p><strong>A private, open-source focus and digital wellbeing app for Android.</strong><br />No ads. No accounts. No tracking.</p>

  <p>
    <a href="https://github.com/roshansoni-io/anchr/releases/latest">
      <img src="https://github.com/machiav3lli/oandbackupx/raw/034b226cea5c1b30eb4f6a6f313e4dadcbb0ece4/badge_github.png" alt="Get it on GitHub" height="72" />
    </a>
    <a href="https://apps.obtainium.imranr.dev/redirect?r=obtainium://add/https://github.com/roshansoni-io/anchr">
      <img src="https://raw.githubusercontent.com/ImranR98/Obtainium/main/assets/graphics/badge_obtainium.png" alt="Get it on Obtainium" height="72" />
    </a>
    <a href="https://rookieenough.github.io/Orion-Data/app/?id=anchr">
      <img src="https://raw.githubusercontent.com/RookieEnough/Orion-Store/main/assets/orion-badge.png" alt="Get it on Orion Store" height="72" />
    </a>
  </p>

  <p>
    <a href="https://github.com/roshansoni-io/anchr/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/roshansoni-io/anchr?color=3b6f66&label=Release" /></a>
    <a href="https://github.com/roshansoni-io/anchr/releases"><img alt="Downloads" src="https://img.shields.io/github/downloads/roshansoni-io/anchr/total?color=3b6f66&label=Downloads" /></a>
    <a href="#installation"><img alt="Android 7.0+" src="https://img.shields.io/badge/Android-7.0%2B-3b6f66.svg" /></a>
    <a href="LICENSE"><img alt="GPL-2.0 license" src="https://img.shields.io/badge/License-GPL--2.0-3b6f66.svg" /></a>
  </p>

  <p>
    <a href="#features">Features</a> ·
    <a href="#youtube-productive-mode">YouTube Productive Mode</a> ·
    <a href="#installation">Installation</a> ·
    <a href="#privacy--security">Privacy</a> ·
    <a href="#build-from-source">Build</a> ·
    <a href="#contributing">Contributing</a>
  </p>
</div>

---

## Features

### Focus & Screen Time
- **Focus sessions** — Countdown or stopwatch timers with session categories and a focus timeline.
- **Screen-time limits** — Daily limits for individual apps or app groups, paired with **Invincible Mode** to lock restrictions once a limit is reached.
- **Usage insights** — Weekly breakdowns of screen time, app usage, and network data usage.

### Distraction & Content Blocking
- **App & internet blocking** — Block distracting apps, cut off their internet access through Android's local VPN, and filter adult content.
- **Shorts & Reels blocking** — Block Instagram Reels, YouTube Shorts across official and third-party clients, and short-form feeds in other apps.
- **YouTube Productive Mode** — Keep YouTube useful by allowing only channels you choose while blocking Shorts and keeping search and browsing available.

### Automation & Controls
- **Notification controls** — Batch, schedule, or mute notifications to cut down interruptions.
- **Automatic schedules** — Day-and-time focus rules with Do Not Disturb (DND), reminders, alarms, and per-schedule app lists.
- **Parental controls** — Lock restrictions with Device Admin permissions, biometrics, and tamper-resistant settings.

---

## YouTube Productive Mode

Productive Mode restricts the official YouTube app—as well as third-party clients like **ReVanced** and **Morphe**—to an allowlist of channels you choose.

- **Allowlisted channels only:** Videos from channels outside your list and all Shorts are blocked automatically.
- **Search stays usable:** Browsing and channel search remain available so you can still look up tutorials, lectures, or specific creators.
- **Integrated with Focus Mode:** Active focus sessions enforce Productive Mode, and productive YouTube time is tracked separately from distracting screen time.

---

## Installation

Requires **Android 7.0 (API 24)** or newer.

1. **Obtainium *(recommended for automatic updates)*:** Tap the **Get it on Obtainium** badge above on Android, or manually add `https://github.com/roshansoni-io/anchr` inside Obtainium.
2. **Orion Store:** Install and manage updates through [Orion Store](https://rookieenough.github.io/Orion-Data/app/?id=anchr) via the badge above.
3. **GitHub Releases:** Download the APK directly from [Releases](https://github.com/roshansoni-io/anchr/releases/latest). Every release includes `SHA256SUMS.txt` for checksum verification.

### Choosing the right APK

| APK | Target Device |
| :--- | :--- |
| `arm64-v8a` | Most modern Android phones *(recommended)* |
| `armeabi-v7a` | Older 32-bit Android devices |
| `x86_64` | Emulators and select Chromebooks |
| `universal` | Any device *(larger download)* |

---

## Privacy & Security

anchr runs **100% offline** and collects no personal data, analytics, or telemetry.

---

## Build from Source

### Prerequisites
- **Flutter** (stable channel)
- **JDK 17**
- **Android SDK**

### Steps

```sh
git clone [https://github.com/roshansoni-io/anchr.git](https://github.com/roshansoni-io/anchr.git)
cd anchr
bash tool/fetch_sqlite.sh
flutter pub get
flutter build apk --release --split-per-abi
```

> [!NOTE]
> SQLite is compiled from source rather than vendored as prebuilt binaries. `tool/fetch_sqlite.sh` downloads and verifies the SQLite amalgamation at build time.

For release signing, full environment setup, and deep-link documentation, see [CONTRIBUTING.md](docs/CONTRIBUTING.md) and [API.md](docs/API.md).

---

## Contributing

Contributions, bug reports, and feature ideas are welcome.

- [Report a bug](https://github.com/roshansoni-io/anchr/issues/new?template=bug_report.yml)
- [Request a feature](https://github.com/roshansoni-io/anchr/issues/new?template=feature_request.yml)
- [Report a security issue](https://github.com/roshansoni-io/anchr/security/advisories/new)
- [Read the contributing guide](docs/CONTRIBUTING.md)

---

## Credits & License

anchr is a fork of [Mindful](https://github.com/akaMrNagar/Mindful) by [Pawan Nagar](https://github.com/akaMrNagar). Upstream copyright notices are preserved in [NOTICE](NOTICE), and translations are inherited from the upstream Crowdin contributors.

Licensed under the [GNU General Public License v2.0](LICENSE). anchr does not accept donations—please support the original project via [upstream channels](https://github.com/akaMrNagar/Mindful).
