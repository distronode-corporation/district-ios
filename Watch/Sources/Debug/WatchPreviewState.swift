#if DEBUG

    import Foundation

    /// The preview seam's made-up state, armed from the launch arguments (see
    /// ``WatchPreviewSeam``). ⛔ COMPILED OUT OF RELEASE, like the screens.
    ///
    /// ⚠️ FOUNDATION ONLY, APART FROM THE SCREENS (`WatchPreviewSeam.swift`), so the watch tests
    /// can arm a store with each mode and read what it holds (#154).
    extension WatchPreviewSeam {
        /// The value after `name` in `arguments`, or nil when `name` is absent or last.
        static func argument(_ name: String, in arguments: [String] = ProcessInfo.processInfo.arguments) -> String? {
            guard let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
            return arguments[index + 1]
        }

        static var screen: String? {
            argument("-WatchPreviewScreen")
        }

        /// Arm the store with made-up state. False when no preview was asked for.
        ///
        /// ⚠️ `arguments` IS THE LAUNCH'S OWN, EXCEPT IN THE WATCH TESTS, which arm a store
        /// with each mode and read what it holds.
        @MainActor
        static func apply(
            to store: WatchStore,
            arguments: [String] = ProcessInfo.processInfo.arguments,
            now: Date = Date()
        ) -> Bool {
            guard let mode = argument("-WatchPreview", in: arguments) else { return false }
            let language = argument("-WatchPreviewLanguage", in: arguments) ?? "en"
            let stale = arguments.contains("-WatchPreviewStale")
            switch mode {
            case "signedOut":
                store.preview(.snapshot(.signedOut(at: now, language: language)))
            case "update":
                store.preview(.versionMismatch(WatchSnapshot.currentProtocolVersion + 1))
            default:
                let snapshot = demo(at: stale ? now.addingTimeInterval(-25 * 60) : now, language: language)
                var writes: [String: WatchWriteState] = [:]
                let key = WriteKey.reply(snapshot.conversations?.first?.id ?? "")
                switch argument("-WatchPreviewWrite", in: arguments) {
                case "unreachable":
                    writes[key] = .unreachable
                case "failed":
                    let french = language == "fr-CA"
                    writes[key] = .failed(
                        title: WatchCopy.replyNotSent,
                        reason: french
                            ? "Vous n'avez pas la permission de faire cela dans cet espace de travail."
                            : "You do not have permission to do that in this workspace."
                    )
                default:
                    break
                }
                store.preview(.snapshot(snapshot), writes: writes)
                previewLive(
                    store,
                    language: language,
                    receipt: argument("-WatchPreviewReceipt", in: arguments),
                    at: now
                )
            }
            return true
        }

        /// A call in progress with a few lines, and the card of the first call, made up.
        /// ⚠️ The live screen asks the (absent) phone on appear and says it is out of reach.
        @MainActor
        private static func previewLive(_ store: WatchStore, language: String, receipt: String?, at date: Date) {
            let french = language == "fr-CA"
            let call = WatchLiveCall(
                id: "c_live",
                workspaceId: "ws_demo",
                caller: "Marie Tremblay",
                startedAt: date.addingTimeInterval(-90),
                canWhisper: true
            )
            let lines = [
                WatchLiveLine(
                    id: "s1", epoch: 1, index: 0, speaker: "Ava", fromCaller: false,
                    text: french ? "Bonjour, Plomberie Desrosiers." : "Good afternoon, Desrosiers Plumbing."
                ),
                WatchLiveLine(
                    id: "s2", epoch: 1, index: 1, speaker: french ? "Appelant" : "Caller", fromCaller: true,
                    text: french ? "Mon chauffe-eau fuit." : "My water heater is leaking."
                ),
            ]
            let card = WatchCallCard(
                callId: "c1",
                workspaceId: "ws_demo",
                caller: "Marie Tremblay",
                outcome: french ? "Terminé" : "Completed",
                time: french ? "23 oct. 2026, 14 h 05" : "Oct 23, 2026 at 2:05 PM",
                summary: french
                    ? "Fuite de chauffe-eau. Souhaite une visite demain matin."
                    : "Leaking water heater. Wants a visit tomorrow morning.",
                summaryPending: false,
                summaryNote: nil,
                actionItems: [french ? "Confirmer la visite de demain" : "Confirm tomorrow's visit"],
                inProgress: false,
                canCallBack: true
            )
            var transcript = WatchLiveTranscript(call: call, lines: lines, phase: .live)
            transcript.receipt = previewReceipt(receipt, french: french)
            store.live.preview(
                calls: [call],
                transcript: transcript,
                cards: ["c1": .card(card, asking: false)]
            )
        }

        /// The receipt the phone would send, in its words (`SuperviseCopy.receipt`), made up.
        private static func previewReceipt(_ kind: String?, french: Bool) -> WatchWhisperReceipt? {
            switch kind {
            case "used":
                WatchWhisperReceipt(
                    applied: true,
                    headline: french
                        ? "Votre réceptionniste a utilisé votre consigne."
                        : "Your receptionist used your note.",
                    detail: french
                        ? "«\u{00A0}Nous pouvons passer demain à 9\u{00A0}h.\u{00A0}»"
                        : "“We can come by tomorrow at 9 a.m.”"
                )
            case "notUsed":
                WatchWhisperReceipt(
                    applied: false,
                    headline: french
                        ? "Votre réceptionniste n'a pas pu utiliser votre consigne."
                        : "Your receptionist could not use your note.",
                    detail: french
                        ? "L'appel est en cours de transfert."
                        : "The call is being transferred."
                )
            case "noAnswer":
                WatchWhisperReceipt(
                    applied: false,
                    headline: french
                        ? "Aucune réponse de votre réceptionniste au sujet de cette consigne."
                        : "No answer from your receptionist about this note.",
                    detail: nil
                )
            default:
                nil
            }
        }

        private static func demo(at date: Date, language: String) -> WatchSnapshot {
            let french = language == "fr-CA"
            let ago = { (minutes: Double) in date.addingTimeInterval(-minutes * 60) }
            let relative = { (minutes: Double) in
                let formatter = RelativeDateTimeFormatter()
                formatter.unitsStyle = .short
                formatter.locale = Locale(identifier: french ? "fr_CA" : "en_CA")
                return formatter.localizedString(for: ago(minutes), relativeTo: date)
            }
            return WatchSnapshot(
                protocolVersion: WatchSnapshot.currentProtocolVersion,
                generatedAt: date,
                language: language,
                signedIn: true,
                workspace: .init(id: "ws_demo", name: "Plomberie Desrosiers"),
                availability: .init(workspaceId: "ws_demo", available: true, canToggle: true, note: nil),
                unreadCount: 3,
                calls: [
                    .init(
                        id: "c1", caller: "Marie Tremblay", direction: french ? "Entrant" : "Inbound",
                        time: french ? "23 oct. 2026, 14 h 05" : "Oct 23, 2026 at 2:05 PM",
                        relativeTime: relative(12), occurredAt: ago(12),
                        outcome: french ? "Terminé" : "Completed",
                        duration: french ? "3\u{00A0}min\u{00A0}12\u{00A0}s" : "3m 12s"
                    ),
                    .init(
                        id: "c2", caller: "••• 0134", direction: french ? "Entrant" : "Inbound",
                        time: french ? "23 oct. 2026, 13 h 20" : "Oct 23, 2026 at 1:20 PM",
                        relativeTime: relative(57), occurredAt: ago(57),
                        outcome: french ? "Sans réponse" : "No answer", duration: nil
                    ),
                    .init(
                        id: "c3", caller: "Jean Lavoie", direction: french ? "Sortant" : "Outbound",
                        time: french ? "23 oct. 2026, 10 h 41" : "Oct 23, 2026 at 10:41 AM",
                        relativeTime: relative(216), occurredAt: ago(216),
                        outcome: french ? "Terminé · Transféré" : "Completed · Transferred",
                        duration: french ? "6\u{00A0}min\u{00A0}40\u{00A0}s" : "6m 40s"
                    ),
                ],
                conversations: [
                    .init(
                        id: "contact:c_1", workspaceId: "ws_demo", title: "Marie Tremblay",
                        preview: french ? "↓ Pouvez-vous passer demain matin?" : "↓ Can you come by tomorrow morning?",
                        unread: true, canReply: true
                    ),
                    .init(
                        id: "addr:14165550134", workspaceId: "ws_demo", title: "••• 0134",
                        preview: french ? "↓ Merci pour la soumission." : "↓ Thanks for the quote.",
                        unread: true, canReply: true
                    ),
                    .init(
                        id: "contact:c_3", workspaceId: "ws_demo", title: "Jean Lavoie",
                        preview: french ? "↑ C'est confirmé pour jeudi." : "↑ Confirmed for Thursday.",
                        unread: false, canReply: true
                    ),
                ]
            )
        }
    }

#endif
