# Publishing Tubester

This is a maintainer runbook for cutting releases and getting Tubester onto
[F-Droid](https://f-droid.org/). It also covers signing keys and the trade-offs
between distribution channels.

## How F-Droid works (the short version)

F-Droid's **main repository builds every app from source on its own servers and
signs it with an F-Droid key.** That has three consequences:

1. **You do not create or manage a signing keystore for the main repo.** There
   is nothing secret to protect for that channel.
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
4. Build the release APKs (`flutter build apk --release --split-per-abi`) and
   **scan a real card** with the one matching your phone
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
6. Update the recipe in your `fdroiddata` fork for the new release: three build
   blocks (one per ABI) with the new `versionName`, versionCodes `N*10+1` /
   `N*10+2` / `N*10+3`, and `commit` — the **full 40-char commit hash**, never
   the tag name; get it with `git rev-list -n1 vX.Y.Z`. Then run `fdroid lint`
   and `fdroid rewritemeta` on it before opening the merge request.
7. If you upgraded Flutter since the last release: confirm `.metadata` still
   records the revision you actually build with (`flutter --version` prints it;
   the recipe checks out exactly the revision in `.metadata`), and check whether
   Flutter's default NDK changed (the recipe's `ndk:` must match
   `flutter.ndkVersion`).
8. (Optional) Build and attach the per-ABI APKs to a Codeberg release for people
   who don't use F-Droid — this needs your own signing key (see below).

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
    output: build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk
    srclibs:
      - flutter@stable
    prebuild:
      - flutterVersion=$(sed -n -E 's/^\s*revision:\s*"(.+)"/\1/p' .metadata)
      - '[[ $flutterVersion ]]'
      - git -C $$flutter$$ checkout -f $flutterVersion
      - export PUB_CACHE=$(pwd)/.pub-cache
      - $$flutter$$/bin/flutter config --no-analytics
      - $$flutter$$/bin/flutter pub get --enforce-lockfile
    scandelete:
      - .pub-cache
    build:
      - export PUB_CACHE=$(pwd)/.pub-cache
      - $$flutter$$/bin/flutter build apk --release --split-per-abi --target-platform=android-arm
    ndk: 28.2.13676358

  - versionName: 1.0.0
    versionCode: 12
    commit: e382c4d2a9a2e93b6256abc6554d8cbee47882bc
    output: build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
    srclibs:
      - flutter@stable
    prebuild:
      - flutterVersion=$(sed -n -E 's/^\s*revision:\s*"(.+)"/\1/p' .metadata)
      - '[[ $flutterVersion ]]'
      - git -C $$flutter$$ checkout -f $flutterVersion
      - export PUB_CACHE=$(pwd)/.pub-cache
      - $$flutter$$/bin/flutter config --no-analytics
      - $$flutter$$/bin/flutter pub get --enforce-lockfile
    scandelete:
      - .pub-cache
    build:
      - export PUB_CACHE=$(pwd)/.pub-cache
      - $$flutter$$/bin/flutter build apk --release --split-per-abi --target-platform=android-arm64
    ndk: 28.2.13676358

  - versionName: 1.0.0
    versionCode: 13
    commit: e382c4d2a9a2e93b6256abc6554d8cbee47882bc
    output: build/app/outputs/flutter-apk/app-x86_64-release.apk
    srclibs:
      - flutter@stable
    prebuild:
      - flutterVersion=$(sed -n -E 's/^\s*revision:\s*"(.+)"/\1/p' .metadata)
      - '[[ $flutterVersion ]]'
      - git -C $$flutter$$ checkout -f $flutterVersion
      - export PUB_CACHE=$(pwd)/.pub-cache
      - $$flutter$$/bin/flutter config --no-analytics
      - $$flutter$$/bin/flutter pub get --enforce-lockfile
    scandelete:
      - .pub-cache
    build:
      - export PUB_CACHE=$(pwd)/.pub-cache
      - $$flutter$$/bin/flutter build apk --release --split-per-abi --target-platform=android-x64
    ndk: 28.2.13676358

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

## Signing keys (only for channels you build yourself)

You **only** need a keystore if you distribute APKs you built — GitLab/GitHub
releases, or a repo like **IzzyOnDroid** that ingests your prebuilt APKs. The
main F-Droid repo does not use it.

Create a keystore once and keep it forever (losing it means users must uninstall
to upgrade, because the signature changes):

