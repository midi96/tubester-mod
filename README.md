# Tubester

> Scan the QR code on a **Hitster** card and play its song on **YouTube** — in an
> external player like NewPipe — instead of Spotify.

[![F-Droid](https://img.shields.io/f-droid/v/org.codeberg.pako.tubester.svg)](https://f-droid.org/packages/org.codeberg.pako.tubester/)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![Platform: Android](https://img.shields.io/badge/platform-Android-3DDC84.svg)](#)
[![Built with Flutter](https://img.shields.io/badge/built%20with-Flutter-02569B.svg)](https://flutter.dev)

Tubester is a small, privacy-friendly Android app for playing the
[Hitster](https://hitstergame.com) music board game without a Spotify
subscription. Point it at a card, and it opens the matching song in an external
player of your choice. It's a YouTube-based cousin of
[SubSonicSter](https://codeberg.org/langhaarschneider/SubSonicSter), which does
the same thing against a self-hosted Subsonic server.

There are **no accounts, no ads, and no analytics** — see [Privacy](#privacy).

<!--
  Screenshots live in fastlane/metadata/android/en-US/images/phoneScreenshots/.
  Drop PNGs there and reference them here, e.g.:
  <p>
    <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/1.png" width="240">
    <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/2.png" width="240">
  </p>
-->

## Features

- 📷 **Scan Hitster QR cards** with a fully open-source scanner (zxing-cpp — no
  Google ML Kit).
- ▶️ **Hands off to an external player** (NewPipe recommended, or the YouTube
  app) for robust playback.
- 🙈 **Spoiler-safe game flow** — a "flip the phone" hint and countdown, with the
  year/title/artist hidden behind a **Reveal** button.
- 🌍 **Many sets supported** via the community
  [`songseeker-hitster-playlists`](https://github.com/andygruber/songseeker-hitster-playlists)
  dataset (German, French, Dutch, Nordics and many expansions).

## Install

### F-Droid (recommended)

Tubester is published in the **main F-Droid repository** as
`org.codeberg.pako.tubester`:

[<img src="https://fdroid.gitlab.io/artwork/badge/get-it-on.png" alt="Get it on F-Droid" height="80">](https://f-droid.org/packages/org.codeberg.pako.tubester/)

Builds are [reproducible](https://f-droid.org/docs/Reproducible_Builds/):
F-Droid rebuilds each release from source, checks the result is byte-identical
to the APKs published here, and then ships **those** APKs — signed with the
developer key, not F-Droid's. One APK is published per ABI (`armeabi-v7a`,
`arm64-v8a`, `x86_64`); F-Droid picks the right one for your device.

### Prebuilt APK

The same signed APKs are attached to each tagged release on
[Codeberg Releases](https://codeberg.org/pako/tubester/releases) — download the
one matching your device's ABI (`arm64-v8a` on any modern phone) and install it
directly. Because it is the identical binary with the identical signature, you
can switch between this and the F-Droid install without uninstalling.

### Build from source

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) plus the
[Android SDK](https://developer.android.com/studio) (command-line tools are
enough). Confirm your setup with `flutter doctor` — the "Android toolchain" line
must be green.

The `android/` platform folder is committed, so a fresh clone just needs:

```bash
flutter pub get
flutter run                 # run on a connected device / emulator
# or build an installable APK:
flutter build apk --release # -> build/app/outputs/flutter-apk/app-release.apk
```

Plug in an Android phone with **USB debugging** enabled (or start an emulator)
before `flutter run`. To actually hear songs, install
[NewPipe](https://newpipe.net/) (recommended) or the YouTube app.

## How it works

A Hitster QR code does **not** contain the song — it only encodes the card's
identity as a URL, e.g. `http://www.hitstergame.com/de/00268`. So the app:

1. **Scans** the QR code and extracts the language, optional expansion prefix,
   and card number ([lib/services/qr_parser.dart](lib/services/qr_parser.dart)).
2. **Maps** the card to a song by downloading the matching CSV from the
   community [`songseeker-hitster-playlists`](https://github.com/andygruber/songseeker-hitster-playlists)
   dataset and looking up the row by card number. Those CSVs already include the
   exact YouTube URL per card
   ([lib/services/card_repository.dart](lib/services/card_repository.dart)). CSVs
   are cached on device for 7 days.
3. **Plays** the song by handing the YouTube link off to an **external player**
   (NewPipe / YouTube) — automatically, after a short countdown. Cards without a
   URL in the data are resolved with a YouTube search first
   ([lib/services/youtube_service.dart](lib/services/youtube_service.dart), via
   [`youtube_explode_dart`](https://pub.dev/packages/youtube_explode_dart)).

### Game flow & spoiler handling

Scan → the app shows a **"turn the phone upside down"** hint with a **3-second
countdown** → NewPipe / YouTube opens and plays. The countdown gives everyone
time to flip the phone, because the external player shows the video **title**
(artist + song), which would spoil the round. Back in the app, the answer
(year / title / artist) stays hidden behind a **Reveal** button.

**Best setup — audio only, no title shown at all:** set NewPipe to open links in
the background: NewPipe → Settings → search *"opening links"* → set the default
action to **Background**. Then scanning plays audio in the background and the
title never appears on-screen.

Prefer NewPipe on the device but still land in YouTube? Set **Prefer NewPipe**
in Tubester's settings to always hand links to NewPipe.

## Supported sets

Any set covered by `songseeker-hitster-playlists`, including the base German,
French, Dutch and Nordics sets plus many expansions. If you scan a card from a
set that isn't in the data yet, the app tells you which CSV was missing — you can
[contribute the mapping upstream](https://github.com/andygruber/songseeker-hitster-playlists).

## Settings

The gear icon in the top-right corner of the home screen opens a small
settings screen:

- **Card mapping sources** — the sources Tubester downloads the card→song
  CSVs from, tried top to bottom until one returns the file for the scanned
  card. Add your own (e.g. a fork of the mapping data) or reorder them; the
  built-in community source cannot be removed.
- **Prefer NewPipe** — turn this on to open YouTube links directly in
  NewPipe whenever it is installed, instead of letting Android decide (which
  usually means the YouTube app, since it verifies youtube.com links).

## Project layout

```
lib/
  main.dart                      App entry + theme
  models/
    hitster_card.dart            Parsed card identity (language/prefix/number)
    song.dart                    Song row from the mapping CSV
  services/
    qr_parser.dart               hitstergame.com URL -> HitsterCard
    card_repository.dart         Download/cache CSV, map card -> Song
    app_settings.dart            Persisted settings (mapping sources, ...)
    youtube_service.dart         Search fallback -> YouTube watch URL
  ui/
    home_screen.dart             Landing screen with the Scan button
    scanner_screen.dart          Camera / QR scanner (flutter_zxing)
    player_screen.dart           Countdown + flip hint + external launch + reveal
    settings_screen.dart         Mapping sources + preferred player
tool/
  bootstrap.sh                   Regenerates the android/ folder + permissions
fastlane/metadata/               F-Droid store listing (title, descriptions, …)
```

## Privacy

Tubester has no accounts, no ads, and no analytics or tracking SDKs. It makes
exactly these network requests:

- Downloads the card→song mapping CSVs from GitHub
  (`raw.githubusercontent.com`), cached for 7 days.
- For cards without a stored URL, queries YouTube to find the video (via
  `youtube_explode_dart`).
- Opens the resulting YouTube link in whichever external player you choose.

Because it relies on YouTube, F-Droid flags it with the `NonFreeNet`
anti-feature. The only permissions requested are **Camera** (to scan) and
**Internet** (to fetch mappings and open links).

## Contributing

Contributions are welcome! Please read [CONTRIBUTING.md](CONTRIBUTING.md) for how
to build, the code style, and how to open issues and pull requests. By
participating you agree to abide by our
[Code of Conduct](CODE_OF_CONDUCT.md).

Missing or wrong song mappings are usually best fixed
[upstream in `songseeker-hitster-playlists`](https://github.com/andygruber/songseeker-hitster-playlists).

## Troubleshooting

- **Camera stays black / "permission required"** — grant the Camera permission
  (the app has a "Open settings" shortcut on the denied screen).
- **"No app found to open the link"** — install NewPipe or the YouTube app.
- **The title is visible / spoils the round** — set NewPipe to open links in the
  **Background** (see "Best setup" above), or just flip the phone during the
  countdown.
- **A card can't be found** — that set isn't in the mapping dataset yet; the
  error names the missing CSV.
- **Build fails on `compileSdk`/`minSdk`** — the app builds against
  `maxOf(flutter.minSdkVersion, 23)`, currently **`minSdk 24`** (Android 7.0);
  make sure your Android SDK has a recent platform installed.
- **Build fails with "NDK not configured"** — the open-source scanner compiles
  native code, so the build needs the Android NDK and CMake.
  `flutter_zxing` pins NDK `27.0.12077973`; install it via
  Android Studio's SDK Manager or
  `sdkmanager "ndk;27.0.12077973" "cmake;3.22.1"`.

## Acknowledgements

- [SubSonicSter](https://codeberg.org/langhaarschneider/SubSonicSter) — the
  Subsonic-based project that inspired this one.
- [`songseeker-hitster-playlists`](https://github.com/andygruber/songseeker-hitster-playlists)
  — the community card→song mapping dataset this app depends on.
- [flutter_zxing](https://pub.dev/packages/flutter_zxing) /
  [zxing-cpp](https://github.com/zxing-cpp/zxing-cpp) — the open-source barcode
  scanner.
- [NewPipe](https://newpipe.net/) — the recommended external player.

## AI disclosure

Parts of this project were co-authored with
[Claude](https://claude.com/claude-code), Anthropic's AI assistant. Every change
was reviewed by a human before landing, and the maintainers stand behind the code
as if they had typed every line themselves — bugs are ours, not the robot's.

## License

Copyright © 2026 Pascal Koenig and contributors.

Tubester is free software, licensed under the **GNU General Public License
v3.0 or later** (GPL-3.0-or-later). See [LICENSE](LICENSE) for the full text.

### Card→song data

The mapping data is **not** part of Tubester and is not covered by the license
above. It comes from
[`songseeker-hitster-playlists`](https://github.com/andygruber/songseeker-hitster-playlists)
by Andreas Gruber, licensed under the **MIT License** (© 2024 Andreas Gruber).
MIT is compatible with GPL-3.0-or-later, so the two coexist without conflict.

Tubester does not bundle or redistribute that data. The CSVs are fetched from
upstream at runtime, on your device, and cached there for 7 days
([lib/services/card_repository.dart](lib/services/card_repository.dart)) — the
APK ships no copy of them. Corrections to the mappings therefore belong
[upstream](https://github.com/andygruber/songseeker-hitster-playlists), not here.

## Legal note

This is a personal tool for playing a board game you own. It looks up songs on
YouTube and opens them in an external player of your choice (e.g. NewPipe). Use
it privately and at your own discretion. It is **not affiliated with** Hitster
or its publishers, Spotify, Google or YouTube. "Hitster" is a trademark of its
respective owner and is used here only to describe compatibility.
