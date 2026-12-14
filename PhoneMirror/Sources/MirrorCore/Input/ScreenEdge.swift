// SPDX-License-Identifier: GPL-3.0-or-later
import CoreGraphics

/// All rectangles are in AppKit screen coordinates, including on secondary displays.
public enum ScreenEdge: String, Sendable {
    case left, right

    /// Leave hot corners and the path to adjacent displays alone.
    public func accepts(_ point: CGPoint, on display: CGRect, screens: [CGRect]) -> Bool {
        guard display.contains(point), point.y >= display.minY + 8, point.y < display.maxY - 8 else {
            return false
        }
        let edge = self == .right ? display.maxX : display.minX
        guard abs(point.x - edge) <= 2 else { return false }
        let beyond = CGPoint(x: edge + (self == .right ? 0.5 : -0.5), y: point.y)
        return !screens.contains { $0.contains(beyond) }
    }

    /// Enter on the side facing the Mac, clear of the title bar and rounded corners.
    public func landingPoint(from point: CGPoint, on display: CGRect, in video: CGRect) -> CGPoint {
        let fraction = (point.y - display.minY) / display.height
        let inset = min(24, video.width / 2)
        let margin = min(56, video.height / 2)
        return CGPoint(
            x: self == .right ? video.minX + inset : video.maxX - inset,
            y: min(video.maxY - margin, max(video.minY + margin, video.minY + fraction * video.height))
        )
    }

    public func crossedBack(_ point: CGPoint, in video: CGRect, on display: CGRect) -> Bool {
        guard point.y >= video.minY, point.y <= video.maxY else { return false }
        // A window can be flush with or extend beyond the desktop. In that case the
        // pointer must be able to return without travelling past the last pixel.
        if self == .right { return point.x < max(video.minX, display.minX + 2) }
        return point.x > min(video.maxX, display.maxX - 2)
    }
}
