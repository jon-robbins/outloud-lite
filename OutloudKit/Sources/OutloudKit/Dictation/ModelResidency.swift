import Foundation

struct ModelResidency {
    private(set) var uses = 0
    private var lastUse: ContinuousClock.Instant?
    static let idleInterval: TimeInterval = 3600

    mutating func beginUse() { uses += 1 }

    mutating func endUse(at now: ContinuousClock.Instant) {
        guard uses > 0 else { return }
        uses -= 1
        if uses == 0 { lastUse = now }
    }

    func shouldUnload(at now: ContinuousClock.Instant) -> Bool {
        guard uses == 0, let lastUse else { return false }
        return lastUse.duration(to: now) >= .seconds(Self.idleInterval)
    }
}
