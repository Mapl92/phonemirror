// SPDX-License-Identifier: GPL-3.0-or-later
import CoreGraphics
import MirrorCore
import Testing

@Suite struct ScreenEdgeTests {
    let display = CGRect(x: -1600, y: -200, width: 1600, height: 1200)
    let video = CGRect(x: -800, y: 120, width: 300, height: 600)

    @Test func onlyTheSelectedEdgeTriggersAwayFromCorners() {
        let screens = [display]
        #expect(ScreenEdge.right.accepts(CGPoint(x: -1, y: 400), on: display, screens: screens))
        #expect(ScreenEdge.left.accepts(CGPoint(x: -1600, y: 400), on: display, screens: screens))
        #expect(!ScreenEdge.left.accepts(CGPoint(x: -1, y: 400), on: display, screens: screens))
        #expect(!ScreenEdge.right.accepts(CGPoint(x: -3, y: 400), on: display, screens: screens))
        #expect(!ScreenEdge.left.accepts(CGPoint(x: -1600, y: -194), on: display, screens: screens))
        #expect(!ScreenEdge.right.accepts(CGPoint(x: -1, y: 994), on: display, screens: screens))
    }

    @Test func adjacentDisplayOnlyBlocksTheSharedPartOfAnEdge() {
        let screens = [display, CGRect(x: 0, y: 0, width: 1440, height: 900)]
        #expect(!ScreenEdge.right.accepts(CGPoint(x: -1, y: 400), on: display, screens: screens))
        #expect(ScreenEdge.right.accepts(CGPoint(x: -1, y: -100), on: display, screens: screens))
        #expect(!ScreenEdge.left.accepts(CGPoint(x: 0, y: 400), on: screens[1], screens: screens))
    }

    @Test func landingPreservesRelativeHeightAndReversesSides() {
        let right = ScreenEdge.right.landingPoint(from: CGPoint(x: -1, y: 100), on: display, in: video)
        let left = ScreenEdge.left.landingPoint(from: CGPoint(x: -1600, y: 100), on: display, in: video)
        #expect(right.y == video.minY + video.height / 4)
        #expect(left.y == right.y)
        #expect(right.x > video.minX && right.x < video.midX)
        #expect(left.x < video.maxX && left.x > video.midX)
        #expect(right.x - video.minX == video.maxX - left.x)
    }

    @Test func smallVideoKeepsBothLandingsInsideTheImage() {
        let tiny = CGRect(x: -20, y: 90, width: 10, height: 12)
        for y in [display.minY + 9, display.maxY - 9] {
            let right = ScreenEdge.right.landingPoint(from: CGPoint(x: -1, y: y), on: display, in: tiny)
            let left = ScreenEdge.left.landingPoint(from: CGPoint(x: -1600, y: y), on: display, in: tiny)
            #expect(right.y > tiny.minY && right.y < tiny.maxY)
            #expect(left.y == right.y)
            #expect(right.x > tiny.minX && left.x < tiny.maxX)
            #expect(right.x - tiny.minX == tiny.maxX - left.x)
        }
    }

    @Test func returnRequiresCrossingTheFacingSideAtVideoHeight() {
        let before = CGPoint(x: video.minX - 1, y: video.midY)
        let after = CGPoint(x: video.maxX + 1, y: video.midY)
        #expect(ScreenEdge.right.crossedBack(before, in: video, on: display))
        #expect(ScreenEdge.left.crossedBack(after, in: video, on: display))
        #expect(!ScreenEdge.right.crossedBack(after, in: video, on: display))
        #expect(!ScreenEdge.left.crossedBack(before, in: video, on: display))
        #expect(!ScreenEdge.right.crossedBack(CGPoint(x: video.midX, y: video.midY), in: video, on: display))
        #expect(!ScreenEdge.right.crossedBack(CGPoint(x: before.x, y: video.maxY + 1), in: video, on: display))
    }

    @Test func returnStillWorksWithTheWindowAgainstTheDisplayEdge() {
        let left = CGPoint(x: display.minX, y: display.midY)
        let right = CGPoint(x: display.maxX - 1, y: display.midY)
        #expect(ScreenEdge.right.crossedBack(left, in: display, on: display))
        #expect(ScreenEdge.left.crossedBack(right, in: display.offsetBy(dx: 30, dy: 0), on: display))
        #expect(!ScreenEdge.right.crossedBack(CGPoint(x: left.x + 5, y: left.y), in: display, on: display))
    }

    @Test func returningReleasesScrollAndHeldKeysOnce() throws {
        var encoder = InputActionEncoder(screen: .iPhone15)
        _ = encoder.actions(for: .key(usage: 0xE1, isDown: true))
        _ = encoder.actions(for: .key(usage: 0x04, isDown: true))
        _ = encoder.actions(for: .scroll(dx: 0, dy: 20, at: TouchPoint(x: 100, y: 200)))
        let end = try #require(encoder.scrollPosition)
        #expect(encoder.actions(for: .releaseInput) == [.touch(contact: false, end), .keys([])])
        #expect(encoder.actions(for: .releaseInput).isEmpty)
        #expect(encoder.actions(for: .key(usage: 0x04, isDown: true)) == [.keys([0x04])])
    }
}
