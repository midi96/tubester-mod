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
   integer **versionCode** (F-Droid keys updates off this; it must increase
   every release).
3. Add a matching F-Droid changelog file:
   `fastlane/metadata/android/en-US/changelogs/<versionCode>.txt`.
4. Build a release APK and **scan a real card with it** — `flutter test` does not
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
6. Update the recipe in your `fdroiddata` fork for the new release (`versionName`,
   `versionCode`, and `commit` — the **full 40-char commit hash**, never the tag
   name; get it with `git rev-list -n1 vX.Y.Z`), then run `fdroid lint` and
   `fdroid rewritemeta` on it before opening the merge request.
7. (Optional) Build and attach an APK to a Codeberg release for people who don't
   use F-Droid — this needs your own signing key (see below).

## Store listing metadata (fastlane)

F-Droid reads the store listing from `fastlane/metadata/android/en-US/`:

- `title.txt`, `short_description.txt`, `full_description.txt` — present.
- `changelogs/<versionCode>.txt` — one per release.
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
    versionCode: 1
    commit: a7d431ab2ccfade2798221e9a81d3c9e0164941f
    output: build/app/outputs/flutter-apk/app-release.apk
    srclibs:
      - flutter@stable
    prebuild:
      - $$flutter$$/bin/flutter config --no-analytics --no-cli-animations
      - $$flutter$$/bin/flutter pub get --enforce-lockfile
    build: $$flutter$$/bin/flutter build apk --release

AutoUpdateMode: Version
UpdateCheckMode: Tags
UpdateCheckData: pubspec.yaml|version:\s+\d+\.\d+\.\d+\+(\d+)|.|version:\s+(\d+\.\d+\.\d+)\+
CurrentVersion: 1.0.0
CurrentVersionCode: 1
```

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
flutter build apk --release
# Play Core must report 0 hits:
unzip -p build/app/outputs/flutter-apk/app-release.apk 'classes*.dex' \
  | strings | grep -c "com/google/android/play/core"
# Permissions should be only INTERNET and CAMERA:
aapt2 dump badging build/app/outputs/flutter-apk/app-release.apk | grep uses-permission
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

- **Pin the exact Flutter version** — replace `flutter@stable` (a moving branch)
  with the tag you build with, e.g. `flutter@3.24.3`.
- **Build at a fixed absolute path and relocate `PUB_CACHE`** — Dart bakes
  absolute paths into `.dart_tool/package_config.json` and the kernel snapshot,
  so both builds must use the same project path and pub-cache path.

  ```yaml
  Builds:
    - versionName: 1.0.0
      versionCode: 1
      commit: a7d431ab2ccfade2798221e9a81d3c9e0164941f
      output: build/app/outputs/flutter-apk/app-release.apk
      srclibs:
        - flutter@3.24.3              # ← pin the EXACT version, never `stable`
      prebuild:
        - export repo=/home/vagrant/build/tubester   # any fixed path; reuse it in build:
        - cd ..
        - mv <CHECKOUT_DIR> $repo     # ← checkout dir name from the build log
        - pushd $repo
        - export PUB_CACHE=$(pwd)/.pub-cache
        - $$flutter$$/bin/flutter config --no-analytics --no-cli-animations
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
        - $$flutter$$/bin/flutter build apk --release
        - popd
        - mv $repo <CHECKOUT_DIR>
  ```

  (Note: with the srclib method the Flutter SDK lives outside the scanned tree at
  `$$flutter$$`, so no `.flutter` `scanignore`/`scandelete` is needed — only the
  in-tree `.pub-cache` we relocated.)

**2. Point F-Droid at your signed APK and declare your key** — top-level fields,
alongside `AutoUpdateMode`:

  ```yaml
  Binaries: https://codeberg.org/pako/tubester/releases/download/v%v/app-release.apk
  AllowedAPKSigningKeys:
    - <sha-256 of your signing cert, lowercase hex, no colons>
  ```

  `%v` expands to the versionName, so tag `v1.0.0` must ship an `app-release.apk`
  release asset. Get the fingerprint from the keystore
  (`keytool -list -v -keystore upload-keystore.jks -alias upload`, take the
  `SHA256:` line, drop the colons, lowercase) or from a built APK
  (`apksigner verify --print-certs app-release.apk`).

**3. Each release:** build → sign → upload the signed APK to the Codeberg
release, then rebuild from source with `fdroid build` and compare against your
signed APK with `diffoscope` until they are identical apart from the signature
block. Every mismatch is another nondeterminism source to chase (timestamps,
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
