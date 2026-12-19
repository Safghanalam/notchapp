import AppKit
import EventKit
import SwiftUI

public enum MeetingProvider: String, Sendable {
    case zoom = "Zoom"
    case googleMeet = "Meet"
    case teams = "Teams"
    case webex = "Webex"

    public var symbolName: String {
        switch self {
        case .zoom: return "video.fill"
        case .googleMeet: return "video.badge.waveform.fill"
        case .teams: return "person.3.fill"
        case .webex: return "phone.connection.fill"
        }
    }
}

public struct CalendarEventItem: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let startDate: Date
    public let endDate: Date
    public let isAllDay: Bool
    public let calendarID: String
    public let calendarTitle: String
    public let calendarColorRGB: (red: Double, green: Double, blue: Double)
    public let location: String?
    public let meetingURL: URL?
    public let meetingProvider: MeetingProvider?

    public init(
        id: String,
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool,
        calendarID: String,
        calendarTitle: String,
        calendarColorRGB: (red: Double, green: Double, blue: Double),
        location: String? = nil,
        meetingURL: URL? = nil,
        meetingProvider: MeetingProvider? = nil
    ) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.isAllDay = isAllDay
        self.calendarID = calendarID
        self.calendarTitle = calendarTitle
        self.calendarColorRGB = calendarColorRGB
        self.location = location
        self.meetingURL = meetingURL
        self.meetingProvider = meetingProvider
    }

    public var color: Color {
        Color(red: calendarColorRGB.red, green: calendarColorRGB.green, blue: calendarColorRGB.blue)
    }

    public func isHappeningNow(at now: Date = .now) -> Bool {
        guard !isAllDay else { return false }
        let t = now.timeIntervalSinceReferenceDate
        return t >= startDate.timeIntervalSinceReferenceDate && t <= endDate.timeIntervalSinceReferenceDate
    }

    public func isStartingSoon(within minutes: TimeInterval = 30, at now: Date = .now) -> Bool {
        guard !isAllDay else { return false }
        let delta = startDate.timeIntervalSince(now)
        return delta >= 0 && delta <= minutes * 60
    }
}

public struct CalendarSourceInfo: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let sourceName: String
    public let red: Double
    public let green: Double
    public let blue: Double

    public var color: Color {
        Color(red: red, green: green, blue: blue)
    }
}
