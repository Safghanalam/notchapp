import SwiftUI

public struct MiniMonthGrid: View {
    let calendarManager: CalendarManager
    private let cal = Foundation.Calendar.current
    private let weekdaySymbols = ["S", "M", "T", "W", "T", "F", "S"]

    public init(calendarManager: CalendarManager) {
        self.calendarManager = calendarManager
    }

    private var monthTitle: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM yyyy"
        return formatter.string(from: calendarManager.displayedMonth)
    }

    private var gridDays: [Date?] {
        guard let monthStart = cal.date(from: cal.dateComponents([.year, .month], from: calendarManager.displayedMonth)),
              let range = cal.range(of: .day, in: .month, for: monthStart) else {
            return []
        }
        let firstWeekday = cal.component(.weekday, from: monthStart) // 1 = Sunday
        let leadingEmpty = firstWeekday - 1
        var cells: [Date?] = Array(repeating: nil, count: leadingEmpty)
        for day in range {
            if let date = cal.date(byAdding: .day, value: day - 1, to: monthStart) {
                cells.append(date)
            }
        }
        while cells.count % 7 != 0 {
            cells.append(nil)
        }
        return cells
    }

    public var body: some View {
        VStack(spacing: 6) {
            // Header
            HStack(spacing: 4) {
                Text(monthTitle)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))

                Spacer()

                Button {
                    calendarManager.jumpToToday()
                } label: {
                    Text("Today")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.78))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .glassEffect(.regular.interactive(), in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    calendarManager.shiftMonth(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white.opacity(0.8))
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.plain)

                Button {
                    calendarManager.shiftMonth(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white.opacity(0.8))
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.plain)
            }

            // Weekday labels
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { idx in
                    Text(weekdaySymbols[idx])
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.45))
                        .frame(maxWidth: .infinity)
                }
            }

            // Day cells
            let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
            LazyVGrid(columns: columns, spacing: 1) {
                ForEach(Array(gridDays.enumerated()), id: \.offset) { _, date in
                    if let date {
                        dayCell(date)
                    } else {
                        Color.clear.frame(height: 17)
                    }
                }
            }
        }
        .padding(7)
        .frame(width: 204)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.white.opacity(0.05))
        }
    }

    private func dayCell(_ date: Date) -> some View {
        let isSelected = cal.isDate(date, inSameDayAs: calendarManager.selectedDate)
        let isToday = cal.isDateInToday(date)
        let dots = calendarManager.dotColors(for: date)

        return Button {
            calendarManager.selectedDate = date
        } label: {
            VStack(spacing: 0.5) {
                Text("\(cal.component(.day, from: date))")
                    .font(.system(size: 9.5, weight: isSelected || isToday ? .bold : .regular, design: .rounded))
                    .foregroundStyle(isSelected ? .black : (isToday ? Color.cyan : .white.opacity(0.86)))
                    .frame(width: 19, height: 14)
                    .background {
                        if isSelected {
                            Circle().fill(.white.opacity(0.95))
                        } else if isToday {
                            Circle().fill(.cyan.opacity(0.18))
                        }
                    }

                HStack(spacing: 1.5) {
                    ForEach(Array(dots.enumerated()), id: \.offset) { _, color in
                        Circle()
                            .fill(isSelected ? .white.opacity(0.9) : color)
                            .frame(width: 3, height: 3)
                    }
                }
                .frame(height: 3)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
