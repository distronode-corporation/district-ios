import DistrictAuthCore
import DistrictCall
import DistrictData
import DistrictModel

/// What the app asks once CallKit has the ring: is there a session, and who is calling.
///
/// ⛔ THE SESSION FIRST, AND ONCE. The name needs a bearer in any case, and a launch for a push
/// has no screen, so nothing else has asked by then (``IncomingCallSession/unknown``).
///
/// ⛔ HELD OPEN BY A BACKGROUND TASK UNTIL THE WHOLE LOOKUP HAS ENDED, cancelled or not. The
/// first question may refresh the session, and a refresh that is cut off costs the user the
/// session (``ReauthReason/interruptedRefresh``). Cancelling the lookup, which every ending
/// does, does not cancel the refresh, so the lease waits for it.
@MainActor
struct IncomingCallLookup {
    enum Answer {
        case noSession
        case caller(IncomingCallIdentity)
    }

    let calls: CallsRepository
    let accessToken: @Sendable () async -> AccessTokenOutcome
    let backgroundTasks: any BackgroundTaskScheduling

    /// - Parameter answered: not run when there is nothing to say, or after a cancel.
    func start(
        workspace: WorkspaceID,
        call: CallID,
        answered: @escaping @MainActor (Answer) -> Void
    ) -> Task<Void, Never> {
        let lease = BackgroundTaskLease.begin("district.call-lookup", on: backgroundTasks)
        return Task { @MainActor in
            let answer = await ask(workspace: workspace, call: call)
            lease.end()
            guard let answer, !Task.isCancelled else { return }
            answered(answer)
        }
    }

    private func ask(workspace: WorkspaceID, call: CallID) async -> Answer? {
        switch await accessToken() {
        case .reauthRequired(.noSession):
            return .noSession
        case .available:
            guard !Task.isCancelled else { return nil }
            return await IncomingCallIdentity.lookUp(calls, workspace: workspace, call: call).map(Answer.caller)
        // ⛔ "COULD NOT CHECK" IS NOT "NO SESSION": a locked Keychain or no network. The phone
        // keeps ringing, without a name.
        case .reauthRequired, .retryLater:
            return nil
        }
    }
}
