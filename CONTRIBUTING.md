# Contributing to District AI for iOS

Thanks for helping. The [README](README.md) covers requirements, the layout and how to
build; [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) covers how the pieces fit together.
This file is the rules a change has to meet.

## The inner loop

Most of the app's logic lives in the DistrictCore package, in [district-core-swift](https://github.com/distronode-corporation/district-core-swift),
and its inner loop is `swift test` there: no simulator, no network and no account, on
macOS or Linux. Most logic belongs in the package precisely so that loop can test it.
In this repository the loop is the lint below plus `DistrictAITests` on a simulator.

## The whole local gate

This is what CI runs, in order:

```sh
swiftformat --lint .                          # SwiftFormat 0.63.0
swiftlint --strict                            # SwiftLint 0.65.1
python3 tools/l10n/frcheck.py all --termbase '' --tm '' .
python3 scripts/check-fr-signoff.py --self-test
xcodegen generate --spec project.yml
# then, on an iPhone and on an iPad simulator:
#   DistrictAITests, and DistrictAIUITests/UnauthenticatedTests + LargerTextTests
# (the README has the xcodebuild commands)
```

CI also checks that every `exactVersion` package in `project.yml` resolved at exactly
that version. It runs `gitleaks git .` (gitleaks 8.30.1) over the full history too, with
`.gitleaks.toml`; run it locally if you have it.

## Changing DistrictCore

DistrictCore is not edited here. It lives in
[district-core-swift](https://github.com/distronode-corporation/district-core-swift), and a change to
it goes **upstream first**: a pull request there, which runs the package's own gates
(its test floor, 100% line coverage, the Foundation-only import rule and the contract
fixtures), then a tagged release, then a pull request here that moves `exactVersion` in
`project.yml` to that tag. The app only ever builds a released core.

To work on both at once, clone district-core-swift beside this repository, so that
`../district-core-swift` is its root, and generate the project from the local-core spec:

```sh
git clone https://github.com/distronode-corporation/district-core-swift ../district-core-swift
xcodegen generate --spec project.local-core.yml   # DistrictCore from ../district-core-swift
xcodegen generate --spec project.yml              # back to the pinned release
```

`project.local-core.yml` is `project.yml` with the DistrictCore package swapped for that
path; with your clones elsewhere, symlink `../district-core-swift` to it. Nothing in CI
or a release uses it, so a pull request here passes only once the core change it needs
is released and pinned. It is a separate spec rather than a switch inside `project.yml`
because XcodeGen lets a spec override what it includes, never the other way round.

## Rules CI enforces

**Style.** SwiftFormat and SwiftLint, at the versions above, from the repository root.
Use exactly those versions: the two tools disagree by default about some constructs and
are configured to agree, and another version can put them back at odds. SwiftLint runs
with `--strict`, so a warning is a failure, and there is no baseline file.

**Tests.** A change in behaviour comes with a test that fails without it. Put the logic,
and its test, in DistrictCore whenever it can live there (see "Changing DistrictCore");
`App/Tests` (`DistrictAITests`) is for what the package cannot reach, such as wording and
decisions that depend on app-side types.

**DistrictCore stays Foundation-only.** Darwin-only frameworks (UIKit, SwiftUI, Security,
AuthenticationServices, CallKit, PushKit, LiveKit) are imported in `App/` only. When the
core needs one, it declares a protocol and the app implements it (see `HTTPTransport`,
`TokenStore` and `CallEngine`); district-core-swift's CI enforces its side.

**Layout follows width, not the device.** `UIScreen.main` is not used anywhere in
`App/Sources`, and `userInterfaceIdiom` is used only in
`App/Sources/Platform/SpeakerToggleRule.swift`. `App/Tests/SourceBanTests.swift` enforces
both. Use size classes and the space the view is given; an iPad in Split View or Stage
Manager is often compact.

**The project is `project.yml`.** Never commit a `.xcodeproj`; it is generated. Every
remote package in it is pinned `exactVersion`, including swift-asn1, which nothing links
and which is listed only so the graph under DistrictCore cannot float.

**Test bundles must discover their tests.** CI counts the tests each bundle ran and fails
below a floor set in `.github/workflows/ci.yml`: 2450 for `DistrictAITests` and 7 for the
signed-out UI tests. The first sits a little below the current count and is a ratchet: a
change that adds many tests may raise it, and a change that deletes tests on purpose
lowers it in the same commit and says why. A
new signed-out UI test class has to be added to the `-only-testing` list there, and its
cases to the expected count.

**Line coverage has a floor.** CI measures the line coverage of this repository's shipped
code (the app, its extensions, the watch app and its complication, from `DistrictAITests` and
`DistrictAIWatchTests`; no dependency package and no test bundle) with
`ci/coverage_floor.py`, and fails below the floor set in `.github/workflows/ci.yml`. It is a
ratchet: a change that adds coverage raises it, and it is never lowered to let a change pass.
The floor is 80 percent, and every change must keep the project at or above it. No source
file is excluded to reach it.

**Screens have snapshot tests** (`App/Tests/Snapshots`). Each one builds a real
`AppContainer` over `FixtureTransport`, which answers from the service's recorded contract
fixtures (read from the resolved district-core-swift checkout, so run with
`-clonedSourcePackagesDirPath SourcePackages` as CI does), and draws the screen in English and
French on a phone and an iPad. A test states the replies for any state the fixtures do not
record (empty, refused) and fails if the screen asks for a path nobody answered. The
reference images under `__Snapshots__` are recorded on CI, never on your Mac (rendering
differs between machines): a new or changed screen fails its first run, the `app` job
uploads the images it recorded as the `snapshots-iPhone` artifact, and you commit them from
there after looking at each one. A changed reference is reviewed as an image in the pull
request.

**UI tests find elements by accessibility identifier**, from `App/Shared`, never by
label: labels change with copy, and an unsigned CI build shows a different screen from a
signed-in one.

## Strings and French

The app's words live in the catalogs in `l10n/` (`ios.toml`, `infoplist.toml`,
`push.toml`), in English and Canadian French; `python3 scripts/gen-l10n.py` regenerates
the Swift and the string tables after an edit. CI runs `tools/l10n/frcheck.py all`, the
French rules (typography, terms, one French version of an English string across
catalogs), over every catalog; an error fails it, a warning does not.

