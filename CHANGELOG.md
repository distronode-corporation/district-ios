# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions
are the App Store version (`MARKETING_VERSION` in `project.yml`).

The public history starts at 1.2. Versions 1.0 (2026-09-23) and 1.1 (2026-09-25) were
built from history before publication, so they have no tags in this repository.

A version's `## [x.y]` section is its App Store What's New, word for word:
`scripts/asc_release.py whats-new` sends that section and nothing else, and refuses one over
4000 characters. Write it for App Store readers. Detail for this repository goes under
`[Unreleased]` until the version is released, then under `## <version> in detail` below the
version's section, which the lane never reads.

## [Unreleased]

What 3.4.0 and 3.4.1 ship, in detail, until 3.4.1 is on sale. The `[3.4.1]` and `[3.4.0]`
sections below are their English App Store What's New (the French is
`release-notes/fr-CA/<version>.txt`), which the release lane sends verbatim, so
these entries move to `## 3.4.1 in detail` and `## 3.4.0 in detail` sections under them after
the release, as the 2.2 and 3.0.0 to 3.3.0 entries have. The 3.4.1 entries are under
"Since 3.4.0", and changes on main after 3.4.1, for the next version, are under "Since 3.4.1"
at the end; they stay in `[Unreleased]` when the 3.4.x entries move.

### Known limits

