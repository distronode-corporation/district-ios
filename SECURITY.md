# Security Policy

## Reporting a vulnerability

Please report privately, not in a public issue.

- **Preferred:** GitHub's private vulnerability reporting. Open the repository's
  **Security** tab and choose **Report a vulnerability**, or go straight to
  <https://github.com/distronode-corporation/district-ios/security/advisories/new>.
- **Fallback:** email **opensource@distronode.com** if you cannot use GitHub.

Include what you did, what happened, and what you expected, with the app version and the
device or simulator. A proof of concept is welcome but not required. Never include a
real token, session or anyone's personal data; if one is part of the problem, say where
it appeared, not what it was. Test only against accounts and workspaces that are yours.

Expect an acknowledgement within 2 working days, an assessment within 7 days, and for a
confirmed vulnerability a fix or a mitigation within 30 days of the report. There is no paid
bug bounty; what you get is credit in the changelog entry for the fix, if you want it.

## After you report

The steps are the organization's
[vulnerability response](https://github.com/distronode-corporation/.github/blob/main/GOVERNANCE.md#vulnerability-response):
acknowledgement within 2 working days; an assessment within 7 days, against this file and
[SECURITY-MODEL.md](SECURITY-MODEL.md) (whether it is in scope, how bad it is, which versions
it affects), with you kept informed in the private advisory or by email; for a confirmed
vulnerability, within 30 days of the report, a fix developed privately while the report is
undisclosed, with a test that fails without it, in a new App Store release, or, where the fix
needs longer, a mitigation made available without the vulnerability's details and a date for
the fix; once the fix is released, a GitHub security advisory and a CHANGELOG entry that
credit you, unless you ask to stay anonymous.

## Supported versions

Only the current App Store release is supported. Fixes ship in a new release rather than
being backported.

| Version | Supported |
| --- | --- |
| The latest 3.x App Store release | Yes |
| Anything older | No |

## What the app does to protect you

So a report can say which of these it breaks:

- **Sign-in** runs in `ASWebAuthenticationSession`, not an embedded web view, with PKCE
  (S256), or through Sign in with Apple.
- **Tokens** are stored only in the Keychain, as
  `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, so they are not restored to another
  device from a backup. One refresh coordinator exists per process, because the service
  treats a refresh token presented twice as stolen.
- **Role checks in the app are a courtesy.** Hiding a control a role cannot use is a
  user-experience decision; the service authorises every request. An app that offers a
  control is not a vulnerability; a service that accepts the request is.
- **Test hooks never ship.** The UI-test session hooks compile only in Debug, and the
  release script deletes the archive if their strings appear in the release binary.
- **No crash reporting unless configured.** Sentry starts only when a DSN is supplied at
  build time, and `project.yml` ships it empty.
- **No signing material in the repository or in GitHub.** Releases are built, signed and
  uploaded by `.github/workflows/release.yml` from a protected `v*` tag (or a dispatch on
  `main` for a TestFlight build). Its `release` environment borrows the App Store Connect
  key and the Sentry settings from Distronode's Google Cloud for the length of one run,
  through workload identity pinned to this repository, that environment and those refs.
  No pull request can run it. Submission for App Review runs only with the maintainers'
  explicit approval. Versions up to 1.2 were built on a maintainer's machine before this
  workflow existed.

## Scope

In scope, in rough order of damage:

- A token or session reaching a log, the pasteboard, a crash report, a notification, a
  file outside the Keychain, or any host other than the District AI service.
- A universal link, notification or VoIP push that makes the app act (place or answer a
  call, open the microphone or camera, send a message, change a setting) without the
  user doing it.
- One workspace's data shown under another workspace, or after sign-out.
- The microphone or camera staying live after the user ended a call or left a room.
- The UI-test hooks, or any other Debug-only path, reachable in a release build.
- The release workflows or their scripts (`scripts/archive-imac.sh`,
  `scripts/gsm-secret.sh`, `scripts/asc_release.py`) exposing a credential in a log, an
  artifact, a file or a process listing, or being reachable from a ref or event other
  than the ones described above.

Out of scope for this repository:

- The District AI service itself. Its vulnerabilities are still welcome at the address
  above, but its code is not here.
- Anything that needs a jailbroken device, or an attacker who already has the unlocked
  device.
- A control the app shows to a role that the service then refuses (see above).
