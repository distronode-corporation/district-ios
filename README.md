<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/distronode-logo-dark.png">
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/distronode-logo-light.png">
  <img alt="Distronode" src=".github/assets/distronode-logo-light.png" width="220">
</picture>

# District AI for iOS

[![OpenSSF Best Practices](https://www.bestpractices.dev/projects/15870/badge)](https://www.bestpractices.dev/projects/15870)
[![OpenSSF Baseline](https://www.bestpractices.dev/projects/15870/baseline)](https://www.bestpractices.dev/projects/15870)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/distronode-corporation/district-ios/badge)](https://scorecard.dev/viewer/?uri=github.com/distronode-corporation/district-ios)
[![Latest release](https://img.shields.io/github/v/release/distronode-corporation/district-ios?label=release)](https://github.com/distronode-corporation/district-ios/releases/latest)
[![License: Apache-2.0](https://img.shields.io/github/license/distronode-corporation/district-ios)](LICENSE)
[![CI](https://github.com/distronode-corporation/district-ios/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/distronode-corporation/district-ios/actions/workflows/ci.yml)

The native iPhone and iPad app for District AI, the AI voice receptionist from
[Distronode](https://distronode.com) that answers a business's phone calls.

<img alt="The Overview on iPad, in a fictional review workspace" src="docs/images/ipad-overview.png" width="620">

*The Overview on iPad, in a fictional review workspace.*

## Quick start

Install it from the App Store and sign in with your District AI account.

<a href="https://apps.apple.com/app/id6809297970"><img alt="Download on the App Store" src="https://toolbox.marketingtools.apple.com/api/v2/badges/download-on-the-app-store/black/en-us" height="44"></a>

Or build it for the simulator on a Mac with Xcode 26.3 and XcodeGen (see
[Build and test](#build-and-test)):

```sh
xcodegen generate --spec project.yml
xcodebuild build -project DistrictAI.xcodeproj -scheme DistrictAI \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO
```

**Links:** [Distronode](https://distronode.com) ·
[project page](https://www.distronode.com/open-source/district-ios) ·
[Distronode on GitHub](https://github.com/distronode-corporation) ·
[CHANGELOG](CHANGELOG.md) · [ROADMAP](ROADMAP.md) ·
[SECURITY-MODEL](SECURITY-MODEL.md) ·
[GitLab mirror](https://gitlab.com/distronode-corporation/district-ios) (read-only mirror;
issues and pull requests live on GitHub)

## What it is

The native iPhone and iPad client for [District AI](https://www.distronode.com/district-ai),
the AI receptionist service by Distronode, [on the App Store](https://apps.apple.com/app/id6809297970).
It places and answers calls, and covers the inbox, contacts, meeting rooms and workspace
settings of a District AI workspace.

This repository and [district-core-swift](https://github.com/distronode-corporation/district-core-swift), the Swift package that holds most of
the app's logic, are the client's complete source, under the Apache License 2.0. The
District AI service it talks to is not open source; signing in needs a District AI
account. Without one you can still build the app, run every unit test and run the
signed-out UI tests.

**Without an account with us.** Today this app needs a District AI account to sign in. We
want the District AI apps to work without an account with us too. We have not worked out
what that looks like or whether it can work, and the answer depends on what people would
use them with, so we are asking before we build anything:
[tell us what you would connect them to](https://github.com/distronode-corporation/.github/discussions/1).

SwiftUI, Swift 6 language mode, iOS 17 and later, on iPhone and iPad (one universal app).
It embeds an Apple Watch companion (watchOS 10 or later: recent calls, the inbox, your
availability, a call's live transcript with instructions to the agent, and a card after
the call) and a notification service extension that puts the sender's name on a message
alert. Neither holds the session; see [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

Languages: English and Canadian French (fr-CA). The app follows the device's language; any
French reads Canadian French.

## iPad

On regular width the shell is a sidebar, and the list sections (Calls, Inbox, Contacts,
Desk, Support) get three columns: sidebar, list, detail. On compact width, which includes an
iPad in a narrow Split View, it is the same tab bar as the iPhone. Both layouts read one
navigation state, so a rotation or a Split View resize keeps the section, the open screen
and a call in progress. ⌘1 to ⌘5 switch sections, ⌘N, ⌘F and ⌘R do what they usually do,
and ⌘↩ sends an Inbox reply. Layout follows the width a view is given, never the device
type; `App/Tests/SourceBanTests.swift` enforces that.

## Requirements

- macOS with **Xcode 26.3** (CI selects exactly this version)
- **XcodeGen 2.46** or newer (the Xcode project is generated from `project.yml`)
- Deployment target **iOS 17.0**
- For linting: **SwiftFormat 0.63.0** and **SwiftLint 0.65.1**, the versions CI pins
- The lint tools also run on Linux in the Swift 6.2 image `ci/Dockerfile` defines

## Build and test

### DistrictCore

Most of the app's logic (models, the API client, repositories, auth and the call state
machines) lives in the DistrictCore package, in its own repository, [district-core-swift](https://github.com/distronode-corporation/district-core-swift).
Its tests run there, on macOS or Linux, with no simulator, network or account.
`project.yml` pins the release this app builds against (`exactVersion`), and Xcode
fetches it when it resolves the app's packages. To work on the core and the app
together, see "Changing DistrictCore" in [CONTRIBUTING.md](CONTRIBUTING.md).

### The app (macOS)

```sh
xcodegen generate --spec project.yml

# Build for the simulator. No signing is needed: the project carries no certificates,
# provisioning profiles or DEVELOPMENT_TEAM. ExportOptions.plist names the App Store
# team for the release workflow only.
xcodebuild build -project DistrictAI.xcodeproj -scheme DistrictAI \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO

# App-target unit tests, on an iPhone and on an iPad simulator.
xcodebuild test -project DistrictAI.xcodeproj -scheme DistrictAI \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:DistrictAITests CODE_SIGNING_ALLOWED=NO
xcodebuild test -project DistrictAI.xcodeproj -scheme DistrictAI \
  -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)' \
  -only-testing:DistrictAITests CODE_SIGNING_ALLOWED=NO

# The signed-out UI tests, as CI runs them.
xcodebuild test -project DistrictAI.xcodeproj -scheme DistrictAI \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:DistrictAIUITests/UnauthenticatedTests \
  -only-testing:DistrictAIUITests/LargerTextTests CODE_SIGNING_ALLOWED=NO
```

Use any simulator you have installed; `ci/sim-udid.sh iPhone` (or `iPad`) picks one
the way CI does and writes its udid to `simulator-udid.txt`.

Two things that are expected, not broken:

- **An unsigned build stops at "Try again", not "Sign in".** Without a signing identity
  the app has no Keychain access, so it cannot tell whether a session exists. The
  signed-out UI tests account for this. Running on a device needs your own signing
  team and bundle identifier; push, associated domains and Sign in with Apple are tied
  to the App Store build's team and will not work under yours.

### Lint

From the repository root:

```sh
swiftformat --lint .
swiftlint --strict
```

`--strict` turns every warning into an error. The two tools are configured to agree
with each other, which holds for the pinned versions.

## Repository layout

```
App/                    The SwiftUI app
  Sources/              Features/<Name>/ screens, Navigation/, Platform/ (CallKit,
                        PushKit, LiveKit, audio, notifications), Session/, DesignSystem/
  Tests/                DistrictAITests: app-level logic DistrictCore cannot reach
  UITests/              DistrictAIUITests
  SmokeUITests/         An end-to-end smoke suite; needs a demo account from the
                        environment and skips without one
  Shared/               Accessibility identifiers shared by the app and its UI tests
  WatchBridge/          The WatchConnectivity messages, compiled into the iOS and watch apps
  NotifyShared/         The notify token and sender lookup, shared with the extension
Watch/                  The Apple Watch app (live transcript, call cards, inbox), and
                        DistrictAIWatchTests
Complications/          The watch-face complications (availability, opt-in unread count)
NotificationService/    The notification service extension: a message alert's sender name
ci/                     The simulator picker CI runs, and a Dockerfile for the
                        Linux lint toolchain
scripts/                The release scripts and local test helpers
docs/ARCHITECTURE.md    How the pieces fit together
ExportOptions.plist     Export settings for the App Store release only
project.yml             The XcodeGen spec: this is the project; the .xcodeproj is
                        generated and never committed. It pins DistrictCore
project.local-core.yml  The same spec against a local district-core-swift clone
```

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the module boundaries, navigation
and the call stack.

## The contract gate

The recorded District AI API responses, and `ContractFixtureTests`, which holds every
model to them, live with the models in [district-core-swift](https://github.com/distronode-corporation/district-core-swift). A release of the core
has passed that gate, so a bump here brings models already checked against the service.

## Continuous integration

[`.github/workflows/ci.yml`](.github/workflows/ci.yml) runs on every push to `main` and
every pull request, and uses no secrets. It is ready for a merge queue (`merge_group`): a
queued pull request's commit runs every job, both `app` legs and `repeatable` included,
and the push to `main` that follows skips the macOS jobs, which already ran on that commit.

The jobs:

- **verify** (Linux, `swift:6.2.4`): SwiftFormat and SwiftLint over `App/`.
- **app** (macOS, Xcode 26.3): generates the project, resolves its packages and checks
  every `exactVersion` pin resolved as declared, builds once for testing, then runs
  `DistrictAITests` and the signed-out UI tests on an iPhone simulator, and on an iPad
  simulator too on pushes to `main` (a pull request's `app (iPad)` check is a stand-in
  that runs nothing), and holds the project's line coverage to a floor
  (`ci/coverage_floor.py`; see CONTRIBUTING.md).
- **repeatable** (macOS, pushes to `main` and dispatches): builds the app unsigned, in
  Release, twice from clean, and fails unless every file in the two bundles is byte for byte
  the same ([`ci/repeatable-build.sh`](ci/repeatable-build.sh), which is also the recipe for
  repeating a build yourself).
- **gitleaks** (Linux): scans the full git history for secrets, with the rules and
  allowlists in [`.gitleaks.toml`](.gitleaks.toml).
- **release scripts** (Linux): tests the release workflow's scripts against stubs.
- **dependency graph** (Linux): submits the Swift packages **app** resolved to GitHub's dependency graph,
  which cannot see them on its own; on pushes to `main` and pull requests from this
  repository.
- **dependency-review** (Linux, pull requests): fails a pull request that adds a
  dependency with a known moderate-or-worse vulnerability or a licence this project cannot
  ship, compared after the snapshot above has landed.

A bundle that discovers nothing reports success, so CI counts what ran. **app** fails if
`DistrictAITests` runs fewer than 820 or the signed-out UI tests fewer than 7. The first
is a ratchet a little below the current count (833 on 2026-10-25), so losing a handful of files fails,
while deleting one or two tests deliberately does not; the UI count is the exact sum of
the classes CI names. DistrictCore's own test floor and coverage gate run in its
repository.

[`codeql.yml`](.github/workflows/codeql.yml) runs CodeQL over the workflows on every
pull request, and [`codeql-swift.yml`](.github/workflows/codeql-swift.yml) over the app's
own Swift build weekly and on demand (LiveKit, Sentry and DistrictCore are built before
the trace starts, so they are not analysed here; DistrictCore is analysed in its own
repository). [`scorecard.yml`](.github/workflows/scorecard.yml) publishes the
OpenSSF Scorecard result behind the badge above.
[`package-pins.yml`](.github/workflows/package-pins.yml) compares the Swift package pins in
`project.yml` with their upstream releases every Monday and keeps one issue listing the
updates, since Dependabot cannot read an XcodeGen project.

## Releases

Releases are built, signed and uploaded to App Store Connect by
[`release.yml`](.github/workflows/release.yml), on a GitHub-hosted macOS runner, from a
protected `v*` tag whose name matches `MARKETING_VERSION` and whose commit is on `main`.
A dispatch on `main` builds a TestFlight-only build of `main`. The build number is 4101
plus the commit count, and the workflow refuses a shallow clone, a mismatched tag and any
other branch before it reads a credential, then a build number App Store Connect already
has for that version (a tag of a commit a `main` dispatch already uploaded) before it
builds anything.

No signing key or store credential is stored in this repository or in GitHub. The
workflow's `release` environment borrows them from Distronode's Google Cloud for the
length of one run, through workload identity pinned to this repository, that environment
and those refs. Signing is Xcode's automatic signing with an App Store Connect API key.
Every valid build goes to TestFlight's internal testers. Submission for App Review is a
separate step ([`submit.yml`](.github/workflows/submit.yml), or the `submit` job of a
dispatch on a tag) and runs only with the maintainers' explicit approval.

A dispatch with `build_only` archives and signs on the runner and stops there: nothing is
uploaded or submitted, and the run's summary shows the signature it verified.

What's New is the version's `CHANGELOG.md` section for English and
`release-notes/<locale>/<version>.txt` (for example `release-notes/fr-CA/2.1.txt`, plain text
exactly as the store shows it) for every other language, as on district-android. A
localization in a language with no notes stops the submission; English is never sent in its
place.

A language's store listing (description, keywords, promotional text, What's New, name and
subtitle) is added through the App Store Connect API by `scripts/asc_localization.py`, from
`store-listing/<locale>.json` and the version's `release-notes/<locale>/` file. Its
`--dry-run` reads App Store Connect and prints every write without sending one.

Each version gets its GitHub Release, the source of that App Store release, once App
Store Connect has it on sale: `submit.yml` checks after each submission and every six
hours, and `scripts/github-release.sh` publishes it with the version's `CHANGELOG.md`
section. It never publishes at submission: Releases here are immutable, so the tag could
never move again, even to fix a version Apple turned down.

The workflow calls `scripts/archive-imac.sh`, which refuses a dirty tree, deletes the
archive if the UI-test hooks are present in the release binary, and uploads the debug
symbols to Sentry. `scripts/archive-imac.test.sh`, `scripts/release-preflight.test.sh`,
`scripts/asc-key.test.sh`, `scripts/github-release.test.sh` and
`scripts/asc_release_test.py` test the release scripts against stubs on every pull
request.

Versions up to and including 1.2 were built on a maintainer's machine with the same
script, before this workflow existed.

Builds from a fork report no crashes: crash reporting (Sentry) starts only when a DSN is
supplied at build time, and `project.yml` ships it empty. Only the release workflow
supplies one.

### Signed release tags

From the first release made with it, a release tag is created by
[`release-tag.yml`](.github/workflows/release-tag.yml), run by hand from `main` once the version
bump is merged: it checks the version, signs an annotated `vX.Y.Z` tag with
[gitsign](https://github.com/sigstore/gitsign) (keyless Sigstore signing under the workflow's
GitHub OIDC identity, so no signing key exists and no secret is used), verifies it, pushes it,
and starts `release.yml` on it. Earlier tags are annotated but not signed. To verify a tag, with
gitsign installed:

```sh
git fetch --tags https://github.com/distronode-corporation/district-ios.git
gitsign verify-tag vX.Y.Z \
  --certificate-identity https://github.com/distronode-corporation/district-ios/.github/workflows/release-tag.yml@refs/heads/main \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com
```

It succeeds only for a tag that this repository's release tag workflow signed on `main`, with
the transparency log entry embedded in the signature. GitHub shows such a tag as unverified
(`bad_cert`), because it does not check Sigstore certificates; `gitsign verify-tag` is the
check.

### Repeating a build

Two builds of the same commit, with the same tools, are byte for byte the same. CI's
`repeatable` job proves it on every push to `main`, and you can repeat it on a Mac with
Xcode 26.3 and XcodeGen 2.46.0:

```sh
git checkout main
xcodegen generate --spec project.yml
xcodebuild -resolvePackageDependencies -project DistrictAI.xcodeproj \
  -scheme DistrictAI -clonedSourcePackagesDirPath SourcePackages
ci/repeatable-build.sh DistrictAI 'generic/platform=iOS' Release-iphoneos/DistrictAI.app
```

It builds the app unsigned, in Release, twice from clean, compares every file in the two
bundles and prints `PASS` or the files that differ. Nothing is left out of the comparison.
Releases up to 3.4.0 predate it and differ in two files between builds (the Sentry framework
and the watch app's App Intents metadata); `[Unreleased]` in [CHANGELOG.md](CHANGELOG.md)
says why.
The script sets `SWIFT_DETERMINISTIC_HASHING=1`, which fixes the hash seed of the Swift
tools the build runs (its comments say why).

What this does not give you is a way to compare your build with the copy on your iPhone.
The App Store signs and encrypts each copy it delivers, so the installed app differs from
any build made from source, by Apple's design. The link between a release and its source
is the tag: each App Store version since `release.yml` existed is built by it from its
protected `v*` tag (versions up to 1.2 were built on a maintainer's machine, as above), and
its GitHub Release is that tag's source.

## Uninstall

Sign out first (Account, Sign out), with the device online, if you want the session ended on
the service as well: signing out revokes the app's refresh token. A revoke the service could
not be reached for is kept and sent on the app's next launch, so if you delete the app before
that, the session stays open on the service until it expires (or until a new install's first
launch revokes it, below). Then delete the app as any other: touch and
hold its icon on the Home Screen and choose Remove App, then Delete App. Its Apple Watch app
is removed with it.

iOS can keep an app's Keychain items after the app is deleted, so a session left there is
not used again: the first launch of a new install wipes any session it finds from an earlier
one and queues its revoke. Your District AI account and workspace are on the service and are
not touched; deleting the account is Account, Delete account, in the app.

## Contributing, security and conduct

- [CONTRIBUTING.md](CONTRIBUTING.md): the local gate, the rules CI enforces, and how
  pull requests are reviewed.
- [SECURITY.md](SECURITY.md): report vulnerabilities privately, not in an issue.
- [SECURITY-MODEL.md](SECURITY-MODEL.md): what the app protects, from whom, and the tests
  that hold each control.
- [ROADMAP.md](ROADMAP.md): the near-term plan.
- [GOVERNANCE.md](https://github.com/distronode-corporation/.github/blob/main/GOVERNANCE.md):
  how the project is run, its roles, and how it continues, for every Distronode repository.
- [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).
- [SUPPORT](.github/SUPPORT.md): where questions, bugs and account problems go.
- [CHANGELOG.md](CHANGELOG.md).

Questions about a District AI account, number or bill go to
[District AI support](https://www.distronode.com/support).

## License and trademarks

Apache License 2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).

District AI, Distronode and the District AI and Distronode logos and app icons are
trademarks of Distronode Corporation. They are not licensed under the Apache License 2.0:
a build you distribute must use its own name, icon and bundle identifier.

Apple, the Apple logo, iPhone and iPad are trademarks of Apple Inc., registered in the U.S. and
other countries. App Store is a service mark of Apple Inc.
