# Architecture

District AI for iOS is two halves with a hard line between them.

- **DistrictCore** is a Swift package that holds every decision that can be made
  without Apple's UI and device frameworks: the wire models, the API client, the
  repositories, authentication and the call state machines. It imports Foundation only,
  so it builds and tests on Linux as well as on a Mac. It lives in its own public
  repository, [district-core-swift](https://github.com/distronode-corporation/district-core-swift), and `project.yml` pins one tagged release of it
  (`exactVersion`).
- **`App/`** is the SwiftUI app. It holds the screens and the adapters for everything
  Darwin-only (Keychain, `ASWebAuthenticationSession`, CallKit, PushKit, LiveKit,
  Sentry), and it is deliberately thin.

The line is enforced, not agreed: district-core-swift's CI greps the package for an
import of UIKit, SwiftUI, Security, AuthenticationServices, CallKit, PushKit, LiveKit or
AppKit and fails on any hit. A capability the package needs from one of those frameworks
is a protocol declared in the package and implemented in `App/`.

### Upstream first

The core is changed in district-core-swift, never here. A change lands there with its
tests, is released as a new tag, and reaches this app as a pull request that moves
`exactVersion` in `project.yml` to that tag; the app's CI then builds and tests against
exactly that release. For developing both at once, `project.local-core.yml` generates
the project against a local clone at `../district-core-swift` (see CONTRIBUTING.md); no
workflow uses it, so nothing ships until the core change is released and pinned.

## DistrictCore

| Module | Holds | Depends on |
| --- | --- | --- |
| `DistrictModel` | `Codable` types for every response, the single normalised error type, push and app-link payloads | nothing |
| `DistrictAuthCore` | PKCE, token refresh coordination, sign-out, and the `TokenStore`, `RefreshClient` and `RevokeClient` seams | `DistrictModel`, swift-crypto |
| `DistrictNetwork` | the endpoint catalogue, path construction, error-envelope normalisation and the `HTTPTransport` seam | `DistrictModel` |
| `DistrictData` | repositories and paging over the API client | `DistrictModel`, `DistrictNetwork` |
| `DistrictCall` | the `CallEngine` seam and the outbound and inbound call state machines | `DistrictModel` |

Dependencies point one way, towards `DistrictModel`. `DistrictCall` deliberately does
not depend on `DistrictNetwork`: its state machines never make a request. They emit
commands (join or leave the room, mute, ask the service to answer or hang up, tell
CallKit the call ended) and their owner in the app performs them, so a machine can be
driven in a test by a list of events with no clock, no network and no media server.

The package has one external dependency, apple/swift-crypto, for SHA-256 (CryptoKit is
Darwin-only), pinned `exact:` in its Package.swift. swift-crypto takes swift-asn1 by
range, so `project.yml` also lists swift-asn1 with `exactVersion`, linked by nothing,
to keep the app's resolution fixed; CI checks that every pin resolved as declared.

The seams and their app-side implementations:

| Protocol (package) | Implementation (`App/`) |
| --- | --- |
| `HTTPTransport` | `URLSessionHTTPTransport` |
| `TokenStore` | `KeychainTokenStore` |
| `CallEngine` | `LiveKitCallEngine` |
| `PushTokenMemory` | `UserDefaultsPushTokenMemory` |

## The app

`AppContainer` is the object graph, wired by hand and built once. `RootView` chooses
between the sign-in screen and the signed-in shell from the session's state; signing in
is not a navigation destination, so there is no back stack that could lead into the app
after sign-out.
`SessionModel` owns the account, and `WorkspaceSessionModel` the selected workspace and
the operator's role in it. Screens live under `App/Sources/Features/<Name>/`.

### Navigation

- **`Route`** enumerates every screen that can be pushed. Each workspace-scoped case
  carries its `workspaceId`, and its role where the screen has something to gate, so a
  restored stack or a deep link describes itself instead of reading whatever the
  session holds at render time.
- **`RouteDestinations`** is the one exhaustive `switch` from `Route` to a screen. It is
  registered once per navigation stack with `navigationDestination(for: Route.self)`;
  a new `Route` case does not compile until someone decides what it shows.
- **`RouteGate`** hides or disables what a role cannot use. It is a courtesy, not a
  security boundary: the service authorises every request. It fails closed: a role
  that could not be established is refused every gated action.
- **`AppLinkRouting`** and **`PushRouting`** turn universal links and notification taps
  into routes.

### One navigation state for both layouts

On compact width (iPhone, and narrow iPad multitasking) the shell is a tab bar of five
tabs (Overview, Inbox, Calls, Contacts, Account), each with its own stack, and the hub
sections (Billing, Desk, the dialler and the rest) are screens pushed onto the Overview
tab. On regular width the shell is a sidebar with every section as a row
(`RegularShellView`); list sections (Calls, Inbox, Contacts and others) get three
columns, the sidebar, the list and the selected row's detail.

A rotation, a Split View resize or a Stage Manager drag can switch between the two at
any moment, and the controls of a live call or meeting are themselves a pushed screen.
So neither layout owns navigation state. `ShellPaths`, held once above both, stores one
`[Route]` stack per `SidebarItem`, the current selection and the hub open on the
Overview tab, and projects that one value into each layout (`compactPath(for:)`,
`regularPath(for:)`). A size-class change changes which view reads the state, never the
state itself, so nothing is translated and nothing can be dropped.

`ShellPaths` also records which workspace its stacks belong to. Switching workspace
clears every stack through the one method that changes it, so no screen from the
previous workspace survives under the new workspace's name.

## Calls

A phone call has three layers:

1. **State machines** in `DistrictCall`: `SoftphoneSession` for outbound calls
   (idle, dialling, connecting, ringing, connected, ended) and `IncomingCallController`
   for inbound ones (idle, ringing, answering, in call, ended). They consume
   `CallEngineEvent`s and emit commands. This is where every decision lives, and it is
   tested on Linux.
2. **Media**: `LiveKitCallEngine` is the only file that talks to the LiveKit SDK. It
   forwards commands and maps SDK callbacks to events, and decides nothing. One engine
   (one LiveKit room) exists per call.
3. **The system**: `CallKitBridge` owns the app's single `CXProvider`. Requests that
   start on surfaces the app does not draw (the lock screen, a headset button, a car)
   arrive as `CallKitRequest`s and drive the same state machines as the in-app buttons.

`CallStack` assembles these with the right lifetimes: one provider for the life of the
app, one engine per call, and one `AudioSessionCoordinator` shared by CallKit and the
engine, so the object CallKit activates is the one the speaker toggle writes to.

Outbound: the dialler asks the service to place the call, receives a room credential,
and joins the room; the phase stays `ringing` until the callee answers. Inbound: a VoIP
push arrives through PushKit (`VoIPPushHandler`) and a call is reported to CallKit
before the payload is interpreted, because iOS requires every VoIP push to report one;
any outcome other than ringing is expressed by ending that call. Answering fetches the
credential and joins the room. Declining (the app's button, or the system's end action
while the call rings) tells the service once, so the agent can take a message as soon as
everyone it rang has declined; a ring that times out or that the app withdraws because
nobody is signed in sends nothing.

Meeting rooms also use LiveKit but not CallKit. They share the device's one audio session
and microphone with calls, and `CallStack` is where each side can see the other.

## The Apple Watch app and the notification extension

Both are embedded in the iOS app and built from `project.yml`; neither holds the session.

- **The watch app** (`Watch/`, watchOS 10 or later, with its complications in
  `Complications/`) makes no request of its own. The iPhone sends it a snapshot over
  WatchConnectivity, and every watch action (a reply, mark read, availability, a call's
  live transcript, a whisper to the agent, a call card) is a message the iPhone answers
  through its own repositories (`WatchBridgeService`, `WatchLiveRelay`). The message
  types live in `App/WatchBridge/`, compiled into both apps. The unread complication is
  opt-in, a count only, and kept fresh by a watch background refresh that asks the
  iPhone for a new snapshot.
- **The notification service extension** (`NotificationService/`) puts the sender's name
  on a message alert. It reads one item, a scoped, read-only notify token the app mints
  after sign-in and keeps in a shared Keychain group (`App/NotifyShared/`), and asks one
  route who sent the message, within five seconds. It never refreshes anything, and on any
  failure the alert is shown as sent. The session stays in the app's private Keychain
  group, which the app's entitlement lists first and the extension is not entitled to.

## External interfaces

Everything the app and its extensions exchange with anything outside their own processes,
and where each is defined. `project.yml` declares every one the OS needs to know about.

- **The District AI HTTP API**: JSON over HTTPS to the service, at `https://www.distronode.com`,
  through DistrictCore's `ApiClient` (its ARCHITECTURE.md, "External interfaces", lists the
  endpoints and the live telemetry socket the app also opens).
