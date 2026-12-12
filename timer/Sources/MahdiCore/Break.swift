import Foundation

/// Length of the break after a lap: one minute of rest per five minutes focused,
/// at least one minute and at most five. A full 25-minute lap earns 5 minutes;
/// a lap closed early at 7 minutes earns 1.
public func breakSeconds(focused: TimeInterval) -> TimeInterval {
    let minutes = (max(0, focused) / 300).rounded(.up)
    return min(5, max(1, minutes)) * 60
}
