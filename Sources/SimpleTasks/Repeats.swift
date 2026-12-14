import SimpleTasksCore
import SwiftUI

// MARK: - Draft

/// The repeat form's fields while it's open (ui-design.md §11 → Repeat form). The controller saves it
/// on Enter or click-away, and drops it on Esc.
struct RuleDraft: Equatable {
    enum Kind: Equatable {
        /// "+ Add a repeat".
        case new
        /// Clicked a rule in the ↻ tab.
        case edit(UUID)
        /// Right-click → Repeat… on a card: the card becomes the rule's first card.
        case fromCard(UUID)
    }

    var kind: Kind
    var title: String
    var note: String
    var every: Int
    var unit: RepeatUnit
    /// weeks: 1 = Sunday … 7 = Saturday.
    var weekday: Int
    /// months: 1–31.
    var dayOfMonth: Int
    /// days: the first day.
    var starting: Date

    /// The schedule fields as they were when the form opened, to tell whether you changed them.
    private var original: Fields?
    /// The rule's own schedule, kept as-is when you didn't change the schedule fields.
    private var originalSchedule: RepeatRule.Schedule?

    private struct Fields: Equatable {
        var every: Int, unit: RepeatUnit, weekday: Int, dayOfMonth: Int, starting: Day
    }

    private var fields: Fields {
        Fields(every: every, unit: unit, weekday: weekday, dayOfMonth: dayOfMonth, starting: Day(starting))
    }

    /// A new rule: every week, on today's weekday.
    init(kind: Kind, title: String = "", note: String = "", today: Day) {
        self.kind = kind
        self.title = title
        self.note = note
        every = 1
        unit = .week
        weekday = today.weekday
        dayOfMonth = today.day
        starting = today.startDate()
    }

    /// Editing a rule.
    init(editing rule: RepeatRule) {
        kind = .edit(rule.id)
        title = rule.title
        note = rule.note
        every = rule.every
        unit = rule.unit
        weekday = rule.startDate.weekday
        dayOfMonth = rule.dayOfMonth ?? rule.startDate.day
        starting = rule.startDate.startDate()
        original = fields
        originalSchedule = rule.schedule
    }

    /// The schedule to save. Unchanged fields keep the rule's schedule exactly, so its dates don't shift.
    func schedule(today: Day) -> RepeatRule.Schedule {
        if let original, let originalSchedule, original == fields { return originalSchedule }
        let start = RepeatRule.firstDay(unit: unit, starting: Day(starting), weekday: weekday, dayOfMonth: dayOfMonth, today: today)
        return RepeatRule.Schedule(every: max(every, 1), unit: unit, startDate: start, dayOfMonth: unit == .month ? dayOfMonth : nil)
    }

    /// The first day a card will come: shown read-only under the schedule.
    func firstCardDay(today: Day) -> Day {
        let s = schedule(today: today)
        let probe = RepeatRule(title: "x", every: s.every, unit: s.unit, startDate: s.startDate, dayOfMonth: s.dayOfMonth, nextDate: s.startDate, createdAt: Date())
        // A new rule can make its first card today; an edited rule or a card made into a rule
        // already has today covered, so its next card is after today (data-model.md → Rule actions).
        return probe.firstOccurrence(onOrAfter: kind == .new ? today : today.adding(days: 1))
    }