- **Sign-in**: Sign in with Apple (`com.apple.developer.applesignin`), and the service's
  login page in the browser (OAuth 2.0 with PKCE), which returns on `districtai://auth`.
- **URL scheme `districtai`** (`CFBundleURLTypes`): `districtai://auth` and
  `districtai://handoff`, each spent only against the state the app has in flight.
- **Universal links and shared web credentials**: `applinks:www.distronode.com` and
  `webcredentials:www.distronode.com` (associated domains); a link to the web dashboard opens
  the matching screen, or the browser.
- **Push**: APNs alert notifications, some of them time-sensitive; background remote
  notifications (`remote-notification`); PushKit VoIP pushes that report an incoming call to
  CallKit (`voip`); and Live Activity pushes. The tokens
  are registered with the service (`PushRegistrar`). The notification service extension
  (`NotificationService/`) adds the sender's name to a message notification.
- **Calls**: CallKit (`CallKitBridge`), the audio session in the background (`audio`), and
  LiveKit's WebRTC signalling and media to the room the API hands out. A live call shows as a
  Live Activity (`Widgets/`, `DistrictCallLiveActivity`).
- **Widgets and complications**: the Home Screen summary widget (`DistrictAIWidgets`), which
  reads only the snapshot the app writes to the `.widget` Keychain group and makes no network
  call; and the watch complications (`Complications/`), through the
  `group.com.distronode.district.watch` App Group.
