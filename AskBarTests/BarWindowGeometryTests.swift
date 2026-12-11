import Testing
import Foundation
@testable import AskBar

@MainActor
struct BarWindowGeometryTests {
    @Test func persistedOriginAnchorsToTheTopEdge() {
        // Expanded frame at y=380 with height 480 → top=860. The collapsed
        // 60pt bar should restore at y=800, not y=380.
        #expect(BarWindowGeometry.persistedOriginY(currentMaxY: 860, collapsedHeight: 60) == 800)
    }

    @Test func collapsedFramePersistsItsOwnOrigin() {
        #expect(BarWindowGeometry.persistedOriginY(currentMaxY: 860, collapsedHeight: 60) == 800)
        #expect(BarWindowGeometry.persistedOriginY(currentMaxY: 60, collapsedHeight: 60) == 0)
    }
}