    var hasTitle: Bool { !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

// MARK: - The ↻ tab

/// The Repeats tab: rules, soonest first, and "+ Add a repeat" (ui-design.md §11).
struct RepeatsList: View {
    let rules: [RepeatRule]
    @Bindable var model: StripModel
    let actions: StripActions
    let minHeight: CGFloat

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(rules) { rule in
                        RuleRow(rule: rule, model: model, actions: actions)
                            .id(rule.id)
                        if model.ruleDraft?.kind == .edit(rule.id) {
                            RuleForm(model: model, actions: actions).transition(.opacity)
                        }
                    }
                    if let kind = model.ruleDraft?.kind, kind == .new || isFromCard(kind) {
                        RuleForm(model: model, actions: actions)
                            .id("form")
                            .transition(.opacity)
                    } else {
                        AddRepeatRow(action: actions.addRepeat)
                    }
                }
                .frame(minHeight: minHeight, alignment: .top)
                .contentShape(Rectangle())
                .onTapGesture(perform: actions.clickEmpty)
            }
            .overlay {
                if rules.isEmpty && model.ruleDraft == nil {
                    VStack(spacing: 4) {
                        Text("No repeats yet")
                        Text("A repeat makes a new card on its days,\nlike “Pay the rent” on the 1st.")
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                            .multilineTextAlignment(.center)
                    }
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .padding(.top, StripView.rowHeight)
                    .allowsHitTesting(false)
                }
            }
            .onChange(of: model.ruleDraft?.kind) { _, kind in
                guard let kind else { return }
                let target: AnyHashable = if case .edit(let id) = kind { id } else { "form" }
                withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(target, anchor: .top) }
            }
        }
    }

    private func isFromCard(_ kind: RuleDraft.Kind) -> Bool {
        if case .fromCard = kind { return true }
        return false
    }
}

/// One rule: ↻, title, schedule, next date.
private struct RuleRow: View {
    let rule: RepeatRule
    let model: StripModel
    let actions: StripActions
    @State private var isHovered = false

    var body: some View {
        let isOpen = model.ruleDraft?.kind == .edit(rule.id)
        HStack(spacing: 8) {
            Image(systemName: "repeat")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 14)
            Text(rule.title)
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(1)
            Spacer(minLength: 6)
            Text(rule.scheduleText)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(ReturnDateText.compact(rule.nextDate, today: model.today))
                .font(.system(size: 11))
                .monospacedDigit()
                .foregroundStyle(.tertiary)
                .lineLimit(1)
                .frame(minWidth: 40, alignment: .trailing)
        }
        .font(.system(size: 13))
        .padding(.horizontal, 12)
        .frame(height: StripView.rowHeight)
        .background {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.primary.opacity(isHovered || isOpen ? 0.07 : 0))
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
        }
        .contentShape(Rectangle())
        .onTapGesture { actions.toggleRule(rule.id) }
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.12), value: isHovered)
        .contextMenu {
            Button("Edit") { actions.toggleRule(rule.id) }
            Divider()
            Button("Delete") { actions.deleteRule(rule.id) }
        }
        .help("Next card: \(ReturnDateText.short(rule.nextDate, today: model.today))")
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(rule.title), \(rule.scheduleText), next \(ReturnDateText.short(rule.nextDate, today: model.today))")
        .accessibilityAction(named: "Edit") { actions.toggleRule(rule.id) }
        .accessibilityAction(named: "Delete") { actions.deleteRule(rule.id) }
    }
}

/// "+ Add a repeat" at the end of the ↻ tab, quiet gray like "+ Add a card".
private struct AddRepeatRow: View {
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 12))
                    .frame(width: 14)
                Text("Add a repeat")
                Spacer(minLength: 0)
            }
            .font(.system(size: 13))
            .foregroundStyle(isHovered ? .secondary : .tertiary)
            .padding(.horizontal, 12)
            .frame(height: StripView.rowHeight)
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.primary.opacity(isHovered ? 0.07 : 0))
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.12), value: isHovered)
        .accessibilityLabel("Add a repeat")
    }
}

// MARK: - Form

/// Title, "Every [N] [unit] on …", the first day, and a note (ui-design.md §11 → Repeat form).
struct RuleForm: View {
    @Bindable var model: StripModel
    let actions: StripActions
    @FocusState private var titleFocused: Bool

    static let height: CGFloat = 156

    /// The fields last shown. While the form closes, SwiftUI can read its bindings once more after
    /// `model.ruleDraft` is already nil; they read this copy then, instead of crashing.
    @State private var shown: RuleDraft?

