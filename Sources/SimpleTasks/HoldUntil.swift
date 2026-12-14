import SimpleTasksCore
import SwiftUI

/// Right-click → Hold until ▸ choices (ui-design.md §8, decision #65).
enum HoldPreset: CaseIterable {
    case tomorrow, inThreeDays, nextMonday, inOneWeek, inOneMonth

    var label: String {
        switch self {
        case .tomorrow: "Tomorrow"
        case .inThreeDays: "3 Days From Now"
        case .nextMonday: "Next Monday"
        case .inOneWeek: "1 Week From Now"
        case .inOneMonth: "1 Month From Now"
        }
    }

    /// The return date for this choice, counted from `today`. Always after today.
    func day(from today: Day, calendar: Calendar = .current) -> Day {
        switch self {
        case .tomorrow: return today.adding(days: 1, calendar: calendar)
        case .inThreeDays: return today.adding(days: 3, calendar: calendar)
        case .inOneWeek: return today.adding(days: 7, calendar: calendar)
        case .inOneMonth:
            let date = calendar.date(byAdding: .month, value: 1, to: today.startDate(in: calendar))!
            return Day(date, calendar: calendar)
        case .nextMonday:
            // Gregorian weekday: 1 = Sunday, 2 = Monday. On a Monday, "next Monday" is in 7 days.
            let weekday = calendar.component(.weekday, from: today.startDate(in: calendar))
            let ahead = (2 - weekday + 7) % 7
            return today.adding(days: ahead == 0 ? 7 : ahead, calendar: calendar)
        }
    }
}

enum ReturnDateText {
    /// "Dec 14", with the year added when it isn't this year: next dates in the ↻ tab.
    static func compact(_ day: Day, today: Day) -> String {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate(day.year == today.year ? "MMM d" : "MMM d yyyy")
        return formatter.string(from: day.startDate())
    }

    /// "Mon, Dec 14", with the year added when it isn't this year.
    static func short(_ day: Day, today: Day) -> String {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate(day.year == today.year ? "EEE MMM d" : "EEE MMM d yyyy")
        return formatter.string(from: day.startDate())
    }
}

/// Move to On Hold ▸ → Pick a Date…: a small calendar under the card (ui-design.md §8).
///
/// Drawn by hand to match the strip, instead of the boxed AppKit calendar. Clicking a day holds the
/// card at once, like the menu items; Esc or clicking outside closes it. Days before tomorrow are dimmed.
struct ReturnDatePicker: View {
    let today: Day
    let current: Day?
    let pick: (Day) -> Void
    let cancel: () -> Void

    private let calendar = Calendar.current
    @State private var month: Day      // first day of the shown month
    @State private var hovered: Day?

    private static let cell: CGFloat = 30
    private var firstPickable: Day { today.adding(days: 1, calendar: calendar) }

    init(today: Day, current: Day?, pick: @escaping (Day) -> Void, cancel: @escaping () -> Void) {
        self.today = today
        self.current = current
        self.pick = pick
        self.cancel = cancel
        let start = current ?? today.adding(days: 1)
        _month = State(initialValue: Day(year: start.year, month: start.month, day: 1))
    }