The French is signed off per release. `i18n/fr-CA/signoff.json` names who signed it off,
the release and commit the catalogs were read at, and the SHA-256 of every catalog;
`python3 scripts/check-fr-signoff.py` fails, naming each catalog, when one differs, is
missing or is not listed. `release.yml` runs it on a tag, never on pull requests, because
catalogs change between releases. A release whose catalogs changed (French, or English the
French follows) needs the manager's review of the French and a new `signoff.json` before
it is tagged.

## Dependencies

Swift packages are pinned to an exact version (`exactVersion`) in `project.yml`, and CI fails
when the versions Xcode resolves differ from it. Dependabot cannot read an XcodeGen project,
so it proposes only GitHub Actions updates (weekly, once a release is 7 days old, and security
updates without that wait, once a fixed version exists); the weekly `package-pins.yml`
workflow keeps one issue listing every Swift package pin that is behind its newest release,
and each bump is its own pull request. `ci.yml` runs GitHub's dependency review on pull
requests. Choosing, pinning and tracking a dependency follows the organization's
[dependency policy](https://github.com/distronode-corporation/.github/blob/main/GOVERNANCE.md#dependencies).

## Pull requests

Pull requests run [`.github/workflows/ci.yml`](.github/workflows/ci.yml), and all of it
must be green. The workflow reads no secrets, so a pull request from a fork runs exactly
the same checks; GitHub asks a maintainer to approve the first run for a first-time
contributor.

Conventional Commits are not required. What is required is that the message says **why**:
the diff already says what. Name what was wrong and how you know.

For a visible change, attach before and after screenshots, iPhone and iPad where the
layout differs, using test data only.

Things CI cannot check (a real phone call, push delivery, a physical device) are fine to
leave untested; say so in the pull request.

## Releases

Contributors do not cut releases. A maintainer runs
[`release-tag.yml`](.github/workflows/release-tag.yml) from `main` with the version, which
creates and pushes a signed, protected `v*` tag matching `MARKETING_VERSION` in `project.yml`,
and [`release.yml`](.github/workflows/release.yml) then builds, signs and uploads it to
TestFlight; submission for App Review is a separate step
that runs only with the maintainers' explicit approval. No signing key or store
credential is stored in this repository or in GitHub. See the README's Releases section.

A change to `scripts/archive-imac.sh`, `scripts/release-preflight.sh`,
`scripts/asc-key.sh` or `scripts/asc_release.py` comes with its test in the matching
`*.test.sh` or `*_test.py`; the **release scripts** job runs them on every pull request.

## Reporting bugs and asking questions

Use the bug report form for a bug. Questions and ideas go to
[Discussions](https://github.com/distronode-corporation/district-ios/discussions), not
Issues. For anything security-relevant, do not open an issue; see
[SECURITY.md](SECURITY.md).

## Licence of contributions

By contributing you agree that your contribution is licensed under the Apache License 2.0, as
section 5 of [the licence](LICENSE) provides. There is no CLA.

Every commit carries a [Developer Certificate of Origin](https://developercertificate.org/)
sign-off: a `Signed-off-by:` line that matches the commit author's name and email exactly,
apart from letter case. A plain `git commit -s` writes one from your git `user.name` and
`user.email`, so it matches when those are the author's; when they differ, the `dco` check
fails. A commit someone else wrote needs their sign-off, not yours. It certifies that you wrote
the change, or otherwise have the right to submit it under the project's licence. The `dco`
check fails a pull request with a commit that lacks one; to fix your own commits, set
`user.name` and `user.email` to yours and run
`git commit --amend --no-edit --allow-empty -s --reset-author` for the last commit, when it is
the only one without a sign-off, or, when every commit on the branch is yours and none is a
merge, fix them all, where `<base>` is the base commit the failed check prints: run
`git fetch https://github.com/distronode-corporation/district-ios.git <base>` (with
`--unshallow` after `fetch` if your clone is shallow), then
`git rebase --reapply-cherry-picks --empty=keep --exec 'git commit --amend --no-edit --allow-empty -s --reset-author' <base>`
(it keeps a commit even when its patch is already upstream, resets the author of every commit
it replays, and drops merge commits with any change made inside one), then
`git push --force-with-lease`. Dependabot's commits in its own
pull requests are exempt, and so is a merge commit that only joins its parents, as GitHub's
"Update branch" makes. The organization's
[CONTRIBUTING.md](https://github.com/distronode-corporation/.github/blob/main/CONTRIBUTING.md#sign-off-developer-certificate-of-origin)
has the details.
