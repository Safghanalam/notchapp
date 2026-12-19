import CoreGraphics
import Foundation
import Testing
@testable import GlassNotchCore

@Suite("NotchGeometry")
struct NotchGeometryTests {
    @Test("Detects MacBook hardware notch and centers panel")
    func detectsPhysicalNotch() {
        let metrics = ScreenMetrics(
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            safeAreaTop: 32,
            auxiliaryTopLeftWidth: 660,
            auxiliaryTopRightWidth: 660
        )
        let geo = NotchGeometry(metrics: metrics)

        #expect(geo.hasPhysicalNotch)
        #expect(geo.notchWidth == 196) // 1512 - 1320 + 4
        #expect(geo.notchHeight == 32)
        #expect(geo.topOffset == 0)
        #expect(geo.closedWidth > geo.notchWidth)
        #expect(geo.expandedWidth >= NotchGeometry.defaultExpandedWidth)
        #expect(abs(geo.panelFrame.midX - 756) < 0.01)
        #expect(abs(geo.panelFrame.maxY - 982) < 0.01)
    }

    @Test("Falls back to floating pill on external display")
    func externalDisplayFallback() {
        let metrics = ScreenMetrics(
            frame: CGRect(x: 0, y: 0, width: 2560, height: 1440),
            safeAreaTop: 0,
            auxiliaryTopLeftWidth: nil,
            auxiliaryTopRightWidth: nil
        )
        let geo = NotchGeometry(metrics: metrics)

        #expect(!geo.hasPhysicalNotch)
        #expect(geo.topOffset == NotchGeometry.pillTopMargin)
        #expect(geo.closedHeight == NotchGeometry.pillFallbackHeight)
        #expect(geo.hitRectInPanel(isExpanded: true).width > geo.hitRectInPanel(isExpanded: false).width)
    }
}

@Suite("YouTubeParser")
struct YouTubeParserTests {
    @Test("Extracts video IDs across YouTube URL formats")
    func extractsVideoIDs() {
        #expect(YouTubeParser.extractVideoID(from: "https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=42s") == "dQw4w9WgXcQ")
        #expect(YouTubeParser.extractVideoID(from: "https://youtu.be/dQw4w9WgXcQ?si=abc") == "dQw4w9WgXcQ")
        #expect(YouTubeParser.extractVideoID(from: "https://www.youtube.com/shorts/abc123XYZ_-") == "abc123XYZ_-")
        #expect(YouTubeParser.extractVideoID(from: "https://music.youtube.com/watch?v=9bZkp7q19f0") == "9bZkp7q19f0")
        #expect(YouTubeParser.extractVideoID(from: "https://example.com/watch?v=dQw4w9WgXcQ") == nil)
    }

    @Test("Cleans notification prefix and YouTube suffix from tab titles")
    func cleansTabTitles() {
        #expect(YouTubeParser.cleanTabTitle("(3) Lo-fi Beats - YouTube") == "Lo-fi Beats")
        #expect(YouTubeParser.cleanTabTitle("Midnight City - YouTube Music") == "Midnight City")
        #expect(YouTubeParser.cleanTabTitle("  SwiftUI Liquid Glass — YouTube  ") == "SwiftUI Liquid Glass")
    }
}

@Suite("MeetingLinkParser")
struct MeetingLinkParserTests {
    @Test("Extracts Zoom, Google Meet, Teams, and Webex links")
    func extractsMeetings() {
        let zoom = MeetingLinkParser.extract(url: nil, location: "https://us02web.zoom.us/j/123456789?pwd=abc", notes: nil)
        #expect(zoom?.provider == .zoom)

        let meet = MeetingLinkParser.extract(url: nil, location: nil, notes: "Join at https://meet.google.com/abc-defg-hij.")
        #expect(meet?.provider == .googleMeet)
        #expect(meet?.url.absoluteString == "https://meet.google.com/abc-defg-hij")

        let teams = MeetingLinkParser.extract(url: nil, location: nil, notes: "Teams: https://teams.microsoft.com/l/meetup-join/19%3ameeting")
        #expect(teams?.provider == .teams)

        let webex = MeetingLinkParser.extract(url: nil, location: "https://acme.webex.com/meet/jdoe", notes: nil)
        #expect(webex?.provider == .webex)

        #expect(MeetingLinkParser.extract(url: nil, location: "Conference Room B", notes: "Bring notes") == nil)
    }
}

@Suite("FileShelfManager")
struct FileShelfManagerTests {
    @Test("Creates, deduplicates, persists, and removes shelf items")
    @MainActor
    func persistsShelfItems() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("GlassNotchTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let fileA = tempDir.appendingPathComponent("hello.txt")
        try Data("hello world".utf8).write(to: fileA)
        let storeURL = tempDir.appendingPathComponent("shelf.json")

        let manager1 = FileShelfManager(storageURL: storeURL)
        manager1.add(urls: [fileA, fileA])
        #expect(manager1.itemCount == 1)
        #expect(manager1.items[0].displayName == "hello.txt")
        #expect(manager1.items[0].resolveURL()?.path == fileA.standardizedFileURL.path)

        let manager2 = FileShelfManager(storageURL: storeURL)
        #expect(manager2.itemCount == 1)
        #expect(manager2.items[0].displayName == "hello.txt")

        manager2.remove(id: manager2.items[0].id)
        #expect(manager2.itemCount == 0)
    }
}