```bash
keytool -genkey -v -keystore upload-keystore.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Then create `android/key.properties` (already git-ignored — never commit it, the
`.jks`, or its passwords):

```properties
storeFile=/absolute/path/to/upload-keystore.jks
storePassword=…
keyPassword=…
keyAlias=upload
```

`android/app/build.gradle.kts` picks this up automatically for release builds and
falls back to the debug key when the file is absent. **Back up the keystore and
passwords** somewhere safe and private.

### Reproducible builds (advanced, optional)

**Goal:** make F-Droid publish *your* signed APK instead of re-signing with its
own key, so Tubester carries one signature on F-Droid, Codeberg releases, and
IzzyOnDroid alike — users can then move between channels without reinstalling.
It requires your own keystore (above) plus a build that is **byte-for-byte
identical** from source. This is genuinely fiddly (expect several `diffoscope`
rounds); skip it for the first release. Read the official
[Reproducible Builds](https://f-droid.org/docs/Reproducible_Builds/) guide and
copy a currently-reproducible Flutter recipe from `fdroiddata` (grep `metadata/`
for `Binaries:` next to `flutter@`) — the sketch below is a starting point, not a
turnkey recipe, and its `scandelete`/path details track F-Droid's Flutter
template, which drifts.

**Decide the signing key first.** F-Droid can only adopt *your* key from the very
first published build. If 1.0.0 ships F-Droid-signed and you switch later, the
signature changes and every user must uninstall/reinstall. So if this is a goal,
sign your own release APKs with the keystore from day one.

**1. Remove nondeterminism from the build.** Two independent builds must match:

- **Pin the exact Flutter version** — the main recipe above already does this
  by checking out the revision recorded in `.metadata`; keep that in sync with
  the Flutter your signed APKs are built with.
- **Build at a fixed absolute path** — Dart bakes absolute paths into
  `.dart_tool/package_config.json` and the kernel snapshot, so both builds must
  use the same project path and pub-cache path. The in-tree `PUB_CACHE` is
  already in the main recipe; the reproducible extra is the `mv` dance that
  relocates the checkout to a fixed `$repo` path (upstream's template uses the
  path your own release CI builds at). One block shown — repeat per ABI:

  ```yaml
  Builds:
    - versionName: 1.0.0
      versionCode: 12
      commit: e382c4d2a9a2e93b6256abc6554d8cbee47882bc
      output: build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
      srclibs:
        - flutter@stable
      prebuild:
        - flutterVersion=$(sed -n -E 's/^\s*revision:\s*"(.+)"/\1/p' .metadata)
        - '[[ $flutterVersion ]]'
        - git -C $$flutter$$ checkout -f $flutterVersion
        - export repo=/home/vagrant/build/tubester   # any fixed path; reuse it in build:
        - cd ..
        - mv <CHECKOUT_DIR> $repo     # ← checkout dir name from the build log
        - pushd $repo
        - export PUB_CACHE=$(pwd)/.pub-cache
        - $$flutter$$/bin/flutter config --no-analytics
        - $$flutter$$/bin/flutter pub get --enforce-lockfile
        - popd
        - mv $repo <CHECKOUT_DIR>
      scandelete:
        - .pub-cache
      build:
        - export repo=/home/vagrant/build/tubester
        - cd ..
        - mv <CHECKOUT_DIR> $repo
        - pushd $repo
        - export PUB_CACHE=$(pwd)/.pub-cache
        - $$flutter$$/bin/flutter build apk --release --split-per-abi --target-platform=android-arm64
        - popd
        - mv $repo <CHECKOUT_DIR>
      ndk: 28.2.13676358
  ```

  (Note: with the srclib method the Flutter SDK lives outside the scanned tree at
  `$$flutter$$`, so no `.flutter` `scanignore`/`scandelete` is needed — only the
  in-tree `.pub-cache` we relocated.)

**2. Point F-Droid at your signed APKs and declare your key** — with split APKs
this is a per-build `binary:` field (each block names its own release asset)
plus the top-level `AllowedAPKSigningKeys`:

  ```yaml
    binary: https://codeberg.org/pako/tubester/releases/download/v%v/app-arm64-v8a-release.apk
  ```

  ```yaml
  AllowedAPKSigningKeys:
    - <sha-256 of your signing cert, lowercase hex, no colons>
  ```

  `%v` expands to the versionName, so tag `v1.0.0` must ship all three
  `app-<abi>-release.apk` release assets. Get the fingerprint from the keystore
  (`keytool -list -v -keystore upload-keystore.jks -alias upload`, take the
  `SHA256:` line, drop the colons, lowercase) or from a built APK
  (`apksigner verify --print-certs app-arm64-v8a-release.apk`).

**3. Each release:** build → sign → upload the signed per-ABI APKs to the
Codeberg release, then rebuild from source with `fdroid build` and compare
against your signed APKs with `diffoscope` until they are identical apart from
the signature block. Every mismatch is another nondeterminism source to chase (timestamps,
absolute paths, tool/NDK versions). Once it reproduces, F-Droid ships *your*
signed binary and shows the "built reproducibly" badge.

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
