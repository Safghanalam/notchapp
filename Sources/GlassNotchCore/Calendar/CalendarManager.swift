import AppKit
import EventKit
import Foundation
import Observation
import SwiftUI

@MainActor
@Observable
public final class CalendarManager {
    public private(set) var authorizationStatus: EKAuthorizationStatus
    public private(set) var availableCalendars: [CalendarSourceInfo] = []
    public private(set) var eventsForSelectedDate: [CalendarEventItem] = []
    public private(set) var eventColorsByDay: [Date: [CalendarEventItem]] = [:]
    public private(set) var nextUpcomingEvent: CalendarEventItem?

    public var displayedMonth: Date {
        didSet { reloadEvents() }
    }

    public var selectedDate: Date {
        didSet {
            let cal = Foundation.Calendar.current
            if !cal.isDate(selectedDate, equalTo: displayedMonth, toGranularity: .month) {
                displayedMonth = cal.date(from: cal.dateComponents([.year, .month], from: selectedDate)) ?? selectedDate
            } else {
                updateSelectedDayEvents()
            }
        }
    }

    private let store = EKEventStore()
    private let settings: AppSettings
    private var changeObserver: NSObjectProtocol?
    private var refreshTimer: Timer?

    public init(settings: AppSettings) {
        self.settings = settings
        self.authorizationStatus = EKEventStore.authorizationStatus(for: .event)
        let now = Date()
        self.selectedDate = Foundation.Calendar.current.startOfDay(for: now)
        self.displayedMonth = Foundation.Calendar.current.date(from: Foundation.Calendar.current.dateComponents([.year, .month], from: now)) ?? now

        changeObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: store,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.reloadAll()
            }
        }

        refreshTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.reloadNextUpcoming()
            }
        }

        if hasAccess {
            reloadAll()
        }
    }

    isolated deinit {
        if let changeObserver {
            NotificationCenter.default.removeObserver(changeObserver)
        }
        refreshTimer?.invalidate()
    }

    public var hasAccess: Bool {
        authorizationStatus == .fullAccess
    }

    public var isDenied: Bool {
        authorizationStatus == .denied || authorizationStatus == .restricted
    }

    public func requestAccess() {
        Task {
            do {
                let granted = try await store.requestFullAccessToEvents()
                authorizationStatus = EKEventStore.authorizationStatus(for: .event)
                if granted || hasAccess {
                    reloadAll()
                }
            } catch {
                authorizationStatus = EKEventStore.authorizationStatus(for: .event)
            }
        }
    }

    public func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
            NSWorkspace.shared.open(url)
        }
    }

    public func shiftMonth(by delta: Int) {
        let cal = Foundation.Calendar.current
        if let next = cal.date(byAdding: .month, value: delta, to: displayedMonth) {
            displayedMonth = next
        }
    }

    public func jumpToToday() {
        let today = Foundation.Calendar.current.startOfDay(for: Date())
        selectedDate = today
        displayedMonth = Foundation.Calendar.current.date(from: Foundation.Calendar.current.dateComponents([.year, .month], from: today)) ?? today
    }

    public func reloadAll() {
        authorizationStatus = EKEventStore.authorizationStatus(for: .event)
        guard hasAccess else {
            availableCalendars = []
            eventsForSelectedDate = []
            eventColorsByDay = [:]
            nextUpcomingEvent = nil
            return
        }

        availableCalendars = store.calendars(for: .event)
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            .map { cal in
                let rgb = Self.rgb(from: cal.color)
                return CalendarSourceInfo(
                    id: cal.calendarIdentifier,
                    title: cal.title,
                    sourceName: cal.source?.title ?? "Calendar",
                    red: rgb.red,
                    green: rgb.green,
                    blue: rgb.blue
                )
            }

        reloadEvents()
        reloadNextUpcoming()
    }

    public func openInCalendarApp(event: CalendarEventItem) {
        let encodedID = event.id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? event.id
        if let url = URL(string: "ical://ekevent/\(encodedID)") {
            if NSWorkspace.shared.open(url) { return }
        }
        let components = Foundation.Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: event.startDate
        )
        guard let year = components.year,
              let month = components.month,
              let day = components.day,
              let hour = components.hour,
              let minute = components.minute,
              let second = components.second else {
            return
        }
        let timeOfDay = (hour * 3600) + (minute * 60) + second
        let script = """
        set targetDate to current date
        set day of targetDate to 1
        set year of targetDate to \(year)
        set month of targetDate to \(month)
        set day of targetDate to \(day)
        set time of targetDate to \(timeOfDay)
        tell application "Calendar"
            activate
            view calendar at targetDate
        end tell
        """
        Task {
            _ = await AppleScriptRunner().run(script)
        }
    }

    public func dotColors(for day: Date) -> [Color] {
        let key = Foundation.Calendar.current.startOfDay(for: day)
        guard let events = eventColorsByDay[key], !events.isEmpty else { return [] }
        var seen = Set<String>()
        var result: [Color] = []
        for event in events where !seen.contains(event.calendarID) {
            seen.insert(event.calendarID)
            result.append(event.color)
            if result.count == 3 { break }
        }
        return result
    }

    private func activeCalendars() -> [EKCalendar]? {
        let all = store.calendars(for: .event)
        if settings.selectedCalendarIDs.isEmpty {
            return all
        }
        let filtered = all.filter { settings.selectedCalendarIDs.contains($0.calendarIdentifier) }
        return filtered.isEmpty ? nil : filtered
    }

    private func reloadEvents() {
        guard hasAccess else { return }
        let cal = Foundation.Calendar.current
        guard let monthStart = cal.date(from: cal.dateComponents([.year, .month], from: displayedMonth)),
              let rangeStart = cal.date(byAdding: .day, value: -7, to: monthStart),
              let rangeEnd = cal.date(byAdding: .day, value: 42, to: monthStart) else {
            return
        }

        let calendars = activeCalendars()
        let predicate = store.predicateForEvents(withStart: rangeStart, end: rangeEnd, calendars: calendars)
        let ekEvents = store.events(matching: predicate)

        var grouped: [Date: [CalendarEventItem]] = [:]
        for ek in ekEvents {
            let item = convert(ek)
            let startDay = cal.startOfDay(for: item.startDate)
            let adjustedEnd = item.endDate.timeIntervalSinceReferenceDate > item.startDate.timeIntervalSinceReferenceDate
                ? item.endDate.addingTimeInterval(-1)
                : item.startDate
            let endDay = cal.startOfDay(for: adjustedEnd)
            let endTS = endDay.timeIntervalSinceReferenceDate
            var cursor = startDay
            var safetyCount = 0
            while cursor.timeIntervalSinceReferenceDate <= endTS, safetyCount < 60 {
                grouped[cursor, default: []].append(item)
                safetyCount += 1
                guard let nextDay = cal.date(byAdding: .day, value: 1, to: cursor) else { break }
                cursor = nextDay
            }
        }

        for key in grouped.keys {
            grouped[key]?.sort { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay { return lhs.isAllDay }
                return lhs.startDate.timeIntervalSinceReferenceDate < rhs.startDate.timeIntervalSinceReferenceDate
            }
        }

        eventColorsByDay = grouped
        updateSelectedDayEvents()
    }

    private func updateSelectedDayEvents() {
        let key = Foundation.Calendar.current.startOfDay(for: selectedDate)
        eventsForSelectedDate = eventColorsByDay[key] ?? []
    }

    private func reloadNextUpcoming() {
        guard hasAccess else {
            nextUpcomingEvent = nil
            return
        }
        let now = Date()
        let nowTS = now.timeIntervalSinceReferenceDate
        let horizon = now.addingTimeInterval(60 * 60 * 24)
        let predicate = store.predicateForEvents(withStart: now, end: horizon, calendars: activeCalendars())
        let upcoming = store.events(matching: predicate)
            .filter { !$0.isAllDay && $0.endDate.timeIntervalSinceReferenceDate > nowTS }
            .sorted { $0.startDate.timeIntervalSinceReferenceDate < $1.startDate.timeIntervalSinceReferenceDate }
            .first
        nextUpcomingEvent = upcoming.map(convert)
    }

    private func convert(_ ek: EKEvent) -> CalendarEventItem {
        let link = MeetingLinkParser.extract(url: ek.url, location: ek.location, notes: ek.notes)
        let rgb = Self.rgb(from: ek.calendar.color)
        return CalendarEventItem(
            id: ek.eventIdentifier ?? UUID().uuidString,
            title: ek.title?.isEmpty == false ? ek.title : "Untitled Event",
            startDate: ek.startDate,
            endDate: ek.endDate,
            isAllDay: ek.isAllDay,
            calendarID: ek.calendar.calendarIdentifier,
            calendarTitle: ek.calendar.title,
            calendarColorRGB: rgb,
            location: ek.location,
            meetingURL: link?.url,
            meetingProvider: link?.provider
        )
    }

    private static func rgb(from nsColor: NSColor?) -> (red: Double, green: Double, blue: Double) {
        let color = (nsColor ?? .systemBlue).usingColorSpace(.deviceRGB) ?? .systemBlue
        return (Double(color.redComponent), Double(color.greenComponent), Double(color.blueComponent))
    }
}
