import Foundation
import Testing

@testable import OutloudKit

struct ModelResidencyTests {
    @Test func releasesOnlyAfterOneHourWithoutActiveUses() {
        let start = ContinuousClock.now
        var residency = ModelResidency()
        residency.beginUse()
        #expect(!residency.shouldUnload(at: start.advanced(by: .seconds(7200))))
        residency.endUse(at: start)
        #expect(!residency.shouldUnload(at: start.advanced(by: .seconds(3599))))
        #expect(residency.shouldUnload(at: start.advanced(by: .seconds(3600))))
        residency.beginUse()
        #expect(!residency.shouldUnload(at: start.advanced(by: .seconds(7200))))
        residency.endUse(at: start.advanced(by: .seconds(7200)))
        #expect(!residency.shouldUnload(at: start.advanced(by: .seconds(7201))))
    }

    @Test func duplicateEndDoesNotMoveTheDeadline() {
        let start = ContinuousClock.now
        var residency = ModelResidency()
        residency.beginUse()
        residency.endUse(at: start)
        residency.endUse(at: start.advanced(by: .seconds(3000)))
        #expect(residency.shouldUnload(at: start.advanced(by: .seconds(3600))))
    }
}
