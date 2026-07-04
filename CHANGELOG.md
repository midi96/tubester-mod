# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.0.0] - 2026-07-16

Initial public release.

### Added

- Scan Hitster QR cards with an open-source scanner (zxing-cpp via
  `flutter_zxing`), keeping the app eligible for the main F-Droid repository.
- Resolve cards to songs via the community `songseeker-hitster-playlists`
  dataset, with on-device caching of mapping CSVs for 7 days and a YouTube
  search fallback for cards without a stored URL.
- Hand playback off to an external player (NewPipe / YouTube) after a
  spoiler-safe "flip the phone" countdown.
- Reveal-answer flow that keeps year/title/artist hidden until tapped.
- Explicit camera-permission request with an "Open settings" fallback.

[Unreleased]: https://codeberg.org/pako/tubester/compare/v1.0.0...HEAD
[1.0.0]: https://codeberg.org/pako/tubester/releases/tag/v1.0.0
