# Publishing Tubester

This is a maintainer runbook for cutting releases and getting Tubester onto
[F-Droid](https://f-droid.org/). It also covers signing keys and the trade-offs
between distribution channels.

## How F-Droid works (the short version)

F-Droid's **main repository builds every app from source on its own servers and
signs it with an F-Droid key.** That has three consequences:

1. **By default you don't manage a signing keystore for the main repo** —
   F-Droid signs with its own key. Tubester however uses the **reproducible
   builds** path (required by the reviewer on the inclusion MR): we sign our
   own APKs, F-Droid rebuilds from source, verifies the bytes match, and
   publishes *our* signature. So this repo does have a keystore — see
   "Signing keys" below, and guard it well.
2. **The app and all its dependencies must be free software.** No proprietary
   libraries (Google Play Services, Firebase, **ML Kit**, …). This is why the QR
   scanner uses `flutter_zxing` (zxing-cpp) instead of `mobile_scanner`.
3. Anything that talks to a non-free network service gets an **anti-feature
   flag**. Tubester will be tagged `NonFreeNet` because it uses YouTube. That
   is allowed; it just shows a label on the listing.

## Release checklist

1. Update `CHANGELOG.md`: move "Unreleased" entries under a new version heading.
2. Bump the version in `pubspec.yaml` — `version: X.Y.Z+N`, where `N` is the
   integer **versionCode** (it must increase every release). F-Droid publishes
   three per-ABI APKs whose codes derive as `N*10+1` / `N*10+2` / `N*10+3`
   (armeabi-v7a / arm64-v8a / x86_64 — see the recipe notes below).
3. Add matching F-Droid changelog files, one per published versionCode, all
   with the same content:
   `fastlane/metadata/android/en-US/changelogs/<N*10+1>.txt`, `<N*10+2>.txt`
   and `<N*10+3>.txt` (e.g. `21.txt`, `22.txt`, `23.txt` for `+2`).
4. Commit everything, then run the **release build at the canonical path** —
   the F-Droid recipe builds at the same one, which is what makes the APKs
   byte-identical (see "Reproducible builds" below). A clone ships only
   committed state, so this also guarantees the APKs match the commit you are
   about to tag:
   ```bash
   rm -rf /build/tubester
   git clone --local ~/Repositories/private/hitster-tube /build/tubester
   cp ~/Repositories/private/hitster-tube/android/key.properties /build/tubester/android/
   cd /build/tubester
   export PUB_CACHE=$PWD/.pub-cache
   flutter pub get --enforce-lockfile
   sed -i -e '1a add_link_options("LINKER:--build-id=none")' \
     $PUB_CACHE/hosted/pub.dev/flutter_zxing-*/src/CMakeLists.txt \
     $PUB_CACHE/hosted/pub.dev/jni-*/src/CMakeLists.txt
   flutter build apk --release --split-per-abi
   ```
   (The `sed` must match the one in the F-Droid recipe's `prebuild:` — see
   "Reproducible builds" for why.)
   Then **scan a real card** with the APK matching your phone
   (`app-arm64-v8a-release.apk` on any modern device) — `flutter test` does not
   cover the camera path, and the R8 settings below have broken scanning before.
5. Commit, then tag the release and push the tag:
   ```bash
   git tag -s v1.0.0 -m "Tubester 1.0.0"   # -s signs the tag
   git push origin v1.0.0
   ```
   F-Droid builds from this tag. Signing uses the SSH key, configured in this
   repo as `gpg.format=ssh` + `user.signingkey=~/.ssh/id_ed25519.pub`;
   `git tag -v` verifies it against `~/.ssh/allowed_signers`. For Codeberg to
   show the tag as **Verified**, that key must also be registered as a *signing*
   key in your account settings — Forgejo tracks auth and signing keys
   separately.
6. Create a **Codeberg release** on the tag and attach the three signed APKs
   from `/build/tubester/build/app/outputs/flutter-apk/` (with
   `key.properties` in place they are already signed with the release key —
   verify with `apksigner verify --print-certs`). The recipe's `binary:` URLs
   point at exactly these assets; F-Droid downloads them, rebuilds from
   source, and publishes *your* APKs once the bytes match.
7. Update the recipe in your `fdroiddata` fork for the new release: three build
   blocks (one per ABI) with the new `versionName`, versionCodes `N*10+1` /
   `N*10+2` / `N*10+3`, and `commit` — the **full 40-char commit hash**, never
   the tag name; get it with `git rev-list -n1 vX.Y.Z`. Then run `fdroid lint`
   and `fdroid rewritemeta` on it before opening the merge request.
8. If you upgraded Flutter since the last release: confirm `.metadata` still
   records the revision you actually build with (`flutter --version` prints it;
   the recipe checks out exactly the revision in `.metadata`), and check whether
   Flutter's default NDK changed (the recipe's `ndk:` must match
   `flutter.ndkVersion`).

