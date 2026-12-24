import DistrictModel
import Foundation

/// The rings ``IncomingCallModel`` has been handed and does not hold yet, each with the cancel that
/// came for it meanwhile.
///
/// ⛔ A CANCEL CAN COME BEFORE THERE IS A RING TO STOP. CallKit answers the report later, and the
/// ring is set in a task after that. Until then `IncomingCallState.callID` does not name the call, so
/// ``RingCancel/outcome(phase:ringingCallId:)`` finds nothing here, and a cancel that was not kept
/// would leave the phone ringing until the local bound (``IncomingCallModel/armRingTimeout(uuid:)``).
///
/// ⚠️ BY UUID, NOT BY CALL: one call can be pushed twice, and each push is a report of its own.
struct IncomingCallArrivals {
    private struct Arrival {
        let callId: String
        var cancel: RingCancel?
    }

    private var arrivals: [UUID: Arrival] = [:]

    /// That call's ring is on its way.
    mutating func expect(uuid: UUID, callId: String) {
        arrivals[uuid] = Arrival(callId: callId)
    }

    /// Keep the cancel for every ring of that call still on its way.
    mutating func keep(_ cancel: RingCancel) {
        for (uuid, arrival) in arrivals where arrival.callId == cancel.callId {
            arrivals[uuid]?.cancel = cancel
        }
    }

    /// The wait is over. Answers the cancel that came during it, if one did.
    mutating func settle(uuid: UUID) -> RingCancel? {
        arrivals.removeValue(forKey: uuid)?.cancel
    }
}
