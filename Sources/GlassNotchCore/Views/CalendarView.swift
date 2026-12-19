import AppKit
import SwiftUI

public struct CalendarView: View {
    let calendarManager: CalendarManager

    public init(calendarManager: CalendarManager) {
        self.calendarManager = calendarManager
    }

    private var selectedDateLabel: String {
        let cal = Foundation.Calendar.current
        if cal.isDateInToday(calendarManager.selectedDate) {
            return "Today"
        }
        if cal.isDateInTomorrow(calendarManager.selectedDate) {
            return "Tomorrow"
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE, MMM d"
        return formatter.string(from: calendarManager.selectedDate)
    }

    public var body: some View {
        if calendarManager.hasAccess {
            authorizedContent
        } else {
            permissionView
        }
    }

    private var authorizedContent: some View {
        HStack(spacing: 12) {
            MiniMonthGrid(calendarManager: calendarManager)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(selectedDateLabel)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))

                    Spacer()

                    Text("\(calendarManager.eventsForSelectedDate.count)")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .padding(.horizontal, 2)

                if calendarManager.eventsForSelectedDate.isEmpty {
                    VStack(spacing: 4) {
                        Spacer()
                        Image(systemName: "sun.max")
                            .font(.system(size: 18, weight: .light))
                            .foregroundStyle(.white.opacity(0.45))
                        Text("Clear schedule")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.55))
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 6) {
                            ForEach(calendarManager.eventsForSelectedDate) { event in
                                eventRow(event)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func eventRow(_ event: CalendarEventItem) -> some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 2)
                .fill(event.color)
                .frame(width: 3, height: 28)

            VStack(alignment: .leading, spacing: 1.5) {
                Text(event.title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.94))
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Text(timeRange(for: event))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))

                    if event.isHappeningNow() {
                        Text("NOW")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(.green.opacity(0.9)))
                    }
                }
            }

            Spacer(minLength: 4)

            if let meetingURL = event.meetingURL, let provider = event.meetingProvider {
                Button {
                    NSWorkspace.shared.open(meetingURL)
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: provider.symbolName)
                            .font(.system(size: 8.5, weight: .semibold))
                        Text("Join")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .glassEffect(.regular.tint(.blue.opacity(0.55)).interactive(), in: Capsule())
                }
                .buttonStyle(GlassSpringButtonStyle())
                .help("Join \(provider.rawValue) meeting")
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6.5)
        .background {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(.white.opacity(0.07))
        }
        .contentShape(Rectangle())
        .onTapGesture {
            calendarManager.openInCalendarApp(event: event)
        }
    }

    private var permissionView: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(.white.opacity(0.08))
                    .frame(width: 50, height: 50)
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(.white.opacity(0.75))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(calendarManager.isDenied ? "Calendar access is off" : "Connect your Calendar")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(.white)
                Text(
                    calendarManager.isDenied
                    ? "Enable GlassNotch in System Settings → Privacy & Security → Calendars."
                    : "See upcoming events and join Zoom, Meet, or Teams calls right from the notch."
                )
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.62))
                .lineLimit(2)
            }

            Spacer()

            Button {
                if calendarManager.isDenied {
                    calendarManager.openSystemSettings()
                } else {
                    calendarManager.requestAccess()
                }
            } label: {
                Text(calendarManager.isDenied ? "Open Settings" : "Allow")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .glassEffect(.regular.tint(.blue.opacity(0.5)).interactive(), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func timeRange(for event: CalendarEventItem) -> String {
        if event.isAllDay { return "All day" }
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return "\(formatter.string(from: event.startDate)) – \(formatter.string(from: event.endDate))"
    }
}