## Store listing metadata (fastlane)

F-Droid reads the store listing from `fastlane/metadata/android/en-US/`:

- `title.txt`, `short_description.txt`, `full_description.txt` — present.
- `changelogs/<versionCode>.txt` — three per release, keyed to the published
  per-ABI codes (`N*10+1`, `N*10+2`, `N*10+3`); for 1.0.0 (`+1`) these are
  `11.txt`, `12.txt`, `13.txt`.
- `images/icon.png` — 512×512 PNG. Present.
- `images/phoneScreenshots/*.png` — present. Keep Hitster's logo and box art out
  of these (see the naming & trademark note below).

## Getting into the main F-Droid repo

F-Droid's app metadata lives in the **`fdroiddata`** repository, not in this one.
To request inclusion:

1. Read the official
   [Inclusion How-To](https://f-droid.org/docs/Inclusion_How-To/) and
   [Building Apps](https://f-droid.org/docs/Building_Applications/).
2. Either open a **"Request for Packaging"** issue on
   [gitlab.com/fdroid/fdroiddata](https://gitlab.com/fdroid/fdroiddata/-/issues)
   (maintainers write the recipe), **or** fork `fdroiddata` and add a metadata
   file `metadata/org.codeberg.pako.tubester.yml` yourself, then open a merge request there.
   (`fdroiddata` itself is hosted on GitLab, so that step uses a GitLab MR even
   though Tubester lives on Codeberg.)
3. Test the build locally first with
   [`fdroid build`](https://f-droid.org/docs/Building_Applications/) if you can.

### Starter metadata template (`metadata/org.codeberg.pako.tubester.yml`)

Adapt this in your `fdroiddata` fork. It is in the exact field order and style
`fdroid rewritemeta` produces — run `fdroid lint` and `fdroid rewritemeta` on it
before opening the merge request, since CI checks both.

```yaml
AntiFeatures:
  NonFreeNet:
    en-US: Resolves and plays songs from YouTube, a non-free network service.
Categories:
  - Game Helper
  - Multimedia
License: GPL-3.0-or-later
AuthorName: Pascal Koenig
SourceCode: https://codeberg.org/pako/tubester
IssueTracker: https://codeberg.org/pako/tubester/issues
Changelog: https://codeberg.org/pako/tubester/raw/branch/main/CHANGELOG.md

AutoName: Tubester

RepoType: git
Repo: https://codeberg.org/pako/tubester.git

Builds:
  - versionName: 1.0.0
    versionCode: 11
    commit: e382c4d2a9a2e93b6256abc6554d8cbee47882bc
    sudo:
      - mkdir -p /build
      - chown -R vagrant /build
    output: build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk
    binary: 
      https://codeberg.org/pako/tubester/releases/download/v%v/app-armeabi-v7a-release.apk
    srclibs:
      - flutter@stable
    prebuild:
      - flutterVersion=$(sed -n -E 's/^\s*revision:\s*"(.+)"/\1/p' .metadata)
      - '[[ $flutterVersion ]]'
      - git -C $$flutter$$ checkout -f $flutterVersion
      - export repo=/build/tubester
      - cd ..
      - mv org.codeberg.pako.tubester $repo
      - pushd $repo
      - export PUB_CACHE=$(pwd)/.pub-cache
      - $$flutter$$/bin/flutter config --no-analytics
      - $$flutter$$/bin/flutter pub get --enforce-lockfile
      - sed -i -e '1a add_link_options("LINKER:--build-id=none")' $PUB_CACHE/hosted/pub.dev/flutter_zxing-*/src/CMakeLists.txt
      - sed -i -e '1a add_link_options("LINKER:--build-id=none")' $PUB_CACHE/hosted/pub.dev/jni-*/src/CMakeLists.txt
      - popd
      - mv $repo org.codeberg.pako.tubester
    scandelete:
      - .pub-cache
    build:
      - export repo=/build/tubester
      - cd ..
      - mv org.codeberg.pako.tubester $repo
      - pushd $repo
      - export PUB_CACHE=$(pwd)/.pub-cache
      - $$flutter$$/bin/flutter build apk --release --split-per-abi --target-platform=android-arm
      - popd
      - mv $repo org.codeberg.pako.tubester
    ndk: 28.2.13676358

  - versionName: 1.0.0
    versionCode: 12
    commit: e382c4d2a9a2e93b6256abc6554d8cbee47882bc
    sudo:
      - mkdir -p /build
      - chown -R vagrant /build
    output: build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
    binary: 
      https://codeberg.org/pako/tubester/releases/download/v%v/app-arm64-v8a-release.apk
    srclibs:
      - flutter@stable
    prebuild:
      - flutterVersion=$(sed -n -E 's/^\s*revision:\s*"(.+)"/\1/p' .metadata)
      - '[[ $flutterVersion ]]'
      - git -C $$flutter$$ checkout -f $flutterVersion
      - export repo=/build/tubester
      - cd ..
      - mv org.codeberg.pako.tubester $repo
      - pushd $repo
      - export PUB_CACHE=$(pwd)/.pub-cache
      - $$flutter$$/bin/flutter config --no-analytics
      - $$flutter$$/bin/flutter pub get --enforce-lockfile
      - sed -i -e '1a add_link_options("LINKER:--build-id=none")' $PUB_CACHE/hosted/pub.dev/flutter_zxing-*/src/CMakeLists.txt
      - sed -i -e '1a add_link_options("LINKER:--build-id=none")' $PUB_CACHE/hosted/pub.dev/jni-*/src/CMakeLists.txt
      - popd
      - mv $repo org.codeberg.pako.tubester
    scandelete:
      - .pub-cache
    build:
      - export repo=/build/tubester
      - cd ..
      - mv org.codeberg.pako.tubester $repo
      - pushd $repo
      - export PUB_CACHE=$(pwd)/.pub-cache
      - $$flutter$$/bin/flutter build apk --release --split-per-abi --target-platform=android-arm64
      - popd
      - mv $repo org.codeberg.pako.tubester
    ndk: 28.2.13676358

  - versionName: 1.0.0
    versionCode: 13
    commit: e382c4d2a9a2e93b6256abc6554d8cbee47882bc
    sudo:
      - mkdir -p /build
      - chown -R vagrant /build
    output: build/app/outputs/flutter-apk/app-x86_64-release.apk
    binary: https://codeberg.org/pako/tubester/releases/download/v%v/app-x86_64-release.apk
    srclibs:
      - flutter@stable
    prebuild:
      - flutterVersion=$(sed -n -E 's/^\s*revision:\s*"(.+)"/\1/p' .metadata)
      - '[[ $flutterVersion ]]'
      - git -C $$flutter$$ checkout -f $flutterVersion
      - export repo=/build/tubester
      - cd ..
      - mv org.codeberg.pako.tubester $repo
      - pushd $repo
      - export PUB_CACHE=$(pwd)/.pub-cache
      - $$flutter$$/bin/flutter config --no-analytics
      - $$flutter$$/bin/flutter pub get --enforce-lockfile
      - sed -i -e '1a add_link_options("LINKER:--build-id=none")' $PUB_CACHE/hosted/pub.dev/flutter_zxing-*/src/CMakeLists.txt
      - sed -i -e '1a add_link_options("LINKER:--build-id=none")' $PUB_CACHE/hosted/pub.dev/jni-*/src/CMakeLists.txt
      - popd
      - mv $repo org.codeberg.pako.tubester
    scandelete:
      - .pub-cache
    build:
      - export repo=/build/tubester
      - cd ..
      - mv org.codeberg.pako.tubester $repo
      - pushd $repo
      - export PUB_CACHE=$(pwd)/.pub-cache
      - $$flutter$$/bin/flutter build apk --release --split-per-abi --target-platform=android-x64
      - popd
      - mv $repo org.codeberg.pako.tubester
    ndk: 28.2.13676358

AllowedAPKSigningKeys: 4d882e5b232e07e69d44b9b130fdeda2bf9ba64a51ec48628cd1d0db19665d13

AutoUpdateMode: Version
UpdateCheckMode: Tags
VercodeOperation:
  - '%c * 10 + 1'
  - '%c * 10 + 2'
  - '%c * 10 + 3'
UpdateCheckData: pubspec.yaml|version:\s.+\+(\d+)|.|version:\s(.+)\+
CurrentVersion: 1.0.0
CurrentVersionCode: 13
```

This follows F-Droid's official
[`templates/build-flutter.yml`](https://gitlab.com/fdroid/fdroiddata/-/blob/master/templates/build-flutter.yml)
using the **srclib method** (the template's alternative is a `.flutter` git
submodule in the app repo), with one build block per ABI, the way recently
merged Flutter recipes (`com.yash.xpenc`, `io.github.evokelektrique.tunnelforge`)
apply it. The only template parts left out are `rm:` (Tubester has no
`ios`/`linux`/`macos`/`web`/`windows` directories to delete) and the
`sudo:`/`mv`-to-fixed-path steps (only needed for reproducible builds, see
below).

Notes on the non-obvious fields:

- **`Categories`** — F-Droid retired the broad `Games` category in favour of
  genre-specific ones. `Game Helper` ("game helper, assistant, companion, score
  board, timer") is what Tubester actually is: a companion to a physical game,
  not a game. The valid list lives in `config/categories.yml` in `fdroiddata`.
- **`UpdateCheckData`** — Flutter sets versionCode/versionName from
  `pubspec.yaml` at build time, so `build.gradle.kts` holds no literal for
  F-Droid to parse and `fdroid checkupdates` fails with *"Couldn't find any
  version information"*. This points it at `pubspec.yaml` instead. The format is
  `<file>|<versionCode regex>|<file, "." = reuse>|<versionName regex>`, and in
  `Tags` mode the fields are repo-relative paths, **not** URLs.
- **`commit:` is a full 40-char commit hash, not the tag.** F-Droid reviewers
  reject a tag or branch name here because it's mutable — pin the exact commit
  the tag points to (`git rev-list -n1 v1.0.0`). Note that on a *signed/annotated*
  tag, plain `git rev-parse v1.0.0` returns the tag **object**, not the commit;
  use `git rev-list -n1` (or `git rev-parse v1.0.0^{commit}`).
- **`flutter@stable` + the `.metadata` checkout** — the template's srclib
  method: the srclib clone tracks the moving `stable` branch, and `prebuild:`
  pins it to the exact framework revision recorded in `.metadata` (the Flutter
  tool maintains that file), following the template's extract → guard →
  checkout idiom; the `'[[ $flutterVersion ]]'` line fails the build if
  extraction ever comes up empty. Keep `.metadata` in sync with the Flutter you
  actually build with (checklist step 7).
- **`PUB_CACHE=$(pwd)/.pub-cache` + `scandelete`** — the template relocates the
  pub cache into the source tree so `fdroid scanner` checks the Dart
  dependencies too; `scandelete` then lets the scanner delete anything it flags
  in there instead of failing the build. Each phase runs in its own shell,
  which is why the `export` is repeated under `build:`.
- **`--split-per-abi` + `VercodeOperation`** — one build block and one APK per
  ABI, with the `%c * 10 + n` version-code scheme from the template
  (F-Droid maintainers require it for Flutter apps). Flutter's *default*
  numbering for split APKs is `abi*1000 + N`, so a block in
  `android/app/build.gradle.kts` (provided verbatim by the F-Droid reviewer)
  overrides it to `N*10 + abi` with `armeabi-v7a=1`, `arm64-v8a=2`,
  `x86_64=3` — hence versionCodes 11/12/13 for `+1`. The `VercodeOperation`
  list tells `fdroid checkupdates` how to derive the three codes from the `N`
  it reads out of `pubspec.yaml`, and **must stay in lockstep with the gradle
  override**. This numbering is permanent once published — reverting to a
  single universal APK would ship a versionCode below what users already have
  installed.
- **`ndk: 28.2.13676358`** — Flutter 3.44's default (`flutter.ndkVersion`,
  which `android/app/build.gradle.kts` uses); the buildserver provisions the
  NDK named here, and `flutter_zxing`'s native build needs it. Bump it when the
  pinned Flutter's default changes.
- **`binary:` + `AllowedAPKSigningKeys`** — the reproducible-builds fields,
  added at reviewer request. `binary:` names the signed release asset for each
  ABI (`%v` expands to the versionName), and `AllowedAPKSigningKeys` is the
  SHA-256 of the signing certificate (lowercase hex, no colons). F-Droid
  downloads the binary, rebuilds from source, verifies both match apart from
  the signature, and publishes *your* signed APK. Keystore details under
  "Signing keys" below.
- **`pub get --enforce-lockfile`** — builds against the committed `pubspec.lock`
  and fails if resolution would change it, per the F-Droid Flutter template.
- **`AutoUpdateMode: Version`** — no `v%v` pattern despite the `v`-prefixed
  tags. The old `Version v%v` form is now rejected by the metadata schema.
  `fdroid checkupdates` still auto-adds later releases from new tags; on any
  entry you write or edit by hand, keep pinning the full commit hash.

### Keeping the F-Droid scanner happy

`fdroid scanner` rejects a build that ships proprietary code. Three settings in
`android/` exist solely to satisfy it — **do not regress them**:

| Setting | Where | Why |
| --- | --- | --- |
| `shrink=true` | `android/gradle.properties` | Flutter maps this onto R8's `isMinifyEnabled`. Without it, the embedding's unused Play Store deferred-component classes stay in the dex and the scanner errors on `com/google/android/play/core/…`. The scanner runs `dexdump` and matches its whole output, so a mere *reference* fails — excluding the library is not enough on its own. |
| `dependenciesInfo { includeInApk = false }` | `android/app/build.gradle.kts` | AGP otherwise writes an encrypted dependency list into the APK signing block (ID `0x504B4453`), which the scanner rejects as *"extra signing block 'Dependency metadata'"*. Only Google Play consumes it. |
| `configurations.all { exclude(group = "com.google.android.play", module = "core") }` | `android/app/build.gradle.kts` | Keeps the proprietary Play Core library out of the dependency graph entirely. Write it in this `group`/`module` form — the scanner's Gradle signatures match the coordinate form `com.google.android.play:core`, so spelling it that way in a **non-comment** line would trip the source scan. |

Note that `shrink=true` re-enables R8, which was previously disabled because it
broke QR scanning by stripping ML Kit's reflection registrars. That no longer
applies (`flutter_zxing` is native FFI, no reflection), but **scan a real card
from a release APK after touching R8 settings** — no test in this repo covers
the camera path.

To check a release APK locally before tagging:

```bash
flutter build apk --release --split-per-abi
# Play Core must report 0 hits:
unzip -p build/app/outputs/flutter-apk/app-arm64-v8a-release.apk 'classes*.dex' \
  | strings | grep -c "com/google/android/play/core"
# Expected permissions: INTERNET, CAMERA, ACCESS_NETWORK_STATE (pulled in by a
# plugin), plus the harmless AndroidX self-permission
# <appId>.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION. Anything else is a regression:
aapt2 dump badging build/app/outputs/flutter-apk/app-arm64-v8a-release.apk | grep uses-permission
```

## Signing keys

The release keystore signs every distributed APK: the reproducible-build assets
F-Droid verifies (see below), Codeberg releases, and IzzyOnDroid if ever used.
It **exists since 2026-07-18** and is Tubester's permanent signing identity —
losing it means every user must uninstall to upgrade, and F-Droid can never
switch keys for a published app:

- Keystore: `~/.keystores/tubester-upload.jks` (RSA 2048, valid 10000 days,
  alias `upload`, `CN=Pascal Koenig`). **Not** in any repo.
- Store and key password: in `android/key.properties` (git-ignored — never
  commit it, the `.jks`, or the passwords; there is no other copy).
- Certificate SHA-256 (the `AllowedAPKSigningKeys` value):
  `4d882e5b232e07e69d44b9b130fdeda2bf9ba64a51ec48628cd1d0db19665d13`.

**Back up the keystore and `key.properties` now** — somewhere safe, private,
and off this machine.

`android/app/build.gradle.kts` picks up `key.properties` automatically for
release builds and falls back to the debug key when the file is absent
(contributors and CI never need it):

```properties
storeFile=/absolute/path/to/tubester-upload.jks
storePassword=…
keyPassword=…
keyAlias=upload
```

### Reproducible builds

**Status: active since 1.0.0 — the reviewer on the inclusion MR required it.**
F-Droid publishes *our* signed APKs instead of re-signing with its key, so
Tubester carries one signature on F-Droid and Codeberg releases alike, and the
listing gets the "built reproducibly" badge. All the machinery lives in the
recipe above and in the release checklist; this section explains why the
pieces exist and how to debug a verification failure.

**How it works:** each build block names a `binary:` — the signed APK attached
to the Codeberg release — and `AllowedAPKSigningKeys` pins the signing
certificate. F-Droid downloads the binary, builds the same commit from source,
and only publishes (with *your* signature) if both are byte-identical apart
from the signing block.

**Why everything insists on `/build/tubester`:** Dart bakes the build path
into the AOT snapshot — `libapp.so` carries source URIs like
`<path>/.dart_tool/flutter_build/dart_plugin_registrant.dart`. Builds of the
same commit from two different directories differ (verified 2026-07-18),
while two fresh clones built at the same path come out **byte-identical,
signatures included**. So the local release build (checklist step 4) and the
recipe's `sudo:` + `mv`-to-`$repo` dance must use the same absolute path and
the same in-tree `PUB_CACHE`. `/build` is a one-time local setup:
`sudo mkdir -p /build && sudo chown $USER /build`.

**Why the `--build-id=none` seds:** the two NDK-built plugin libraries
(`libflutter_zxing.so`, `libdartjni.so`) carry a GNU build-id — a hash the
linker computes over the not-yet-stripped library, whose debug info embeds
the local NDK install path. Identical build paths therefore aren't enough:
the id still differs per machine, and F-Droid's first verification run of
1.0.0 tripped over exactly those two files (nothing else). The `sed` in
`prebuild:` — mirrored in the step-4 release build — injects
`add_link_options("LINKER:--build-id=none")` into both packages'
`src/CMakeLists.txt`, dropping the note entirely; other reproducible Flutter
recipes in `fdroiddata` use the same trick.

**Everything else is already pinned:** the Flutter revision via `.metadata`
(extract → guard → checkout), Dart packages via `pubspec.lock`
(`--enforce-lockfile`), the NDK via `ndk:`. The remaining unpinned inputs are
whatever the buildserver provides (JDK, SDK build-tools) — if F-Droid's
verification still fails, download its APK from the build log, compare it with
your release asset using `diffoscope`, and chase whatever differs; the
official [Reproducible Builds](https://f-droid.org/docs/Reproducible_Builds/)
guide lists the usual suspects.

**Key history:** the signing key (see "Signing keys") was created 2026-07-18,
before the first published build — the only moment that choice was free.
F-Droid adopts the key from the first published version and can never switch
it afterwards.

## A note on naming & trademark

"Hitster" is a registered trademark, which is why the app is called **Tubester**,
ships under the package ID `org.codeberg.pako.tubester` (reverse-DNS for the
Codeberg account that hosts it, the same convention as `io.github.user.*`), and
lives at a repository URL with no "Hitster" in it. The app only references Hitster
descriptively, to explain compatibility, and keeps a visible "not affiliated"
disclaimer in the README and the app itself — keep that disclaimer.

F-Droid reviewers are still cautious about anything that could be seen as
infringing (name, icon, screenshots). Two things to keep clean before the first
release: (1) don't use Hitster's logo or box art in the app icon or store
screenshots, and (2) note that the package ID cannot change after the first
release without shipping a separate app, so lock it in now.

## Alternative: IzzyOnDroid

If the main-repo requirements or review timeline are a hurdle,
[IzzyOnDroid](https://apt.izzysoft.de/fdroid/) is a popular F-Droid-compatible
repo that ingests prebuilt APKs from your releases. It still requires a FOSS
license but is more lenient about build recipes. You sign those APKs yourself
(see above).
