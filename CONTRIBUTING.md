# Contributing to Tubester

Thanks for your interest in improving Tubester! This document explains how to
set up the project, the conventions we follow, and how to get changes merged.

By participating, you agree to abide by our [Code of Conduct](CODE_OF_CONDUCT.md).

## Song mappings belong upstream

Most "wrong/missing song" reports are **not** bugs in this app — the card→song
data comes from the community
[`songseeker-hitster-playlists`](https://github.com/andygruber/songseeker-hitster-playlists)
dataset. If a card resolves to the wrong track or a whole set is missing, please
fix or add it there; Tubester will pick it up automatically.

## Development setup

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) and the
Android SDK. Verify with:

```bash
flutter doctor        # "Android toolchain" must be green
flutter pub get
flutter run           # on a connected device / emulator
```

The `android/` platform folder is committed, so you normally don't need to
regenerate it. `tool/bootstrap.sh` can re-scaffold it against a newer Flutter
template, but it does not restore all hand-written Android config (signing,
manifest `<queries>`), so use it with care.

## Before you open a pull request

Please make sure the following pass locally:

```bash
dart format .                 # formatting
flutter analyze               # static analysis (must be clean)
flutter test                  # tests, if any are present
```

- Keep changes focused; one logical change per pull request.
- Match the surrounding code style. Every Dart source file starts with the
  `// SPDX-License-Identifier: GPL-3.0-or-later` header — keep it on new files.
- Update `CHANGELOG.md` under an "Unreleased" heading for user-visible changes.
- Update docs (README, this file) when behaviour or setup changes.

## Keeping the app F-Droid-friendly

Tubester targets the **main F-Droid repository**, which forbids proprietary
dependencies. When adding a package, check that it (and its transitive
dependencies) is FOSS and doesn't pull in Google Play Services, ML Kit, Firebase,
or similar. In particular, **do not reintroduce a barcode scanner backed by ML
Kit** (e.g. `mobile_scanner`) — the scanner must stay on `flutter_zxing`.

## Reporting bugs and requesting features

Open an issue using the templates. For bugs, include your device/Android
version, steps to reproduce, and the exact on-screen error text (the app shows
diagnostic details on failures).

## Licensing of contributions

Tubester is licensed under **GPL-3.0-or-later**. By submitting a
contribution, you agree that it is licensed under the same terms.
