//
//  BarWindowGeometry.swift
//  AskBar
//
//  Pure window-geometry math shared with the unit tests.
//

import Foundation

enum BarWindowGeometry {
    /// The Y origin to persist for the bar. AskBar anchors expansion to the
    /// top edge, so a window that is expanded when the app quits would restore
    /// too low on the next launch. Persist the collapsed-height origin anchored
    /// to the current top edge instead.
    static func persistedOriginY(currentMaxY: CGFloat, collapsedHeight: CGFloat) -> CGFloat {
        currentMaxY - collapsedHeight
    }
}