- **The Apple Watch app** (`Watch/`): WatchConnectivity messages to and from the phone, whose
  types are in `App/WatchBridge/`, and the `com.distronode.district.call-back` Handoff
  activity ("Call back on iPhone"), which carries a call id, never a number.
- **Recents** (`ListenInRecents`): a listen-in the user taps in the system's call history
  comes back as an `INStartCallIntent` user activity carrying only its handle.
- **App Intents** (`DistrictIntents.swift`): Siri and Shortcuts actions, such as setting
  availability and reading the latest message.
- **Crash reports**: Sentry, only in a build that carries a DSN (`DistrictSentry`).
- **On the device**: the session in the Keychain, the notify token in the shared `.notify`
  Keychain group (read by the notification service extension), and a few non-secret
  preferences in `UserDefaults`.

## The contract gate

district-core-swift's `contracts/mobile/` holds recorded API responses generated by the
service's own test suite, and the package's `ContractFixtureTests` decodes each fixture that has a model into it, re-encodes it and
requires the same keys at every level, which catches both a field the service added
that the app does not model and a hand-written `Codable` that does not round-trip. It
also asserts the exact fixture count and an explicit list of fixtures with no model yet.
The app's own decoders stay lenient, so an installed app ignores a new field rather
than failing. The gate runs in district-core-swift, so every core release has passed it.

## Tests

| Suite | Runs | Covers |
| --- | --- | --- |
| DistrictCore (`swift test`, in district-core-swift) | Linux and macOS | the package, with 100% line-coverage floors per module |
| `DistrictAITests` | simulator | app-level wording and decisions the package cannot reach |
| `DistrictAIUITests` | simulator | CI runs the signed-out classes; the signed-in ones need a session supplied locally |
| `DistrictSmokeUITests` | simulator | an end-to-end pass that needs a demo account from the environment and skips without one |

The default home for a new test is the package, upstream. `App/Tests` exists for what cannot live
there, such as `SourceBanTests`, which keeps `UIScreen.main` out of `App/Sources`
entirely and `userInterfaceIdiom` out of every file there except
`Platform/SpeakerToggleRule.swift`: layout follows the available width, not the device
type.