    var body: some View {
        if let current = model.ruleDraft ?? shown {
            let draft = Binding(
                get: { model.ruleDraft ?? shown ?? current },
                set: { if model.ruleDraft != nil { model.ruleDraft = $0 } } // never reopens a closed form
            )
            VStack(alignment: .leading, spacing: 8) {
                TextField("Repeat title", text: draft.title)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, weight: .medium))
                    .focused($titleFocused)
                    .onSubmit(actions.saveRule)
                    .onExitCommand(perform: actions.cancelRule)

                HStack(spacing: 6) {
                    Text("Every").foregroundStyle(.secondary)
                    TextField("", value: draft.every, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .multilineTextAlignment(.center)
                        .frame(width: 34)
                        .onSubmit(actions.saveRule)
                    Picker("", selection: draft.unit) {
                        Text(current.every == 1 ? "day" : "days").tag(RepeatUnit.day)
                        Text(current.every == 1 ? "week" : "weeks").tag(RepeatUnit.week)
                        Text(current.every == 1 ? "month" : "months").tag(RepeatUnit.month)
                    }
                    .labelsHidden()
                    .fixedSize()
                    unitField(draft, unit: current.unit)
                    Spacer(minLength: 0)
                }
                .font(.system(size: 12))
                .controlSize(.small)

                HStack(spacing: 4) {
                    Image(systemName: "arrow.turn.down.right")
                        .font(.system(size: 9, weight: .semibold))
                    Text("First card: \(ReturnDateText.short(current.firstCardDay(today: model.today), today: model.today))")
                }
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)

                ZStack(alignment: .topLeading) {
                    TextEditor(text: draft.note)
                        .font(.system(size: 12))
                        .scrollContentBackground(.hidden)
                        .frame(height: 34)
                    if current.note.isEmpty {
                        Text("Note for each card…")
                            .font(.system(size: 12))
                            .foregroundStyle(.tertiary)
                            .padding(.leading, 5)
                            .allowsHitTesting(false)
                    }
                }

                HStack {
                    Spacer()
                    Text("↩ Save   esc Cancel")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(10)
            .frame(height: Self.height - 8, alignment: .top)
            .background {
                // Clicks on the form's own padding keep it open.
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(0.05))
                    .onTapGesture {}
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 8)
            .onAppear { titleFocused = true; shown = model.ruleDraft }
            .onChange(of: model.ruleDraft) { _, new in if let new { shown = new } }
        }
    }

    @ViewBuilder
    private func unitField(_ draft: Binding<RuleDraft>, unit: RepeatUnit) -> some View {
        switch unit {
        case .day:
            Text("from").foregroundStyle(.secondary)
            DatePicker("", selection: draft.starting, displayedComponents: .date)
                .labelsHidden()
                .datePickerStyle(.field)
                .fixedSize()
        case .week:
            Text("on").foregroundStyle(.secondary)
            Picker("", selection: draft.weekday) {
                ForEach(weekdayOrder, id: \.self) { day in
                    Text(Day.weekdayNames[day - 1]).tag(day)
                }
            }
            .labelsHidden()
            .fixedSize()
        case .month:
            Text("on the").foregroundStyle(.secondary)
            Picker("", selection: draft.dayOfMonth) {
                ForEach(1...31, id: \.self) { n in Text(Day.ordinal(n)).tag(n) }
            }
            .labelsHidden()
            .fixedSize()
        }
    }

    /// Weekdays starting on the user's first weekday.
    private var weekdayOrder: [Int] {
        let first = Calendar.current.firstWeekday
        return (0..<7).map { (first - 1 + $0) % 7 + 1 }
    }
}

// MARK: - ↻ tab button

/// The fourth tab: an icon only, no count (decision #67).
struct RepeatsTabButton: View {
    let selected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            Image(systemName: "repeat")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(selected ? .primary : .secondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(selected ? Color.primary.opacity(0.10) : .clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help("Repeats")
        .accessibilityLabel("Repeats")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