    var body: some View {
        VStack(spacing: 10) {
            header
            VStack(spacing: 2) {
                weekdayRow
                ForEach(weeks, id: \.self) { week in
                    HStack(spacing: 0) {
                        ForEach(week, id: \.self) { day in dayCell(day) }
                    }
                }
            }
            Divider().padding(.horizontal, -12)
            footer
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .frame(width: Self.cell * 7 + 24)
        .onExitCommand(perform: cancel)
    }

    // MARK: Parts

    private var header: some View {
        HStack(spacing: 2) {
            Text(monthTitle)
                .font(.system(size: 13, weight: .semibold))
                .padding(.leading, 6)
            Spacer()
            arrow("chevron.left", help: "Previous month", enabled: canGoBack) { shiftMonth(-1) }
            arrow("chevron.right", help: "Next month", enabled: true) { shiftMonth(1) }
        }
    }

    private var weekdayRow: some View {
        HStack(spacing: 0) {
            ForEach(weekdaySymbols.indices, id: \.self) { i in
                Text(weekdaySymbols[i])
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .frame(width: Self.cell, height: 18)
            }
        }
    }

    private var footer: some View {
        Text(hovered.map { "Back to To Do: \(ReturnDateText.short($0, today: today))" }
             ?? current.map { "Now: \(ReturnDateText.short($0, today: today))" }
             ?? "Pick the day it comes back")
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .frame(height: 16)
            .contentTransition(.opacity)
            .animation(.easeOut(duration: 0.1), value: hovered)
    }

    private func arrow(_ symbol: String, help: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(CalendarArrowStyle())
        .disabled(!enabled)
        .help(help)
    }

    @ViewBuilder
    private func dayCell(_ day: Day) -> some View {
        let inMonth = day.month == month.month
        // Days of the next or previous month show faintly; future ones can be picked too.
        let pickable = day >= firstPickable
        let selected = day == current
        let isToday = day == today
        let isHovered = pickable && hovered == day

        Button { pick(day) } label: {
            ZStack {
                Circle()
                    .fill(selected ? AnyShapeStyle(Color.accentColor)
                          : isHovered ? AnyShapeStyle(Color.primary.opacity(0.10))
                          : AnyShapeStyle(Color.clear))
                Text("\(day.day)")
                    .font(.system(size: 12, weight: selected || isToday ? .semibold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(selected ? AnyShapeStyle(Color.white)
                                     // Today can't be picked, but it's where you are: accent color.
                                     : isToday ? AnyShapeStyle(Color.accentColor)
                                     : !pickable ? AnyShapeStyle(Color.primary.opacity(0.22))
                                     : !inMonth ? AnyShapeStyle(.tertiary)
                                     : AnyShapeStyle(.primary))
            }
            .frame(width: Self.cell - 4, height: Self.cell - 4)
            .frame(width: Self.cell, height: Self.cell - 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(pickable) // not .disabled: that would fade today's accent color
        .onHover { inside in
            if inside, pickable { hovered = day } else if hovered == day { hovered = nil }
        }
        .accessibilityLabel(ReturnDateText.short(day, today: today))
        .accessibilityHidden(!inMonth && !pickable)
    }

    // MARK: Calendar math

    private var monthTitle: String {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate(month.year == today.year ? "MMMM" : "MMMM yyyy")
        return f.string(from: month.startDate(in: calendar))
    }

    /// Very short weekday names, starting on the user's first weekday.
    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    /// Always 6 weeks, so the popover keeps its size when you change month.
    private var weeks: [[Day]] {
        let weekday = calendar.component(.weekday, from: month.startDate(in: calendar))
        let lead = (weekday - calendar.firstWeekday + 7) % 7
        let start = month.adding(days: -lead, calendar: calendar)
        return (0..<6).map { w in (0..<7).map { start.adding(days: w * 7 + $0, calendar: calendar) } }
    }

    private var canGoBack: Bool {
        (month.year, month.month) > (firstPickable.year, firstPickable.month)
    }

    private func shiftMonth(_ by: Int) {
        let date = calendar.date(byAdding: .month, value: by, to: month.startDate(in: calendar))!
        hovered = nil
        month = Day(date, calendar: calendar)
    }
}

/// The month arrows: quiet, with a soft circle on hover and press.
private struct CalendarArrowStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isEnabled ? AnyShapeStyle(.secondary) : AnyShapeStyle(.quaternary))
            .background(Circle().fill(Color.primary.opacity(configuration.isPressed ? 0.15 : hovering && isEnabled ? 0.08 : 0)))
            .onHover { hovering = $0 }
    }
}