- Dialler: a whole number typed without its trunk prefix may lose a leading digit when that
  digit equals the trunk prefix (Russia's `800 555 35 35` typed without its `8`). Only Belarus,
  the UK and Lithuania check a prefix against libphonenumber's number patterns; modelling every
  country's pattern is left out. The line under the field shows the whole number before Call.

### Added

- The setup wizard in the app (decided 2026-11-08: "Most in app, buying on web"), on
  DistrictCore 8.5.0's `SetupWizardRepository`. "Finish setting up" on the overview now opens
  the web's six steps in a sheet, in its order and with its words, and resumes on the first
  step still to do: find your business (a draft from the business's website, saved switched
  off, then the name, the place, the language and what the business does), your number (keep
  the one held), your receptionist (name, greeting and a voice from the service's own list),
  what callers should know (time zone, address, opening hours with up to four periods a day,
  services and common questions, each with "Use on calls"), how calls are answered, and the
  test call and forwarding check. Buying a number, a calendar's sign-in, the email sender name
  and reply-to, and the transfer number open the web's page in a sheet, and the wizard reads
  its state again when it closes. A person who is not the workspace's owner is told only the
  owner can do setup. Every write is a single flight, and step 1's choices are kept on the
  device until step 3 stores the language. English and draft French.
- Two-step verification settings (decided 2026-11-07 and 2026-11-08), on DistrictCore 8.5.0's
  `TwoStepSettingsRepository`. Account, Two-step verification opens a sheet that says whether
  it is on, since when and how many recovery codes are left. Turning it on or off starts with
  the same fresh re-authentication as account deletion, for the `2fa-change` action (a fresh
  sign-in at Google, Microsoft or Apple, or the password with the authenticator code when it is
  on; no passkeys). Turning it on then shows the new secret as a QR code and a copyable key
  (with a button that hands the `otpauth://` link to an authenticator app on this device),
  asks for the app's code, and shows the recovery codes once, with Copy all and a warning that
  they are not shown again. An account with no password turns it off after a provider sign-in,
  which the website cannot do. Every refusal has a sentence in both languages, the core's own
  for its `MFA_*`, `mfa_code_invalid`, `rate_limited` and `browser_session_required` codes; a
  confirm or a disable whose answer is lost says it cannot tell and reads the status again.
  Each call is single-flight. The secret and the codes are never logged, are copied to this
  device only and for two minutes, are covered while the app is not active (the app switcher's
  snapshot), and are dropped when the sheet closes.
- Integrations in Settings (parity Part 2 item 5), on DistrictCore 8.5.0's
  `SetupWizardRepository.connections`. A District Studio row after Knowledge, as on the web,
  opens the accounts the receptionist works through: Google Calendar and Microsoft Outlook
  Calendar with the web's four statuses (Connected, Reconnection needed, Access revoked, Not
  connected) and which one the receptionist books into, then links to the Desk and to the
  business-caller lookups under Skills. Connecting, reconnecting or disconnecting a calendar
  is the provider's consent screen, so the Integrations page opens in a sheet and the screen
  reads again when it closes. A viewer sees the statuses only. The sending domain and the
  media library have no mobile contract and are not here.
- Account deletion in the app (Guideline 5.1.1(v); decided 2026-11-07), on DistrictCore 8.4.2's
  `NativeReauthRepository`. Account, Delete account opens a sheet that says what is deleted
  (the profile, the settings and every workspace the person owns, whose subscriptions are
  cancelled at once) and what is kept (workspaces they belong to but do not own). A fresh
  re-authentication comes first: a fresh sign-in at Google, Microsoft or Apple in the sign-in
  window (`/auth/native/reauth`, PKCE and `state` as at sign-in, the installation id sent only
  as its SHA-256), or the password, with the authenticator code when two-step verification is
  on. The typed email address then deletes. Every refusal has a sentence saying what to do; a
  block the service answers (a subscription it could not cancel) is shown under "Your account
  was not deleted.". The final button is single-flight. After the deletion the app forgets the
  session, the push token, the workspace choice, the listen-in map and the offline copy, with
  no revoke or unregister call (the account is gone), and the sign-in screen says the account
  was deleted, and when vendor-held support data is still being erased. The row no longer
  opens the deletion page; its address stays as the store listings' data-deletion URL.
- District HQ by voice (decided 2026-11-07), on DistrictCore 8.4.1's voice routes and packets.
  Talk to HQ on the HQ screen mints a session only on the tap, shows the service's
  `processingRegion` before the microphone opens (Start or Cancel; Cancel discards the
  session), then joins the encrypted LiveKit room with the microphone only. `push` mode starts
  muted and opens while held; any other mode is an open microphone with a mute switch. The
  transcript shows final segments, HQ's proposals are cards with Confirm and Cancel, and each
  navigation reports the page and at most one record id. A District call that rings ends the
  session; starting one during a call or a meeting is refused with a sentence. The allowance
  answer shows the service's own text, and the text console keeps working. A voice settings
  screen reads and saves the voice, answer length, pace, language and microphone mode. The
  notice is the web's disclosure (Gemini Live and Deepgram, in the United States), with a line
  above it when the workspace's region is not where voice is processed. A session that never
  went live (a declined notice, a failed join) is discarded (`hq/voice-discard`); one the app
  ends (Stop, 30 minutes, a ring, a sign-out) is ended (`hq/voice-end`). Microphone changes
  are serialized, so a quick press and release never leaves it open. The microphone prompt
  names District HQ.
- A Home Screen widget (#112), small and medium, iOS 18 and later: the selected workspace's
  name, its unread messages (the icon badge's number) and its calls in the last 7 days. The app
  writes one snapshot, with no credential, contact, number or message text, to a Keychain item
  in a new access group (`com.distronode.district.widget`, third in the app's list and the
  widget's only group) from reads it already does; the widget makes no request and holds no
  session. Counts belong to a workspace id, so a switch drops the other workspace's counts; a
  count not read yet shows as a hyphen, and the call count turns into one 24 hours after it was
  read. Every sign-out path clears it. `WidgetSnapshotTests` (11). Not yet seen on a signed
  device: an unsigned build has no Keychain access.
- Offline, read-only (#111): the last successful answer of the workspace list, Overview, Inbox,
  Calls and Contacts is kept, and shown only when the service cannot be reached, never over an
  answer the service gave. A banner says when the copy was saved. An expired access token
  offline no longer reads as a sign-out: `api` takes a placeholder bearer that the caching
  transport never sends. The copies sit in Caches (never backed up), with file protection and
  hashed names, at most 7 days old and 2 MB each, keyed by language, and both sign-out paths
  clear them. `OfflineReadCacheTests` (16).

### Changed

- MARKETING_VERSION 3.4.0. DistrictCore `exactVersion` 8.5.0 (from 8.3.0, through 8.4.1 for
  HQ by voice and 8.4.2 for account deletion).
- Phone numbers: the four tabs are a segmented control only when their names fit at its font
  (#110), otherwise the menu already used at accessibility text sizes, so « Mes numéros » is
  never cut on an iPhone 16e in French. `ParityFixes3Tests`.

### Fixed

- District HQ by voice (#115): a session replaced by another workspace's HQ screen is ended,
  the app going to the background ends it (a meeting is not affected), `end()` works in any
  phase, and a Stop during a slow join leaves no room joined. `HQVoiceLifecycleTests` (6).
- Setup wizard (#127, fixes #121): step 4's Save and continue stays busy until the move ends,
  so a second tap cannot write the facts twice; step 1 never drops the 50th question (a full
  list refuses a new "what you do" with a sentence and sends nothing); back on step 1 after
  step 4, the saved address and time zone are kept; an existing "what you do" question keeps
  its switch.
- Lists and cards (#108): Contacts, Inbox and Calls no longer draw a line above the first row,
  and the Carrier, Persona and scheduling image cards no longer repeat their row's label as a
  title. `VisualWalk302Tests`.
- Phone numbers (#109): the carrier balance is French money in French (« 12,50 $ US »), a
  trunk's SIP host stays on one line (scaled, then truncated in the middle; VoiceOver reads it
  whole), and the contact block confirmation's identifier is Android's,
  `district-contact-block-confirm`. `ParityFixes2Tests`.
- District HQ by voice: signing out while Talk to HQ was still minting its session no longer
  leaves that session open for its 30 minutes (#116). The sign-out waits for the token and
  gives the session back (`hq/voice-discard`, falling back to `hq/voice-end`) while the
  credential is still alive, as DistrictCore's Rust core does, inside the same 3-second bound,
  so a stalled mint never holds the sign-out; a token that arrives later is still discarded.
- Inbox: a received attachment that is not an image (a PDF sent by MMS) no longer draws as a
  broken image (decided 2026-11-08). Each received attachment is fetched once without the bearer
  token, as DistrictCore requires for media URLs, and branched on the response's `Content-Type`:
  an image draws as before, anything else is a file tile (its type, as iOS names it, or
  "Attachment") that opens in Quick Look from a temporary copy, with Quick Look's share button.
  A fetch that fails (a carrier media URL that wants the carrier's own sign-in answers 401) says
  "This attachment can't be opened here". The copy is removed when the preview closes. App-only
  and interim: the timeline's `mediaUrls` still carries no type or name.

### Since 3.4.0

- Calls: a room join ends if a leave or an audio yield lands during one of its awaits; the
  joining phase is held across teardown (#134).
- Settings: a carrier credential is typed into a `SecureField` (#134).
- Live Activity: the excerpt clears when the transcript no longer has a line to show, and
  sign-out also takes down ended calls still on screen (#134).
- Setup: at 0 checks left, step 6 says « 0 vérification restante aujourd'hui. »;
  `setup.golive_attempts_left` is one plural entry and `setup.golive_attempts_left_one` is
  gone (#136, fixes #130).
- DistrictCore `exactVersion` 9.0.1 (from 8.5.0 in 3.4.0) (#140, #178). 9.0.0's sign-in fixes
  keep a session refresh from losing a newer login; a request that a newer login overtook
  answers `retryLater(.sessionReplaced)`, shown as `session.session_replaced`. 9.0.1 adds the
  `assurance_config_stale` error message and a stricter base64url decoder, and brings
  swift-crypto 5.1.2 through the core's exact pin; swift-asn1 stays 1.7.3.
- Apple Watch: a workspace list the iPhone cannot read keeps the Watch's last snapshot instead
  of sending "no workspace" (#158, fixes #152).
- Call detail: no Show transcript for a call the service reports has none
  (`hasTranscript: false`); a missing field keeps the button (#160, fixes #159).
- Notification service extension: its delivery bookkeeping moves to `App/NotifyShared` with
  `MessageAlertDeliveryTests`; behaviour is the same (#183).
- Release builds (#141, #150) are built with `Reproducible.xcconfig`, which turns off Objective-C selector
  stubs (`-fno-objc-msgsend-selector-stubs`) for every target, LiveKit's included. The
  signed release archive and CI's `repeatable` job pass the same file; the job builds twice
  unsigned and compares those builds, not the signed archive. With stubs, the linker ordered
  LiveKit's seven selector references differently from one link to the next.
- Sentry is linked as its dynamic XCFramework (`Sentry-Dynamic`, still prebuilt) instead of
  the static one, so two clean builds of the same commit are byte for byte identical; the
  static product's embedded framework held a stub linked in a random temporary directory.
  CI's `repeatable` job now blocks.
- Crash reporting runs on Sentry 9.36.1, from 9.30.1 in 3.4.0 (#184).

### Since 3.4.1

- DistrictCore `exactVersion` 9.2.2 (from 9.0.1). A sign-out after a refused token store write
  revokes the live session instead of the spent one on disk, and a login over such a session
  revokes it; the contract fixtures add the Claudia voice option; the server's error messages
  add six, five for hosted mail and one for a sending domain set up for hosted mail, in English
  and French; a path id that is exactly `.` or `..` is refused before any request is sent;
  swift-crypto 5.2.0 (from 5.1.2) comes through the core's exact pin. swift-asn1 stays 1.7.3, which 9.2.2's
  `Package.resolved` records too. After an account deletion the app now clears the session
  with the core's local-only `forgetDeletedAccount()`, which sends no revoke and leaves an
  earlier sign-out's pending revoke in place, instead of `forget()`.
  With 9.2.2, a token request or a login waits for a core sign-out that has started. If the
  app ends after that sign-out recorded its revoke, the next launch removes the old session
  from the device, keeps the recorded revoke, and retries it.
- Apple Watch: a canned reply no longer clears words typed in the reply box; an availability
  write still sending for one workspace no longer holds the switch of the next; Home lists only
  the live calls of the workspace it shows (fixes #194).
- Persona preview: the microphone permission is asked for before the preview call is set up. On a
  first preview, a slow answer to the prompt could let the assistant leave the call before the
  person joined, and it then answered without the business's hours and services. A preview closed
  while it is still starting now stays closed (#205).
- Tests: the Account screen and iPad Voice references are re-recorded with the current version
  and copy (fixes #191); the question editor and the phone's tab shell are drawn as images
  (#161).
- LiveKit `exactVersion` 2.21.0 (from 2.17.0), the same pin as district-macos (#179). It brings
  WebRTC 150.7871.10 and moves LiveKit's FFI binary to `livekit-ffi-xcframework` 0.13.4. The API
  this app calls is unchanged; the room now opens one peer connection by default (falling back
  to two), reconnects sooner after a network loss, and fixes data messages lost at join.
- Rooms and HQ by voice pass LiveKit's `encryptionOptions` instead of the deprecated
  `e2eeOptions` (#149), as district-macos does. Media is encrypted as before (the same shared
  key, AES-GCM); data-channel packets this app sends are now encrypted too, and it sends none.
  Packets and text streams that arrive unencrypted are still delivered.
- An incoming call reaches CallKit when it finds the app closed (#208). The push handler gets the
  call model at the app's start instead of from the first screen, which a launch in the
  background does not have, and reports the call before PushKit's callback returns. A ring the
  server stops is stopped on such a launch too, also when it is stopped before CallKit has
  answered the report. Not yet checked on an iPhone.
- A phone woken before its first unlock after a restart keeps its session, and the app reads it
  again after the unlock. A call rings before that unlock but cannot be connected yet. The
  Devices screen marks this phone by the id its session was signed in with.
  When a call starts a refresh of the session, the refresh is kept alive in the background until
  it has its answer, also when the caller hangs up first.
- Desk: a reply or a new ticket sent again after a failure keeps its idempotency key, so the
  service can recognise one whose answer was lost and not post or open it twice. Changed
  text gets a new key, as on district-macos, and so does a ticket written after the
  new-ticket form was closed.

## [3.4.1] - 2026-12-10

Small fixes for signing in, calls and the Apple Watch app.

- Signing in again while the app refreshes your session no longer loses the new sign-in. If a request was running at that moment, the app asks you to try again.
- A call's details no longer show a Show transcript button for a call that has no transcript.
- When your iPhone cannot read your workspaces, the Apple Watch app keeps showing what it last received instead of saying you have no workspace.
- In French, the last setup step says « 0 vérification restante » in the singular.
- Smaller fixes: leaving a meeting room while it is still connecting stops the join, a carrier credential is hidden as you type it, a call's Live Activity no longer shows an old transcript line, and signing out removes a finished call's Live Activity.

## [3.4.0] - 2026-11-15

Set up your workspace, talk to District HQ and protect your account, all in the app.

- Finish setting up now opens the setup steps in the app: find your business, choose your receptionist's name, greeting and voice, add what callers should know, and choose how calls are answered. Buying a number and connecting a calendar still happen on the web.
- Talk to HQ: speak to District HQ out loud from its screen. Before the microphone opens, the app tells you how and where your voice is processed. Set the voice, answer length, pace, language and microphone mode in Voice settings.
- Turn two-step verification on or off from Account, with an authenticator app and recovery codes.
- Delete your account from Account. The app first says what is deleted and what is kept, then you sign in again and type your email address to confirm.
- A new Home Screen widget shows your workspace, its unread messages and its calls in the last 7 days. It needs iOS 18 or later.
- When you are offline, Overview, Inbox, Calls, Contacts and your list of workspaces show what they last loaded, with a banner that says when it was saved. Changes need a connection.
- Integrations, under District Studio, shows the calendars your receptionist uses and whether each one is connected.
- A PDF or other file sent to you by text message now opens in a preview instead of showing as a broken image.
- In French, the Phone numbers tabs are no longer cut off on smaller iPhones, and the carrier balance is written as a French amount.
- Smaller fixes: no line above the first row of a list, cards no longer repeat their row's label, and a long SIP host name stays on one line.

## [3.3.0] - 2026-11-06

Watch your live calls as they happen, and step in when you need to.

- A new Live calls screen lists the calls your receptionist is taking right now. Listen in without the caller hearing you, send your receptionist a private note and see whether it was used, or take over the call yourself and hand it back when you are done.
- On your Apple Watch, a note you send during a live call now shows whether your receptionist used it.
- Reply to WhatsApp, Messenger and Instagram conversations on the channel the customer wrote on, so a WhatsApp customer is no longer answered by text message.
- Messenger and Instagram conversations now appear in your inbox. When the reply window has closed, the app says so and keeps your text until the customer writes again. A human agent reply shows its 7-day window.
- When a WhatsApp conversation's window has closed, send one of your approved templates instead.
- Assign a conversation to a teammate, see who each conversation is assigned to, and show only the ones assigned to you.
- The keypad has a country button in front of the number. Type the number the local way, and the line under it shows the country it rings and the full international number before you call. A number with the wrong number of digits for its country is explained once you stop typing.
- A number that belongs to no one country, such as a +1 800 toll-free number, now says so instead of naming a country.

## 3.3.0 in detail

What 3.3.0 shipped, for this repository. Not release notes: the lane reads only the
`[3.3.0]` section above.

### Added

- Dialler design A (3.3.0, picked 2026-11-03, #95): a flag and calling-code button in
  front of the number opens a searchable country list, the number is typed the local way and
  formats as it is typed, and a line before Call reads `Rings <country> · <international
  number>`. That E.164 number is what `calls/dial` is sent (it was the typed text). The home
  country is the one most of the workspace's numbers belong to, cached per workspace; a
  workspace with no numbers picks one or types `+`. `DialPlan`, `DialerCountryPicker`.
- Messenger and Instagram reply window (3.3.0, decided 2026-11-06: web parity), on
  DistrictCore 8.3.0's `InboxRepository.metaWindow`. A Messenger or Instagram reply reads Meta's
  window when its channel is selected and again after a send, with the WhatsApp window's
  guards (latest read only, a cancelled read dropped, an answer for another address dropped).
  Closed shows the website's warning and disables Send (the text is kept); a 409
  `messenger_window_closed` closes it at once. The 7-day human agent window shows the
  website's badge and offers no AI draft. Open and an unknown state block nothing, and no
  countdown is drawn. Two strings, the website's English and French.
- Live supervise (3.3.0, decided 2026-11-05), on DistrictCore 8.2.0's
  `SuperviseSession`, `CallsRepository.monitor`/`takeOver` and `WhisperReceipt`. A Live calls
  hub (Overview row, iPad sidebar) lists the call log's calls in progress and follows the
  workspace's `broadcast: true` telemetry (a call ending comes off at once); `calls/active` is
  not used. A call's screen offers Listen, a note to the receptionist with its receipt, Take
  over (confirmed in the website's words) and Hand back, beside the live transcript. Listen is
  a CallKit call through the app's one `CallStack` and `AudioSessionCoordinator`, so it shows on
  the lock screen and in Recents and a takeover continues it with the phone locked; the listen
  leg publishes no microphone, and the microphone is asked for before a takeover. A viewer
  listens only; a colleague's own softphone call (`receptionistOnCall == false`) offers Listen
  only, with the routes' `call_has_no_receptionist` as the fallback; an ended call's refusal
  (`call_ended`) is said in the core's words. Apple Watch: a note sent from the wrist shows its
  receipt (used, or not used and why), relayed by the phone on the next keepalive; no steering
  on a colleague's own call. The microphone permission text names taking over a call. New
  strings: the website's sentences and seven approved for the apps, plus four app-only drafts.

### Changed

- App parity with the web Inbox, on DistrictCore `exactVersion` 8.2.0 (district-core-swift#52).
  WhatsApp, Messenger and Instagram threads are answered on the channel the server's
  `replyOptions` name (first is the default, `[]` is no reply box, an unknown channel is
  skipped), so a WhatsApp-only customer is no longer answered by SMS; the SMS stopgap's 409
  (`sms_reply_not_customer_channel`) is said in English and French. Messenger and Instagram
  threads are listed, labelled and answered as text. The Inbox asks for `assignments=1`: an
  assignee badge on each row, an Assigned to me filter, and an assign sheet (members, no
  viewers; Unassigned) with the `assignee_is_viewer` and `assignee_not_member` refusals. A
  closed WhatsApp window replaces the reply box with the approved templates (variables,
  preview, `sendWhatsAppTemplate`), and an open one names its sender. The alert push register
  declares `metaChannels`. 24 new strings in English and French, the French reviewed
  (signed off 2026-11-05). The held-images sentences then replace the three "removed" ones with
  four new strings (`inbox.attachments_held_*`, `inbox.attachments_switch_to_sms`), the French
  reviewed too (signed off 2026-11-05).
  iPhone and iPad: Assign is a row's leading swipe action and a context-menu item. Apple Watch: unchanged code; it
  reads the phone's snapshot, whose `canReply` and wrist replies now follow `replyOptions`.
  The review's findings (all but item 9): an image that finishes uploading after a
  switch to a text-only channel, or is handed over after one, is held rather than lost, and Send
  and the channel picker wait for an upload; held images show in the reply box as dimmed chips
  marked Held, each with Remove (which updates the saved draft), and VoiceOver names the channel
  they are not sent on; a text-only send keeps them; the assign sheet cannot be closed mid-save
  and re-reads the current owner when it opens; overlapping WhatsApp window reads apply only the
  latest, and the read at the window's close re-arms while the answer is already past. Three new
  strings (`inbox.attachment_held`, `inbox.attachment_held_by_email`, `inbox.attachment_held_on`),
  the French reviewed (signed off 2026-11-06).
  A blank reply box deletes the saved draft only once the draft has been read, so removing an
  image or clearing the box after a failed read cannot delete a reply nobody has seen; a save
  that lands counts as read, since the server then holds only this composer's text. A draft
  restored after an image was attached merges its images with it (by URL) instead of replacing it,
  and an upload that lands once that merge filled the five is dropped with the five-image sentence.
- MARKETING_VERSION 3.3.0, Live supervise and Inbox parity (WhatsApp, Messenger and
  Instagram replies, assignment, the Messenger and Instagram reply window). The version pair is
  project-level, so every target carries the same value. DistrictCore is at `exactVersion`
  8.3.0. The build number is still set by `scripts/archive-imac.sh`.

### Fixed

- Live supervise: switching workspace from the picker now ends a live supervision. The switch
  reaches the shell as one workspace, then none while the new list loads, then the next, so the
  call stack compares with the last workspace that resolved (`CallStack.workspaceSelected`).
- Live calls: a re-read cancelled part way (the next event reschedules it) is a failure, so the
  list on screen is kept rather than replaced by the pages read so far, which could drop a live
  call on a later page. A read queued behind the cancelled one runs in a fresh task, so it
  lands instead of failing at once and leaving the list stale until the next event.
- Dialler: a pasted `+1 1 416 555 0199` no longer turns into a callable Canadian number. The
  field showed `(141) 655-50199`, and reading that again took its leading `1` as the trunk
  prefix, `416 555 0199` with Call on. What the field shows now always reads back to the same
  number; one that would not is shown as `+114165550199` (Seer on district-core-rust #63).
- Dialler: every country whose national prefix is `0` in libphonenumber drops its trunk `0`, 103
  countries where 45 were listed: `0412 123 4567` typed in Venezuela sent `+58 0412…` (also
  Ecuador, Uruguay and 55 more; Seer on district-core-rust #63). The list is the same in the
  iOS, Mac and Android apps and district-core-rust.
- Dialler: the web's other no-country +1 codes, 500, 600, 700, 710 and 900, get the same "does
  not belong to one country" line as the toll-free ones, as the web's area-code table has it;
  600 said "Rings Canada" and the others "Rings United States".
- Dialler: every trunk prefix follows libphonenumber-js 1.13.14. Belarus is `8` (it was `80`,
  which is still read, as is `0`), Turkmenistan `8` and the Marshall Islands `1` are added, and
  the prefixes libphonenumber also strips are read: Lithuania's old `8` (`8 612 34567` sent
  `+370 8612 34567`) and the UK's `180020`.
- Dialler: a +1 toll-free number (800, 833, 844, 855, 866, 877, 888) no longer says "Rings
  Canada" or "Rings United States" under the field. It says what the web dialler says, "Rings +1
  800 555 0100. This number does not belong to one country. Check it before you call." (and the
  web's French), new key `dialer_m.rings_no_country` (decided 2026-11-04). As on the
  web it is said from 8 digits with the `1` (Call still off, the number ungrouped until whole).
  The button keeps its +1 country. The dialler's 13 French strings are marked reviewed.
- Dialler: three cases Seer found in district-core-rust #63's port of `DialPlan`, which
  this copy had too (and district-macos, fixed the same way). `+7` then `812` typed one key at a
  time kept its 8: a `+` and a calling code with no digit after it now stay in the field, so
  the 8 is read after the code instead of as Russia's trunk prefix; a country picked over
  such a field clears it (`DialPlan.entryForPick`). A Russian number typed with its `7` and
  no `+` (`79161234567`) is too long rather than offered as an eleven-digit Kazakh number:
  every +7 number now needs exactly ten digits after the code. And `+911` is still refused
  but keeps its plus, so the next digit reaches India (`+91 1…`) instead of reading `91…` as
  a local number.
- Dialler: a number of the wrong length for its country is explained only once the operator
  stops (the field loses focus, Return, the new Done key above the number pad, or a refused
  Call), and the next keystroke clears it, as on the web (MR !102) and the Mac (district-macos#91). "That is
  too many digits for a phone number." no longer appears mid-typing, and `+4165550123` (eight
  digits after Switzerland's `+41`) now says why Call is off instead of saying nothing. It
  still cannot be called.

## [3.2.1] - 2026-10-27

Small fixes for calls and the Apple Watch app.

- A finished call's end time now shows in full in the Dynamic Island instead of being cut off.
- In French, a time such as 16 h 13 no longer breaks across two lines at larger text sizes.
- The Apple Watch app now shows live calls and unread messages in colour, so they stand out at a glance.

## 3.2.1 in detail

What 3.2.1 shipped, for this repository. Not release notes: the lane reads only the
`[3.2.1]` section above.

### Changed

- MARKETING_VERSION 3.2.1, the visual polish the 3.2.0 visual QA found. The version
  pair is project-level, so every target carries the same value. DistrictCore stays at
  `exactVersion` 8.1.0.

### Fixed

- The Dynamic Island's compact view shows a finished call's end time in full
  (#89). Only the running timer keeps the 44 pt cap; the end time drops its day period in
  compact ("12:53", « 13 h 19 ») and may shrink to 0.8. `CallActivityClock`.
- French times from the server no longer wrap between the hour and « h » (#89):
  `WireDate.unbroken` joins « 16 h 13 » with U+00A0. `WireDateTests`, `FrenchWireTextTests`.
- The watch has an AccentColor (#89), the dark `district` teal #67cded, so a live
  call, the unread count and dots, and the assistant's transcript lines are no longer grey.
- In French the Sign in with Apple button showed Apple's logo alone: its intrinsic
  width fits "Sign in with Apple" but not « Se connecter avec Apple », and the control drops
  its title when it does not fit. `SignInView` gives it a 240 pt minimum width (3.2.1
  visual QA).
- The hidden Apple Watch diagnostics sheet (Debug and TestFlight) has a Done button
  (`watch_diagnostics.done`, « OK ») and its empty line is no longer dimmed twice (#89).

### Release lane

- The signed-in smoke no longer writes the demo account's password into its logs. XCUITest's
  `typeText` records `Type '<text>' into "Password"` in the run log, the console log and the
  result bundle, secure field or not. `scripts/smoke-simulator.sh` now keeps the password out
  of every child process and puts it on the simulator's pasteboard (`simctl pbcopy`, from
  stdin); the suite pastes it from the field's edit menu and is told only that it is there
  (`DISTRICT_SMOKE_PASSWORD_ON_PASTEBOARD`). Both pasteboards are cleared on exit, and a guard
  searches the log, the result bundle and its exports for the password without printing it
  (a copy fails the run with exit 3, an unreadable bundle a green run with exit 4). The
  journey also turns down the "Save Password?" sheet that a fresh simulator raises after
  Enter platform, which had covered the page until "the consent screen never appeared".
  `scripts/smoke-simulator.test.sh` (40 cases) holds the channel and the guard. Its first
  simulator runs (iPhone 17 Pro and iPad Pro 13, erased) showed the paste never lands: the
  sign-in page runs in SafariViewService, whose paste does not read what `simctl pbcopy`
  writes. So, fixed here:
  - The password is typed by the script, not pasted. The
    suite focuses the field and logs the step `SMOKE-TYPE-PASSWORD-NOW`; the script sees it
    in xcodebuild's live output, raises the device's Simulator window and types the password
    and Return as System Events keystrokes, the password going to `osascript` by stdin.
    XCTest never sees the keystrokes. The Mac needs Accessibility and Automation granted
    once to whatever runs the script.
  - The secure field's value is no longer read (it hung for 30 s on the iPad). A password
    that never landed shows as the login page refusing the sign-in, or as the run still on
    the login page after 45 s, each with its own message.
  - The script waits for `simctl bootstatus -b`, clears the previous run's attachments, and
    no longer prints the all-clear after a failed attachment export (exit 4 on a green run).
  - Consent is found in either language (the page speaks the account's stored language), a
    page already past consent counts as success (a stray "Not Now" tap can press it), and the
    call log screen carries `district-call-log-root` in both layouts, since the iPad's split
    view has no tab and its tab identifier.
  - The release gate is an iPhone run (now the script's default device, iPhone 17 Pro); an
    iPad run is informational, since under XCUITest's load the iPad sign-in sheet paints blank
    while a manual iPad sign-in works (decided 2026-10-27).
  Proven on iPhone 17 Pro (erased, QA account): 1 test, 0 failures, the password in no log or
  bundle. The harness has 52 cases.

## [3.2.0] - 2026-10-25

More of District AI on your Apple Watch.

- Follow a call's live transcript on your Apple Watch while the assistant takes it, and guide the assistant: tell it you will call them back today, have it ask what the call is about, or dictate your own instruction.
- When a call ends, your watch shows a summary with the outcome and the action items. Call back on iPhone opens your iPhone's keypad with the number filled in.
- Add an optional complication that shows how many messages are unread. It is on no watch face until you add it, and it never shows who wrote.
- Decline a call on your iPhone or your Apple Watch, and once everyone it rang has declined, the assistant takes a message right away instead of letting it ring on.
- Message notifications now show who the message is from, when the contact has a name.
- Notifications about an urgent call, or from a contact you marked VIP, can arrive as Time Sensitive, so they reach you during a Focus.

## 3.2.0 in detail

What 3.2.0 shipped, for this repository. Not release notes: the lane reads only the
`[3.2.0]` section above.

### Added

- Message alerts name their sender, through a notification service extension
  (`DistrictAINotificationService`, `com.distronode.district.notificationservice`) that
  holds no session. The app mints a scoped, read-only notify token
  (`NotifyTokenRepository.mint()`) after sign-in and at launch when it is missing, expired
  or within 7 days of expiry, one mint at a time, and keeps it in a shared Keychain group
  (`NotifyTokenRenewal`); a sign-out clears it and drops a mint still on the wire. The
  extension reads it, asks `GET messages/{id}/sender` once through the core's
  `InboxRepository.messageSender` with that token as the bearer, over an ephemeral session
  that gives up at the 5-second budget, never refreshes anything, and shows the alert as
  sent on any failure. A 401 clears the stored token if it is still the one refused, so
  the next launch mints again. The app's session moves to an explicitly named private
  Keychain group listed first; `scripts/archive-imac.sh` refuses a signature whose first
  group is not it. `NotifyAlertNamingTests`, `NotifyTokenRenewalTests`; CI checks the
  extension is embedded with its manifest and both tables.
- On the Apple Watch, a Live row per call in progress, its transcript (final lines,
  the newest interim line lighter, memory only) and steering for anyone but a viewer: two
  third-person instructions and a dictated line, sent as a whisper. The phone relays over
  WatchConnectivity (`WatchLiveRelay`), by default a fresh snapshot per 5-second keepalive,
  ending on the call's end, an unsubscribe or 20 s of silence. No watch protocol bump: an
  older phone answers "update both apps" and the watch hides Live.
  `WatchLiveRelayTests`, `WatchLiveRequestTests`, `WatchLiveComposerTests`,
  `WatchLiveStoreTests`.
- A call card on the watch after a watched call ends, from Recent calls and from a
  tapped call notification: caller, outcome, summary and action items, asked again at 10,
  30 and 60 s while the summary is on its way. "Call back on iPhone" is a Handoff carrying
  the call id, never the number; the iPhone fills the dialler and never dials.
- An opt-in unread complication (`com.distronode.district.complication.unread`:
  circular, inline, corner), a count only and `.privacySensitive()`, on no face until
  added. While it is on a face the watch asks the phone for a fresh snapshot about every
  15 minutes (`WKApplicationRefreshBackgroundTask`, `WatchAppDelegate`).
  `UnreadComplicationTests`, `WatchBackgroundRefreshTests`.
- The Time Sensitive Notifications entitlement, for the server's "needs you" alerts
  (an urgent call or a VIP contact). The App ID needs the capability, and App Review notes
  must justify it.
- A hidden relay diagnostics screen (seven taps on Account's version line, Debug and
  TestFlight builds only) logging the watch relay's timings, with no content, for the
  device spike that confirms the relay mode.
- Steer after a decline. A person's decline (and only that: not a timeout, a
  withdrawal or a ring with nobody signed in) posts "You declined the call. Tell the
  assistant what to say?" (category `district.declined_steer`: the two canned lines and a
  text box), carrying the ring's own ids, so a tap opens the call. Each action goes through
  `NotificationActionHandler` (`DeclineSteerHandler`) to `CallsRepository.whisper` once,
  inside a background task, never retried; a failure posts "Not sent to the assistant" with
  the instruction carried back. `DeclineSteerTests`.
- App Intents on the iPhone and the watch, "Set my availability" (on or off) and "Read
  my latest message" (shown only, marks nothing read), with App Shortcuts phrases. The watch
  sets availability through its switch's own write and asks the phone for the latest message
  (`WatchAction.latestMessage`; no protocol bump, an older phone answers "update both apps").
  Strings in `l10n/appintents.toml` and `l10n/appshortcuts.toml`, written as the
  `AppIntents` and `AppShortcuts` tables into both apps. `IntentRunnerTests`,
  `WatchIntentRunnerTests`.
- On the watch, Double Tap (watchOS 11 and later) presses the Live screen's first
  canned line and the call card's Call back; the complications tell the Smart Stack when they
  matter (`TimelineEntryRelevance`: unread messages raise the unread one, an availability
  change raises the availability one for 30 minutes); and long looks for a message (the
  sender and the alert's text) and an incoming call (the call's card), with the phone's
  category actions. `ComplicationRelevanceTests`, `NotificationLongLookTests`.

### Changed

- MARKETING_VERSION 3.2.0, Apple Watch round 2. The version pair is project-level,
  so the iOS app, the watch app, its complications and the notification service extension
  carry the same value.
- DistrictCore `exactVersion` 8.0.0 (district-core-swift's 8.0.0 tag, #39), for the
  decline, whisper, notify-token and message-sender endpoints and
  `RingCancelReason.declined`.
- A person's decline is sent (`POST calls/{callId}/decline`), reversing "a decline
  sends nothing" (decided 2026-10-24): the ringing screen's
  Decline and the system's end action while it rings (lock screen, Apple Watch, headset,
  car) feed `.declinePressed`, whose `.requestDecline` command `IncomingCallDeclineSender`
  sends once, never retried, inside a background task. A ring ended because nobody is
  signed in feeds the core's `.withdrawnLocally` and sends nothing, like a timeout.
  `IncomingCallEnding` holds both choices; `IncomingCallDeclineTests` runs them through the
  real reducer.
- A ring the server ends with reason `declined` (every member rang declined) is
  recorded in CallKit's Recents as `.declinedElsewhere`, not as a missed call.
  `RingCancelTests`.
- The call's Live Activity (decided 2026-10-25): a new widget extension,
  `DistrictAIWidgets` (`com.distronode.district.widgets`), draws `DistrictCallActivityAttributes`
  on the Lock Screen, in the Dynamic Island and, with watchOS 11, in the Apple
  Watch Smart Stack (`.supplementalActivityFamilies([.small])`). The app starts it locally
  only, when a ring wakes it (after CallKit has the call) or when the open app sees a call in
  progress (the call screen, the watch relay's live list), never two for one call; updates it
  from the live transcript while awake (the latest final line, at most 120 characters); ends
  it when the call ends (gone four minutes later) and at sign-out at once. Each push token goes
  to the server once through DistrictCore's `CallsRepository.registerLiveActivity`
  (`pushType: .token`), so the server's `liveactivity` pushes update it while the app sleeps.
  iOS 18 and later only: the extension targets iOS 18 for the watch family, and iOS 17
  starts none (decided: "iOS 18+ only"). Push-to-start (decided: "Add push-to-start"): the device's
  push-to-start token goes to `POST live-activity/start-token` for the current workspace
  (`LiveActivityStartTokens`: after sign-in and at launch, on a new token, on a workspace
  switch, again after 7 days; never retried; cleared at sign-out), so a ring starts the
  activity with no app running; the app adopts what the server starts, registers its update
  token, and never keeps two for one call (the local ring start stays as the fallback). The
  start push's alert keys `live_activity.start.title` and `.body` are in `l10n/push.toml`. `NSSupportsLiveActivities` in the app; strings in `l10n/widgets.toml`.
  `CallLiveActivitiesTests`, `CallLiveActivityPushStartTests`, `LiveActivityStartTokensTests`.
- DistrictCore `exactVersion` 8.1.0 (district-core-swift's 8.1.0 tag, #42), for
  `CallsRepository.registerLiveActivity` and `registerLiveActivityStartToken`.
- Steering from the watch sends through the core's `CallsRepository.whisper`;
  `PendingCoreWhisper`, its failure sentence (`watch_bridge.whisper_unavailable`) and its
  code are gone, and `ContainerWatchLiveSources` takes the sender with no default.

## [3.1.0] - 2026-10-24

District AI comes to Apple Watch.

- A new Apple Watch app shows your recent calls and your inbox. Reply to a conversation with a quick reply or your own words, and mark it read.
- Turn your availability for calls on or off from your wrist, and add a complication to a watch face to see at a glance whether calls ring to you.
- Tapping a message notification on your watch opens that conversation.
- The Apple Watch app works with District AI on your iPhone, so keep your iPhone nearby. It needs watchOS 10 or later.
- Reply and Mark read on a message notification now work when the app is closed, from a locked iPhone or from your Apple Watch.
- District Desk is now simply the Desk.
- Text fields have a clearer edge, so an empty field is easy to see.
- District HQ's question box shows its own hint instead of repeating its label.
- A contact or conversation known only by its number shows a person icon instead of a stray symbol.
- Phone numbers no longer repeats its help text.
- In French, working hours show and accept times such as 9 h and 13 h 30.

## 3.1.0 in detail

What 3.1.0 shipped, for this repository. Not release notes: the lane reads only the
`[3.1.0]` section above.

### Added

- Apple Watch app: recent calls, inbox reply and mark read, and your availability for
  calls, with a watch-face complication. A companion app (watchOS 10 or later), embedded in
  the iPhone app: the watch holds no credential and makes no request of its own. The iPhone
  sends it a snapshot over WatchConnectivity (`updateApplicationContext`: workspace,
  availability, unread count, the last 10 calls and the top 10 conversations, already in the
  phone's language) on sign-in and sign-out, a workspace switch, an availability change, an
  inbox or call-log refresh, the app coming forward, and after every watch write. Reply, Mark
  read and the availability switch are messages to the iPhone with a reply (`sendMessage`,
  never `transferUserInfo`), made by `WatchBridgeService` through `NotificationActionHandler`
  (now also addressable by thread key) and `CallHandlingRepository`, inside a background
  task, answered only after the work. The watch shows the iPhone's own sentence on a failure,
  "iPhone not reachable" when it is, "Updated …" on a snapshot older than 15 minutes,
  "Sign in on your iPhone" when signed out, and "Update District AI on your iPhone" on a
  protocol mismatch. The complication (circular, rectangular, inline) shows availability
  only, with the workspace's name where it fits. A number with no contact shows its last four
  digits. English and Canadian French (`l10n/watch.toml`, 48 strings, and
  `l10n/watch-infoplist.toml` for both watch bundles' `InfoPlist.strings`, plus
  `watch_bridge.update_both_apps` in `l10n/ios.toml`). Tests: `WatchSnapshotTests`,
  `WatchSnapshotComposerTests`, `WatchBridgeServiceTests` (iPhone) and `WatchStoreTests`
  (watchOS, the new `DistrictAIWatch` scheme).
- A tapped message notification on the watch opens its thread (#80): the watch app's
  `WatchNotificationDelegate` routes the default action, and the phone resolves the
  message's thread key (`WatchAction.resolveMessage`). An older phone answers "update both
  apps" and the watch stays on the inbox.

### Changed

- MARKETING_VERSION 3.1.0, the Apple Watch companion release. The version pair is
  project-level, so the iOS app, the watch app and its complication carry the same value.
- DistrictCore `exactVersion` 7.1.0 (district-core-swift's 7.1.0 tag), for
  `SchedulingWallClock` (#72). Package.swift is unchanged between 7.0.3 and 7.1.0, so no
  other pin moves.
- The product is Desk in English and « Comptoir » in French on every surface (#69, #73):
  "District Desk" is gone from the title, eyebrow, Overview tile, viewer note and off card,
  and English sentences take the article ("The Desk is off"). `DeskNamingTests`.

### Fixed

- Text fields have a 3:1 edge (WCAG 1.4.11), as on the Mac (#71): `fieldEdge`, 6.07:1 dark
  and 7.41:1 light on the card, where `input` was 1.40:1 and 1.62:1. `DistrictContrastTests`.
- Working hours: a French time field reads « 9 h », « 9 h 30 », « 17 h » (#72), and stores
  what is typed as "HH:MM"; "25:00" and « 9 h 75 » are refused before a request.
  `SchedulingTimeFieldTests`.
- Phone numbers says each piece of its help once (#70); `marketplace.read_only` is removed.
  `MarketplaceCaptionTests`.
- The rectangular complication's headline with nothing to show yet is « Open on iPhone »
  (« Ouvrir sur l'iPhone », `watch.open_iphone_short`): the full sentence cannot fit its one
  line. The inline family and VoiceOver keep `watch.open_iphone`. `ComplicationView.headline(for:)`,
  `testTheRectangularHeadlineIsShortWhenThereIsNothingToShow`.
- Watch French, as chosen at review (2026-10-24): « Session fermée » (`watch.signed_out`),
  « … charger cette liste. » (`watch.could_not_load`), « Aucun canal de réponse pour cette
  conversation. » (`watch.cannot_reply`), « Date » (`watch.when`); `watch.inbox` keeps
  « Réception », the iPhone tab's word, now with its `fr_variant`. The French time error
  (`scheduling_write.time_format_error`) takes U+00A0 in « 9 h » and « 13 h 30 ».
- The watch's call detail keeps the system's side margin (`.scenePadding(.horizontal)`):
  its fields started about 5 px from the edge of a 46 mm screen, under the rounded corner,
  where the title and every list inset about 30 px (3.1.0 visual QA).
- Replying to or marking a message read from a notification while the app was
  closed was silently dropped. Reply and Mark read are background actions, and from a
  locked phone or an Apple Watch they launch the app with no screen: the action waited
  for a view and a loaded workspace that never came, and the system's completion handler
  was called before any work. A new `NotificationActionHandler`, owned by `AppContainer`,
  takes the workspace from the notification, refreshes the session through the one
  `TokenRefreshCoordinator`, sends or marks read inside a background task, and only then
  completes. The server decides permissions (no client-side role gate), and a failure posts
  a local notification: "Reply not sent" as before, or "Conversation not marked read"
  (« Conversation non marquée comme lue », `common.mark_read_failed`).
  `NotificationActionHandlerTests` (10) pin the cold path, a 403, background-task expiry
  and one request per tap.
- District HQ's question box no longer repeats "Ask", the label printed above it: it shows
  its own placeholder, "Type your question…" (« Posez votre question… »,
  `hq.prompt_placeholder`). "Ask" stays the field's title, so VoiceOver still names it.
  `HQComposerCopyTests` (2) holds both.
- A contact or conversation known only by phone number shows the person glyph in its
  avatar, as District AI for Mac does. The avatar took the first character of each word,
  so a number drew "+" and a nameless conversation a lone "·" (3.0.3 visual walk).
  `DistrictAvatar.initials(for:)` now takes only words that start with a letter and
  returns nil when none does; `DistrictAvatarTests` (3) pins it.

### Release lane

- The simulator smoke runs again (found at the 3.0.3 gate). `scripts/smoke-simulator.sh`
  built with `CODE_SIGNING_ALLOWED=NO`, so the app had no keychain, opened on "We could not
  read your saved session" and every run failed at "the login page never rendered". It now
  builds ad-hoc signed (`CODE_SIGN_IDENTITY=-`, no team) and uninstalls the app first, since
  a signed build keeps its session between runs. The journey closes the keyboard before
  tapping the password field and Enter platform (its accessory bar covered both), takes the
  consent screen directly when the browser still holds a website session, reads the plan
  card's name among the texts that share its identifier (the first match was "Plan"), and
  now also opens Calls and Inbox. `scripts/smoke-simulator.test.sh` (13 cases, in CI's
  release script tests) holds the signing, the uninstall and where the password goes.
  Proven on 3.0.3 (f65026f), iPhone 17 Pro, QA account, plan "Voice Pro": 1 test, 0 failures.

## [3.0.3] - 2026-10-22

A small update.

- In French, a workflow's Recent runs now say why a step could not notify your team, for example that no team member has the app on a device that can receive notifications.
- Rooms and Preview persona say in plain words when a session ends or cannot connect, instead of showing a technical message.
- Crash reporting is updated to the latest stable version.

## 3.0.3 in detail

What 3.0.3 shipped, for this repository. Not release notes: the lane reads only the
`[3.0.3]` section above.

### Changed

- DistrictCore `exactVersion` 7.0.3 (district-core-swift's 7.0.3 tag). Its catalogs
  carry the service's current error codes and vocabulary. What this app
  shows from them: five workflow action reason codes (`no-devices`, `no-message`,
  `push-lookup-failed`, `push-not-delivered`, `signing-unavailable`) now have a French
  label, so `WorkflowActionReason.label` on a French screen shows the reviewed sentence
  where it fell back to « Autre ». English is unchanged (the sentence as sent). The 44 new
  error codes (`knowledge_url_*`, `member_phone_*`, `transfer_*`, `workflow_*`) belong to
  routes this app does not call (URL import, member phone, number transfer, workflow
  editing), so no screen here changes for them. No app source change;
  `FrenchWireTextTests.testTheTeamPushReasonsHaveTheirOwnFrenchSentence` holds the labels.
- MARKETING_VERSION 3.0.3.
- Crash reporting runs on Sentry 9.30.1 (was 9.29.2).

### Fixed

- A room or a persona preview that ends on its own no longer shows LiveKit's own
  text (port of District AI for Mac #74). A meeting whose room was deleted read "You were
  disconnected from this room. (Room deleted)", and the preview "The preview ended without
  being stopped here. Room deleted": the SDK's English error description passed through as
  the reason, English on a French screen too. A failed join showed the SDK's message the
  same way. The banner and the preview now always say the catalog's sentence
  (`rooms.state_dropped`, `rooms.state_failed`, `settings.preview_dropped`), and
  `RoomEngine` logs the SDK's text (`Logger`, category `Rooms`), as the call screens have
  done since 3.0.2. The two catalog entries that carried the reason
  (`rooms.state_dropped_because`, `settings.preview_dropped_because`) are removed; no
  string is added or reworded. Tested in `RoomEndWordingTests` and
  `PersonaPreviewStateTests`.

## [3.0.2] - 2026-10-16

Fixes for answered calls, and clearer screens.

- Answering a call no longer waits for the speaker to start, which could stop the call from connecting.
- Coloured badges are easier to read, with more contrast between each label and its background.
- Section and field labels are in sentence case, without capitals or letter spacing.
- Sheets use the app's own background instead of grey, and text fields have a clear edge and no longer repeat their label inside the box.
- Empty Calls, Contacts and Inbox lists fill the screen.
- On iPad, a long workspace name shows on up to two lines in the sidebar.
- The Desk's status filters wrap onto a second line instead of being cut off at the edge of the screen.
- Bookings switches between its views with one segmented control instead of separate buttons.
- Working hours: the two edit buttons say what they do and no longer look like tabs.
- In French, a call length never breaks across two lines, the Inbox is titled Réception as on its tab, a number in use reads Actif, and a contact's research headings are in French.

## 3.0.2 in detail

What 3.0.2 shipped, for this repository. Not release notes: the lane reads only the
`[3.0.2]` section above.

### Changed

- DistrictCore 7.0.2 (district-core-swift 5d03f80, tag 7.0.2), pinned by its tag: the i18n
  contracts from the service (in French, the number status `in-use` reads « Actif »,
  the research keys `estimatedValue`, `person` and `callerIntel` take the portal's headings
  « Évaluation DGI », « Profil du contact » and « Renseignements sur l'appelant », the skip
  reasons `email-misconfigured` and `ses-missing` have labels, and the error
  `sending_domain_provider_changed` its sentence), and a French call length that never
  breaks (« 1 min 5 s », every space U+00A0). swift-asn1 stays 1.7.3. district-macos
  names the same release.

### Fixed

- An answered call joins before its speaker starts (port of district-macos #64). The
  softphone joined with LiveKit's auto-subscribe, so the server's first subscriber offer
  already carried the caller's and the agent's audio, and applying it starts the speaker
  (WebRTC's `AVAudioEngine` playout start, up to ten attempts 100 ms apart) on the worker
  thread before the answer the join waits for is sent. On the Mac that held the join past
  the SDK's 10 s primary-transport wait, "the call could not be connected" on 1 answered
  call in 5 (District AI for Mac 3.0.1 build 20062, 2026-10-16, 07:07:03Z); this engine
  joins the same way, and on iOS the speaker starts at that subscribe too, not at CallKit's
  activation. `LiveKitCallRoom.connect` now joins with `ConnectOptions(autoSubscribe: false,
  enableMicrophone: false)` and then subscribes every remote audio track already in the
  room; `RemoteAudioSubscriber` (a room delegate) subscribes each one published later. A
  slow speaker start now delays the first sound instead of failing the call. Opt-in join
  diagnostics: the launch argument `-diagnostics.webrtcLog YES` forwards the SDK's debug
  lines and WebRTC's native ones to the unified log (`io.livekit.sdk`); off by default.
  Tested by `LiveKitCallEngineJoinTests` (the join's options and the subscriber's selector).
- The Apple batch after 3.0.1 (the 3.0.1 visual QA's MEDIUM and LOW findings, the
  queued contrast and type items, and the French notes from the 3.0.1 round):
  - Every tinted badge clears WCAG AA. A badge's label (and an avatar's initials, and a
    desk chip's) is drawn in a chip ink, its tone moved a fifth of the way towards
    `foreground`, on the same 12% tint: the six pairs that sat between 3.91:1 and 4.44:1
    now measure 4.71:1 or better, and `DistrictContrastTests` asserts all fifty instead of
    pinning the gap. The destructive button's label and the selected Desk filter take the
    same ink.
  - Section and field labels (`DistrictEyebrow`) are sentence case in the system face,
    with no capitals and no letter spacing at any text size (AP-011; AP-002 had dropped
    them at accessibility sizes only).
  - Sheets sit on the Ledger ground rather than the system's grey (AP-020). Text fields
    take the site's field grammar, a `card` ground inside an `input` edge, instead of a
    grey `input` fill on which the dark placeholder was 4.34:1, and a field whose label is
    drawn above it no longer repeats that label as its placeholder (AP-021).
  - An empty Calls, Contacts or Inbox list fills the screen instead of drawing a grey band
    across it (AP-022). A workspace name that ends in a period no longer closes the
    Account sentence twice (AP-024). The Inbox title is « Réception » in French, as the
    tab bar and Apple Mail say it, and the iPad sidebar shows a long workspace name on up
    to two lines (AP-026) under a solid bar (AP-033). The Desk's status filters wrap onto
    a second line instead of scrolling off the iPad column (AP-027). Bookings switches
    views with the system's segmented control (AP-028).
  - Working hours: the two buttons say what they do (Edit working hours, Edit date
    overrides) in one style, so they no longer read as tabs.
  - French: a call length never wraps between its minutes and seconds (« 3 min 4 s »);
    the contact dossier heads the keys the vocabulary lists in the portal's words
    (« Enjeux CRM déduits », not « Core pain points »). A test holds every French ellipsis
    to U+2026 attached to its word (« Sonnerie… » already was).
- MARKETING_VERSION 3.0.2.

## [3.0.1] - 2026-10-15

Fixes for calls, notifications and labels.

- An incoming call now stops ringing as soon as it is answered on another device, the caller hangs up, or the ring times out, instead of ringing for up to 30 seconds. A call answered on another device is no longer listed as missed.
- Fixes a problem that could cut the sound of a call, or end it, just after it was answered.
- If you sign out and sign in to another account without closing the app, notifications now reach the new account.
- Statuses of calls, messages and numbers show their names, such as Completed, instead of their codes.
- Support requests show their status in your language.
- The reply box gives your reply the full width, with the photo, file and AI draft controls in one row. On a hardware keyboard, Command-Return sends and Return starts a new line.
- New colours from the District palette, and selected rows on iPad stay readable.
- At the largest text sizes, labels and numbers no longer break mid-word, and every screen fits its width. On iPad in portrait, a list now opens beside the item you select.
- The Analytics conversion funnel shows its bars in every language.

## 3.0.1 in detail

What 3.0.1 shipped, for this repository. Not release notes: the lane reads only the
`[3.0.1]` section above.

### Fixed

- An answered call joins before its microphone starts. The softphone joined with LiveKit's
  concurrent microphone mode (`ConnectOptions(enableMicrophone: true)`), which starts Core
  Audio on the SDK's one serial WebRTC queue while the join builds its peer connections on
  that same queue. A slow start (VoiceProcessingIO building its aggregate device, about 5 s
  on the first answer after a launch) held the join past its 10 s transport wait: the server
  saw the session start and never become active, and the call ended "the call could not be
  connected" (District AI for Mac 3.0.1, 2026-10-16, 05:46:05Z; this engine joins the same way). `LiveKitCallEngine.connect` now
  joins with nothing published (`LiveKitCallRoom`) and then calls `setMicrophone(enabled: true)`
  once; `CallJoinGate` still holds the reducers' unmute until that publish is done, so a call
  still has exactly one microphone track. A microphone that cannot start after the join no
  longer ends anything: the call stays connected and shows muted, and Unmute tries again.
  3.0.0 joined the same way. Tested at the engine seam (`CallRoom`,
  `LiveKitCallEngineJoinTests`).
- The end screen no longer shows LiveKit's own text. A caller hanging up read "Call ended ·
  Room deleted" (the SDK's English error description, passed through as the end reason), and
  a failed join could show the SDK's message the same way. `InCallCopy.word(for:)` now always
  says the catalog's sentence for both (`wordRemoteEnded`, `wordFailed`, English and French);
  the SDK's text goes to the log (`Logger`, category `Call`). No new strings.
- A ring stops on this device when it ends elsewhere. The server now sends a
  `call_ring_cancelled` APNs background push (on the alert token, never VoIP) whenever a ring
  ends: answered on any device, timed out, the caller hung up, or withdrawn. `AppDelegate`
  reads it before the registrar guard, so it works while the session is still being checked;
  `IncomingCallModel.ringCancelled(_:)` reports the
  CallKit call ended (`.answeredElsewhere` for answered, `.remoteEnded` for call_ended,
  `.unanswered` for timeout, withdrawn and any unknown reason) and dismisses the ringing
  screen; `DeliveredRingAlerts` removes the call's delivered `incoming_call` alert. The parse
  is DistrictCore 7.0.1's `RingCancel` (shared with the Mac); the CallKit half is the app's
  (`RingCancel+CallKit.swift`). Matched
  on `callId` only; a call this device answered or is answering is not touched, alert
  included. The completion handler is called once on every path, and every other background
  push still only refreshes the badge. The 30 s local ring timeout stays as the fallback.
- One microphone track per call. The engine joins with the microphone published
  concurrently (`ConnectOptions(enableMicrophone: true)`), LiveKit reports the room connected
  before it publishes that track, and both reducers answer `.connected` with an unmute, which
  in that gap published a second track (found on District AI for Mac 3.0.0 on 2026-10-15,
  the same engine and reducers). `setMuted(_:)` now asks DistrictCore 7.0.1's
  `CallJoinGate`: an unmute while the join is out is dropped, a mute waits for the join.
- A second account signed in on the same launch registers for push. The ask was once per
  launch (`hasAskedThisLaunch`), so after a sign-out (which deletes the installation's rows)
  the next account never called `registerForRemoteNotifications` and had no alert row.
  `forget()` now re-arms it on every transition into signed-out.
- Wire labels in English are the vocabulary's, not the raw value. `AppWire.label` returned
  the value as sent on an English screen (the Overview showed `completed` beside
  "Transferred"); English now takes DistrictCore 7.0.1's `WireLabel.knownLabel` ("Completed")
  and keeps a value the vocabulary does not list as sent, as District AI for Mac 3.0.1 does;
  French is unchanged (`WireLabel.label`, « Terminé », « Autre »).
- Support request statuses are labelled in English and fr-CA. `SupportView` and
  `SupportThreadView` showed the help desk's `statusName` as sent, English on French screens
  (and the live workflow is localised, so it can be any language). `SupportStatusLabel`
  maps the workflow's names (Received, Open, Waiting for support, Waiting for customer, In
  progress, Pending, Escalated, Resolved, Done, Closed, Canceled, Declined) to catalog
  labels (state reviewed, signed off for 3.0.1); any other name reads as its category's label (Open, In progress, Closed,
  Received) or "Status unknown". The close confirmation names the label too.
- The scheduling hub's footnote no longer says the sections are read-only: they write. It
  now reads "Anything these sections do not cover opens in a browser."
- The scheduling hand-off never mints an unbound code (S33). DistrictCore 7.0.1's
  `SchedulingHandoffFlow` no longer falls back to a mint without a nonce when leg 1 does not
  call back within 30 s (10 s before); it ends as `.noCallback`, and the hub shows
  `scheduling.hand_off_no_callback` ("Opening the page took too long. Try again.", the
  Mac's words) and takes the leg-1 sheet away so the notice is seen. The flow is the only
  minter and `ShellView.onOpenURL` routes `districtai://handoff` to it
  (`test_IOS_SCH_29`).
- Visual QA (3.0.1, from the iPhone and iPad capture walk and District AI for Mac #55):
  - Colour v3: `DistrictTheme` takes `tokens.css`'s accent, success, warning, destructive
    and info pairs in both themes (the logo's teal; text on the dark accent is `#0e1c1f`).
    `DistrictContrastTests`: the badge combinations below AA go from nineteen to six, the
    filled pairs measure 6.20:1 to 13.98:1.
  - Selected rows on iPad: the split view fills a selected row with the accent, on which the
    rows' own inks could not be read. `SelectionInk` reads `backgroundProminence` and, on a
    selected row, draws the name, the second line, the chips and the avatar in the accent's
    text colour (`districtForeground`, white on the light accent, `#0e1c1f` on the dark one),
    a chip as an outline. `SelectionInkTests` measures each against the accent.
  - The reply composer: the field takes the full width with no "Reply" eyebrow; under it one
    row of borderless icon controls (photo, a new file control through the Files picker,
    AI draft) and Send. Command-Return sends on a hardware keyboard; Return is a new line.
  - Numbers: the four pill buttons are a segmented `Picker` (a menu at accessibility text
    sizes). The menu is a `Menu` around an inline `Picker` with its own wrapping label: a
    `.menu` picker's button held « Mes numéros » to one line's height and cut it at AX5
    (after-shot run 38795483764).
  - AP-002: at an accessibility text size `DistrictEyebrow` drops its capitals and tracking,
    and the Overview and Analytics metric grids go to one column (`DistrictMetricRow`); the
    tracked capitals broke mid-word at AX5 ("TOTA / L CALL / S"). Normal sizes unchanged.
  - AP-004: the Analytics funnel's category axis is the bars' own labels
    (`AppWire.label(.funnelStage, _)`); it was the wire names, so French drew no bars under
    an English axis.
  - AP-005: a `DistrictBadge` wraps at an accessibility size; held to one line ("Managed by
    Distronode") it made Phone numbers wider than the iPhone.
  - AP-013: `DistrictAvatar`'s circle is a `@ScaledMetric` (36pt at the default size), so
    the initials no longer read "…" at AX5.
  - AP-014: on iPad in portrait a list section opens `.doubleColumn` (its list and the open
    row) instead of an empty "Select a call" with the list hidden; landscape is unchanged.
  - AP-019: when the Overview fails, its section rows stay under the error, gated by the
    workspace list's role.
- MARKETING_VERSION 3.0.1. DistrictCore `exactVersion` 7.0.1 (district-core-swift's 7.0.1
  tag, main d7bf46d).

### Release lane

- `asc_release.py submit` (the job of `scripts/release-submit.sh`) sets every
  localization's `supportUrl` and `marketingUrl` with its release notes, from `LISTING_URLS`
  by language (English as every version has carried them, fr-CA as
  `store-listing/fr-CA.json`), prints what was there before a change, and reads them back
  and compares before the build is attached; a language with no URLs stops the run before
  any write. A 409 already names `meta.associatedErrors`. The client refuses any path to the
  App Review detail, which holds the demo account's password, before a request is made.
- The release run creates its own Apple Development certificate (`scripts/asc_dev_cert.py
  create`, through App Store Connect, the id recorded before anything else) in a keychain
  of the run's own, so `xcodebuild archive` stops minting one per run, and revokes exactly
  that id in an `always()` step before the key is removed. Nothing lists certificates or
  matches one by name. `asc_dev_cert_test.py` runs in CI's release scripts job and the
  release job.

## [3.0.0] - 2026-10-15

District AI is now in Canadian French.

- Raise a ticket on a customer's behalf from District Desk: the New ticket button in the Desk toolbar opens the form.
- Knowledge: Read a text file fills a new document's title and text from a plain text file (.txt or .md, up to 1 MB). Nothing is added until you tap Add document.
- If the receptionist is interrupted mid-call, the live transcript says Reconnecting… instead of Call ended, and goes live again when the call resumes.

## 3.0.0 in detail

What 3.0.0 shipped, for this repository. Not release notes: the lane reads only the
`[3.0.0]` section above.

### Added

- New ticket on District Desk. A New ticket button in the Desk toolbar opens the form that
  raises a ticket on a customer's behalf (a walk-in, an email), as Android, Linux and
  Windows already offer. It is offered on the same rule as theirs: a role that may write,
  a desk that is on and a queue that loaded (`DeskModel.canStartTicket`). A failed submit
  is now said in the form rather than on the queue behind it.
- Read a text file into a knowledge document. Knowledge's add form has a Read a text file
  button that fills the title (when it is empty) and the text from a plain text file
  (.txt or .md) of up to 1 MB, as the Windows app does. Nothing is added until Add document.
  The same files are refused for the same reasons as on Windows: too large, empty, no
  text, or not plain text by its bytes (UTF-8, or UTF-16 with its mark, is read).

### Changed

- French: the call log's title is « Appels » (`calls.call_log`); « Journal des appels » was
  cut to « Journal des ap… » in the iPad split view's list column.
- `scripts/asc_localization.py` adds a language's App Store listing through the App Store
  Connect API (the version localization and the app info's name and subtitle), from
  `store-listing/<locale>.json` (fr-CA: the reviewed store copy, verbatim) and the
  version's What's New file. `--dry-run` prints every write and sends none; its tests run in
  CI's release scripts job.
- Canadian French ships in every build. project.yml takes App/Localization
  (fr-CA.lproj) into the app and project.fr.yml is gone; the release workflow sets
  `DISTRICT_FRENCH=YES`, so the archive guard requires fr-CA.lproj's two tables and refuses
  any other French .lproj, and CI's bundle check does the same. The app follows the
  device's language (any French is Canadian French).
- The account's stored language follows the app's: `LocaleSync` writes
  `{profile:{locale:"fr"|"en"}}` (POST /api/settings) on sign-in and when the resolved
  language changes. Every request already sends `Accept-Language` (`fr-CA` or `en`).
- The detail placeholder's symbol is hidden from VoiceOver.
- DistrictCore 7.0.0, the release: 7.0.0-beta.3 plus the reviewed v3.0 French in its catalogs
  (« Annulés », the member roles « Administrateur » and « Membre »). swift-asn1 stays 1.7.3.
- Two CalDAV sentences lose their em dash, the one deliberate change to English in 3.0's
  catalog work: "The server address must start with https://, because an app password sent
  over http:// travels in the clear." and "Finish in the browser, then come back: this page
  re-reads itself." The same change is in district-macos.
- Every sentence the `*Copy` enums say comes from one catalog, `l10n/ios.toml` (1,281
  entries), with English and room for Canadian French side by side. `scripts/gen-l10n.py`
  writes `App/Sources/L10n/Generated/Copy.swift` from it with the vendored tools in
  `tools/l10n/`, as extensions of the hand-written enums, so every call site reads as
  before; the enums keep only their logic, which builds its text from catalog entries. CI's
  `l10n` job fails on a stale generated file or a broken catalog rule, and
  `StoreCopyTests` scans the catalog as well as the sources. English is unchanged and
  nothing is French: `AppL10n` keeps the language English until a build ships French.
- The rest of the app's own words joined the catalog: the inline `Text`, `Button`, `Label`,
  alert and empty-state literals of the views (new `*Copy` namespaces in
  `App/Sources/L10n/CopyNamespaces.swift` for the screens that had none), sentences that
  were joined from two pieces as whole entries with placeholders, the English plural
  ternaries as catalog plurals, and the month abbreviations from the core's calendar
  words. Money stays exactly as English shows it today; in French it goes through the
  core's `L10nFormat`. Copy read from a stored `static let` is computed now, so it follows
  the language.
- French is ready to switch on and stays off. `project.fr.yml`, included only when
  `DISTRICT_FRENCH` is set for `xcodegen generate`, adds `App/Localization/fr-CA.lproj`;
  the push loc-keys (`Localizable.strings`, from `l10n/push.toml`) moved from the bundle
  root, where they would shadow every `.lproj`, into `en.lproj`, beside an
  `InfoPlist.strings` for the permission prompts (`l10n/infoplist.toml`, held equal to
  project.yml). `scripts/archive-imac.sh` deletes an archive that holds `fr-CA.lproj`
  while French is off, or any `fr.lproj`. The unit tests run pinned to English, the UI
  tests find the Overview and settings rows, the report's Done and the block
  confirmations by identifier, and `StoreCopyTests` scans the catalog's French too.
- DistrictCore 7.0.0-beta.3: the service's current contracts (French API errors,
  masculine desk statuses), the billing currency, and the portal's four booking webhook
  events. Billing amounts come from its `BillingMoneyFormat`: English exactly as before
  ("$249.00"), French naming the currency (« 249,00 $ CA », « 249,00 $ US »); the five
  billing sentences that placed a "$" around the amount no longer do. The webhook editor
  offers the four booking events, and a save keeps an event already subscribed that the
  form no longer offers. 7.0.0-beta.2: the scheduling formatters write French dates and times as the
  website does (« 12 sept. 2026, 15 h 04 », « 9 h 05 », « 1er août »), and a French range
  inside one year drops its first year; English is unchanged. 7.0.0-beta.1: the core's sentences come from its catalogs, every request
  sends `Accept-Language` (`en`), and errors are shown through `ApiError.localizedMessage`
  (the same sentence in English).
- The catalogs carry their reviewed Canadian French (fr-CA): 1,728 entries in
  `l10n/ios.toml`, `l10n/push.toml` and `l10n/infoplist.toml`, regenerated into `Copy.swift`
  and the `fr-CA.lproj` strings, so `FR_COMPLETE` is true. French stays switched off: the
  French tables still enter the app only through `project.fr.yml` (`DISTRICT_FRENCH`), and
  the release guard is unchanged.

## [2.2.1] - 2026-10-13

Fixes the plan name on the Billing page, which showed the plan's internal key (for example
"VoicePro") instead of its name.

## [2.2] - 2026-10-07

Live call transcripts come to iPhone and iPad, and your receptionist's settings now live
together under District Studio, as on the web.

- See a call's transcript live while the call is in progress, then the full transcript in
  the same place once it ends.
- In workspace settings, your receptionist's settings are grouped under District Studio, in
  the same order and with the same names as on the web: Persona, Voice, call handling,
  Skills and Knowledge. Messaging, Members and Scheduling follow under Workspace.
- Voice Studio is now called Voice, on its own screen and everywhere the app mentions it.
- Links to District Studio on distronode.com open the matching screen in the app. A screen
  your role cannot open shows workspace settings instead, and Studio pages the app does not
  have open in the browser.
- If your account has an authenticator app turned on, Sign in with Apple now asks for its
  code, as the website does. Enter the 6-digit code, or one of your recovery codes. A wrong
  code can be typed again, and if the step times out, start again with Sign in with Apple.

## 2.2 in detail

What 2.2 shipped, for this repository. Not release notes: the lane reads only the
`[2.2]` section above.

### Added

- A live transcript on a call in progress. A call's screen shows the conversation as it
  happens, line by line, while the call is in progress and the screen is in front, then the
  full transcript in the same place once the call ends. It is fed by the telemetry socket
  (`App/Sources/Platform/Live/`, the `URLSessionWebSocketTask` adapter ported from
  district-macos with a send added), which the phone opens only for that screen, asks for
  that call's transcript alone (`socket.mode` with `broadcast: false`), and closes when the
  screen goes or the app goes to the background. Lines missed while the server was
  restarting are named ("Earlier lines will appear in the full transcript after the call").
  A call the server has no live transcript for keeps the Show transcript button.
  ⚠️ When the assistant fails mid-call (`agent_error`) the pane says "Reconnecting…" rather
  than "Call ended", also when a snapshot says so (`endedReason`), and goes live again if a
  fresh assistant takes the call. A call the server answered `not_live` is subscribed again
  only when a load of the call row shows it in progress, at most once per 30 s, never on a
  timer; a load showing the call over ends the transcript and fetches the full one.

### Changed

- DistrictCore 6.0.0: 4.0.0 resolves District Studio links, 5.0.0 adds the live
  transcript's models, ops and reducer, and 6.0.0 adds `CodeExchangeResult.mfaRequired` and
  `POST /api/auth/native/mfa`, the authenticator code step after Sign in with Apple.
- Release notes per language: What's New for every App Store localization other than English
  comes from `release-notes/<locale>/<version>.txt`, as on district-android, and a
  localization with no notes in its language stops the submission rather than showing
  English.
- `release.yml` has a `build_only` dispatch input: it archives and signs on the runner and
  uploads nothing.

## [2.1] - 2026-10-05

Tagged and built for TestFlight (build 4130), never submitted to the App Store. Its changes
ship in 2.2, whose notes above include them.

## [2.0] - 2026-10-04

Voice Studio is the headline of 2.0.

### Added

- Voice Studio, in workspace settings: the same studio as on the web. Pick a starting
  point (Stable or Latest), then see the call's signal chain, Ear, Turn-taking, Brain and
  Voice (or one all-in-one realtime model), with each part's channel, where it is
  processed and how fast it was measured. Change any part, its voice, and its tuning
  under Advanced; the time to first word and where the call is processed update as you
  go, and say "at least" when part of the call has not been measured. Labels follow the
  language you use on the web, the time to first word of an unsaved change and the
  "Based on" line included.
- Changing the persona's language moves a voice chain of your own to models that speak
  it, the way the web does, and says what happened.

### Changed

- The agent persona keeps its name, greeting, personality, language and answer length.
  The engine, the voice and how fast the agent replies moved to Voice Studio.

### Removed

- Call recordings. No call or meeting is recorded in any region, so the Play recording
  control on a call is gone.
- Scheduling's Recordings section, the recording and meeting notes switches in its
  settings, and a booking's notes and transcript. Meetings are not recorded, so there was
  nothing for them to show. The settings tab is now "Booking assistant", as on the web.

## [1.3] - 2026-10-02

### Fixed

- Signing out while the app was refreshing your session could leave you signed in on
  the next launch. Signing out now always sticks.
- Reinstalling the app no longer resumes the account that was signed in before it was
  deleted.
- If the service refuses your session, the app now gets a fresh one on the next request
  instead of failing until it expires.
- Pulling to refresh the call log or contacts while more rows were loading could skip
  rows.
- A quick double tap on Create ticket in Desk could create two tickets.
- A quick second tap on the microphone or camera button in a meeting could be lost, and
  a change the device refuses now says so.
- Inbox drafts that fail to save, or fail to clear after sending, are now reported
  instead of failing silently.
- A recording that cannot be played now says so.

### Changed

- Scheduling shows the same messages as the website when something goes wrong, and
  offers Try again only where trying again can work. Its sheets now look alike.
- Rescheduling a booking lists the slots for the day shown, in your scheduling time
  zone, even when you are travelling.
- Scheduling screens open faster.
- Workspace roles read Administrator, Member and Viewer, and regions read US, Canada,
  Europe and APAC, everywhere in the app.
- Releases are built, signed and uploaded by this repository's public GitHub Actions
  workflow. No signing key or store credential is stored in the repository or in GitHub.

## [1.2] - 2026-09-26

### Changed

- Calls and meeting rooms run on LiveKit 2.17.0, which brings WebRTC 150.
- Crash reporting runs on Sentry 9.29.2.

### Removed

- Staff-only screens that were never available to customer accounts.

## [1.1] - 2026-09-25

### Added

- Native iPad support, as a universal app: a sidebar on regular width with three-column
  list sections (Calls, Inbox, Contacts, Desk, Support), the tab bar on compact width,
  and one navigation state shared by both, so a rotation, a Split View resize or a Stage
  Manager drag keeps the section, the open detail and a call in progress.
- Keyboard shortcuts on iPad: ⌘1 to ⌘5 switch sections, ⌘N starts a new item, ⌘F
  searches, ⌘R refreshes, and ⌘↩ sends an Inbox reply. Pointer hover and context menus
  on rows.
- Readable-width layouts for forms and detail screens on large displays; dialogs are
  anchored to the control that opened them.
- The meeting room's participant grid sizes its columns from the available width.

### Changed

- A call start that iOS refuses (another call in progress, or a provider that declines)
  now ends the attempt at once instead of after a ten-second wait.
- The speaker toggle is shown from the device family rather than inferred from the
  audio routes, so an iPhone whose default call route is the speaker still gets it.
- The meeting room's speaker state reflects the actual output on join.

## [1.0] - 2026-09-23

The first release on the App Store.

[Unreleased]: https://github.com/distronode-corporation/district-ios/compare/v3.4.0...HEAD
[3.4.0]: https://github.com/distronode-corporation/district-ios/compare/v3.3.0...v3.4.0
[3.3.0]: https://github.com/distronode-corporation/district-ios/compare/v3.2.1...v3.3.0
[3.2.1]: https://github.com/distronode-corporation/district-ios/compare/v3.2.0...v3.2.1
[3.2.0]: https://github.com/distronode-corporation/district-ios/compare/v3.1.0...v3.2.0
[3.1.0]: https://github.com/distronode-corporation/district-ios/compare/v3.0.3...v3.1.0
[3.0.3]: https://github.com/distronode-corporation/district-ios/compare/v3.0.2...v3.0.3
[3.0.2]: https://github.com/distronode-corporation/district-ios/compare/v3.0.1...v3.0.2
[3.0.1]: https://github.com/distronode-corporation/district-ios/compare/v3.0.0...v3.0.1
[3.0.0]: https://github.com/distronode-corporation/district-ios/compare/v2.2.1...v3.0.0
[2.2.1]: https://github.com/distronode-corporation/district-ios/releases/tag/v2.2.1
[2.2]: https://github.com/distronode-corporation/district-ios/releases/tag/v2.2
[2.1]: https://github.com/distronode-corporation/district-ios/compare/v2.0...v2.1
[2.0]: https://github.com/distronode-corporation/district-ios/releases/tag/v2.0
[1.3]: https://github.com/distronode-corporation/district-ios/releases/tag/v1.3
[1.2]: https://github.com/distronode-corporation/district-ios/releases/tag/v1.2
