import SimpleTasksCore
import SwiftUI

struct StripActions {
    var startDraft: () -> Void
    var submitDraft: () -> Void
    var escapeDraft: () -> Void
    var complete: (UUID) -> Void
    var reopen: (UUID) -> Void
    var expand: () -> Void
    var collapse: () -> Void
    /// Shrink the one-line strip into the ⌄ pill (decision #78).
    var tuck: () -> Void
    var selectTab: (Stage) -> Void
    var toggleNote: (UUID) -> Void
    var closeNote: () -> Void
    /// Click on empty strip space: close an open note or new-card field (decisions #46, #55).
    var clickEmpty: () -> Void
    var startRename: (UUID) -> Void
    /// End renaming; `true` cancels and restores the old title.
    var endRename: (Bool) -> Void
    /// A card dragged onto another stage's tab.
    var dropOnStage: (UUID, Stage) -> Void
    /// The window's shadow follows the strip's shape; redraw it when that shape changes (drag).
    var shadowChanged: () -> Void
    var updateTitle: (UUID, String) -> Void
    var updateNote: (UUID, String) -> Void
    /// Drag to reorder: the card and its final index in its stage.
    var reorder: (UUID, Int) -> Void
    var move: (UUID, Stage) -> Void
    /// Right-click → Hold until ▸ (decision #65).
    var hold: (UUID, Day) -> Void
    var clearReturnDate: (UUID) -> Void
    /// Right-click → Hold until ▸ → Pick a date…: `nil` closes the calendar.
    var pickReturnDate: (UUID?) -> Void
    var delete: (UUID) -> Void
    /// Repeats (decisions #67–#69).
    var isLate: (UUID) -> Bool
    var selectRepeats: () -> Void
    var addRepeat: () -> Void
    /// Click a rule: open its form, or save and close it if open.
    var toggleRule: (UUID) -> Void
    var saveRule: () -> Void
    var cancelRule: () -> Void
    var deleteRule: (UUID) -> Void
    /// Right-click → Repeat… on a card.
    var repeatCard: (UUID) -> Void
    var hoverChanged: (Bool) -> Void
    var sizeChanged: (CGSize) -> Void
    var hideForAnHour: () -> Void
    var quit: () -> Void
}

/// The strip, collapsed or expanded (ui-design.md §1, §2, §4, §5).
struct StripView: View {
    let store: CardStore
    @Bindable var model: StripModel
    let actions: StripActions

    static let width: CGFloat = 350 // decisions #51, #53
    static let rowHeight: CGFloat = 32
    static let notePanelHeight: CGFloat = 86
    static let dragShadowRoom: CGFloat = 48

    var body: some View {
        VStack(spacing: 4) {
            if model.mode == .tucked {
                TuckedPill(expand: actions.collapse)
                    .transition(.opacity)
            } else {
                strip
            }
            if model.showControls && !model.isDrafting && model.mode == .collapsed {
                HoverControls(shortcutLabel: model.shortcutLabel, actions: actions)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.15), value: model.showControls)
        .animation(.easeOut(duration: 0.15), value: model.isDrafting)
        // While dragging, extra invisible room below the strip so the floating card's shadow
        // can fade out instead of being cut off at the window's edge (a hard grey line).
        .padding(.bottom, model.ghost != nil ? Self.dragShadowRoom : 0)
        .padding(.horizontal, model.ghost != nil ? Self.dragShadowRoom / 2 : 0) // window stays centered
        .fixedSize()
        .onHover(perform: actions.hoverChanged)
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { actions.sizeChanged(proxy.size) }
                    .onChange(of: proxy.size) { _, size in actions.sizeChanged(size) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: Strip

    private var strip: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch model.mode {
            case .collapsed:
                currentRow
            case .expanded:
                expandedList
            case .tucked:
                EmptyView() // drawn as TuckedPill instead
            }

            // Expanded shows the new-card field inside the To Do list, where "+ Add a card" was.
            if model.isDrafting && model.mode == .collapsed {
                Divider().padding(.horizontal, 10)
                DraftRow(model: model, submit: actions.submitDraft, escape: actions.escapeDraft)
            }

            if model.mode == .expanded {
                Divider().padding(.horizontal, 10)
                StageTabs(board: store.board, selected: model.showingRepeats ? nil : model.tab, dropTarget: model.dropStage,
                          pulse: model.pulseStage, select: actions.selectTab,
                          repeatsSelected: model.showingRepeats, selectRepeats: actions.selectRepeats)
                    .overlay(alignment: .trailing) {
                        StripMenu(hideForAnHour: actions.hideForAnHour, quit: actions.quit)
                            .padding(.trailing, 8)
                    }
            }
        }
        .frame(width: Self.width)
        .overlay(alignment: .topLeading) {
            if let ghost = model.ghost { DragGhostView(ghost: ghost) }
        }
        // Without this, macOS keeps an outdated shadow outline and draws a stray grey line.
        .onChange(of: model.ghost) { actions.shadowChanged() }
        .coordinateSpace(name: "strip")
        .onPreferenceChange(TabFramesKey.self) { frames in
            MainActor.assumeIsolated { model.tabFrames = frames }
        }
        // Clicking empty space on the strip closes an open note (decision #46).
        .background {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(perform: actions.clickEmpty)
        }
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.regularMaterial)
                // Stands in for the system window shadow while a card is dragged (decision #63).
                .shadow(color: .black.opacity(model.ghost != nil ? 0.22 : 0), radius: 10, y: 4)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08))
        }
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    @ViewBuilder
    private var currentRow: some View {
        if let task = store.board.currentTask {
            CardRow(card: task, stage: .todo, isNow: false, model: model, actions: actions)
        } else {
            Text("Nothing to do · \(model.shortcutLabel) to add")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .frame(height: Self.rowHeight)
                .contentShape(Rectangle())
                .onTapGesture(perform: actions.expand) // still reach On Hold and Done
        }
    }

    @ViewBuilder
    private var expandedList: some View {
        if model.showingRepeats {
            let height = CGFloat(StripModel.expandedRows) * Self.rowHeight + (model.ruleDraft != nil ? RuleForm.height : 0)
            RepeatsList(rules: store.board.repeatsBySoonest, model: model, actions: actions, minHeight: height)
                .frame(height: height)
        } else {
            cardList
        }
    }

    private var cardList: some View {
        let cards = store.board.cards(in: model.tab)
        let height = CGFloat(StripModel.expandedRows) * Self.rowHeight
            + (cards.contains { $0.id == model.openNoteID } ? Self.notePanelHeight : 0)
        return CardList(cards: cards, stage: model.tab, minHeight: height, model: model, actions: actions)
            .id(model.tab) // fresh drag state per tab
            .frame(height: height)
            .overlay {
                if cards.isEmpty && model.tab != .todo { // To Do shows "+ Add a card" instead
                    Text(model.tab.emptyMessage)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
            }
    }
}

// MARK: - Card list with drag to reorder

/// Press and drag a card: it lifts and follows the mouse, the others slide out of its way,
/// and on release it settles into its new slot. To Do and On Hold only; Done is fixed.
private struct CardList: View {
    let cards: [Card]
    let stage: Stage
    /// The list's visible height: the empty space below the cards fills it, so clicks there land.
    let minHeight: CGFloat
    let model: StripModel
    let actions: StripActions

    static let addRowID = "addCard"

    @State private var draggedID: UUID?
    @State private var startIndex = 0
    @State private var dragY: CGFloat = 0
    /// Where the dragged card's row was when it was picked up (strip space).
    @State private var startFrame: CGRect = .zero
    /// Each row's frame in the strip, kept current while scrolling.
    @State private var rowFrames: [UUID: CGRect] = [:]
    /// How far the list has scrolled down since the card was picked up.
    @State private var scrollShift: CGFloat = 0
    /// The mouse's height in the strip while dragging, for auto-scroll.
    @State private var pointerY: CGFloat = 0
    /// The list's visible frame in the strip.
    @State private var listFrame: CGRect = .zero
    @State private var scroller = ScrollerBox()
    @State private var autoScroll: Task<Void, Never>?

    private let rowHeight = StripView.rowHeight
    private let slide = Animation.spring(response: 0.28, dampingFraction: 0.82)
    private let settle = Animation.spring(response: 0.26, dampingFraction: 0.86)

    /// Where the dragged card would land if released now.
    private var targetIndex: Int {
        let raw = startIndex + Int(((dragY + scrollShift) / rowHeight).rounded())
        return min(max(raw, 0), max(cards.count - 1, 0))
    }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: 0) {
                ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                    if let at = draftIndex, at == index { draftRow }
                    let isDragged = card.id == draggedID
                    // Any card can be dragged to another tab; only To Do and On Hold reorder.
                    let canDrag = model.openNoteID == nil && model.renamingID == nil
                    CardRow(
                        card: card,
                        stage: stage,
                        isNow: stage == .todo && index == 0 && draggedID == nil,
                        model: model,
                        actions: actions
                    )
                    // While dragged, the card floats above the strip (DragGhostView);
                    // here only a soft empty slot shows where it will land.
                    .opacity(isDragged ? 0 : 1)
                    .background { if isDragged { DragSlot(fading: model.dropStage != nil) } }
                    .offset(y: isDragged ? slotOffset : shift(for: index))
                    .animation(slide, value: targetIndex)
                    .animation(slide, value: model.dropStage)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("strip")) } action: { frame in
                        rowFrames[card.id] = frame
                    }
                    .gesture(dragGesture(for: card, at: index), including: canDrag ? .all : .subviews)
                    .id(card.id)

                    if model.openNoteID == card.id {
                        NotePanel(card: card, model: model, actions: actions)
                            .transition(.opacity)
                    }
                }

                // Last row of To Do: click to start typing a new card right here (decision #52).
                if stage == .todo {
                    if !model.isDrafting {
                        AddCardRow(action: actions.startDraft).id(Self.addRowID)
                    } else if draftIndex == nil {
                        draftRow // adding at the end
                    }
                }
            }
            .frame(minHeight: minHeight, alignment: .top)
            .background { ScrollViewFinder(box: scroller) }
            // Empty space below the cards: clicking it closes an open note (cards handle their own clicks).
            .contentShape(Rectangle())
            .onTapGesture(perform: actions.clickEmpty)
        }
        .scrollIndicators(.automatic)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("strip")) } action: { listFrame = $0 }
        .onDisappear { stopAutoScroll() }
        .onChange(of: model.openNoteID) { _, id in
            guard let id else { return }
            withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(id, anchor: .top) }
        }
        // Keep the new-card field in view while adding several cards in a row.
        .onChange(of: model.isDrafting) { _, drafting in
            if drafting { withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(Self.addRowID, anchor: .bottom) } }
        }
        .onChange(of: cards.count) {
            if model.isDrafting { withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(Self.addRowID, anchor: .bottom) } }
        }
        .onAppear {
            if model.isDrafting { proxy.scrollTo(Self.addRowID, anchor: .bottom) }
        }
        }
    }

    /// Where the new-card field sits among the cards, when it's not at the end (decision #77).
    private var draftIndex: Int? {
        guard stage == .todo, model.isDrafting, let at = model.draftIndex, at < cards.count else { return nil }
        return at
    }

    private var draftRow: some View {
        DraftRow(model: model, submit: actions.submitDraft, escape: actions.escapeDraft)
            .id(Self.addRowID)
    }

    /// The slot glides to where the card would land; over a tab it stays home and fades.
    private var slotOffset: CGFloat {
        guard stage.isReorderable, model.dropStage == nil else { return 0 }
        return CGFloat(targetIndex - startIndex) * rowHeight
    }

    /// Cards between the dragged card's start and target slide one row to make room.
    private func shift(for index: Int) -> CGFloat {
        guard draggedID != nil, stage.isReorderable, model.dropStage == nil else { return 0 }
        let target = targetIndex
        if startIndex < target, index > startIndex, index <= target { return -rowHeight }
        if target < startIndex, index >= target, index < startIndex { return rowHeight }
        return 0
    }

    private func dragGesture(for card: Card, at index: Int) -> some Gesture {
        // Strip space: its top edge never moves, and the tabs report their frames in it.
        DragGesture(minimumDistance: 3, coordinateSpace: .named("strip"))
            .onChanged { value in
                if draggedID == nil { pickUp(card, at: index, grabbedAt: value.startLocation) }
                dragY = value.translation.height
                pointerY = value.location.y
                model.ghost?.origin = CGPoint(
                    x: startFrame.minX + value.translation.width,
                    y: startFrame.minY + value.translation.height
                )

                let over = model.tabFrames.first { $0.value.insetBy(dx: -4, dy: -8).contains(value.location) }?.key
                let target = over == stage ? nil : over
                if target != model.dropStage {
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.75)) {
                        model.dropStage = target
                        model.ghost?.overTab = target != nil
                    }
                }
            }
            .onEnded { _ in
                guard let id = draggedID else { return }
                if let target = model.dropStage {
                    dropOnTab(id, target)
                } else {
                    dropInList(id)
                }
            }
    }

    /// The card lifts out of the list: tilted, slightly larger, deeper shadow.
    private func pickUp(_ card: Card, at index: Int, grabbedAt point: CGPoint) {
        startIndex = index
        startFrame = rowFrames[card.id] ?? CGRect(x: 0, y: 0, width: StripView.width, height: rowHeight)
        draggedID = card.id
        let anchor = UnitPoint(
            x: min(max((point.x - startFrame.minX) / max(startFrame.width, 1), 0), 1),
            y: min(max((point.y - startFrame.minY) / max(startFrame.height, 1), 0), 1)
        )
        model.ghost = DragGhost(card: card, stage: stage, origin: startFrame.origin, size: startFrame.size, anchor: anchor)
        withAnimation(.spring(response: 0.25, dampingFraction: 0.68)) { model.ghost?.lifted = true }
        startAutoScroll()
    }

    // MARK: Auto-scroll while dragging

    /// Near the top or bottom edge of the list (or past it), the list scrolls on its own,
    /// faster the closer the mouse is to the edge, so a card can travel the whole list.
    private func startAutoScroll() {
        stopAutoScroll()
        scrollShift = 0
        let start = scroller.offset
        autoScroll = Task { @MainActor in
            while !Task.isCancelled {
                if stage.isReorderable, model.dropStage == nil, let speed = autoScrollSpeed() {
                    scroller.scroll(by: speed)
                }
                // Also picks up scrolling with the trackpad mid-drag.
                let shift = scroller.offset - start
                if shift != scrollShift { scrollShift = shift }
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }

    private func stopAutoScroll() {
        autoScroll?.cancel()
        autoScroll = nil
    }

    /// Points to scroll this frame: negative is up, positive is down, nil outside the edge zones.
    private func autoScrollSpeed() -> CGFloat? {
        guard listFrame.height > 0 else { return nil }
        let zone = rowHeight
        let maxSpeed: CGFloat = 9
        let top = listFrame.minY + zone - pointerY
        if top > 0 { return -maxSpeed * min(top / zone, 1.5) }
        let bottom = pointerY - (listFrame.maxY - zone)
        if bottom > 0 { return maxSpeed * min(bottom / zone, 1.5) }
        return nil
    }

    /// Released in the list: the card straightens and settles into its slot, then the order is saved.
    private func dropInList(_ id: UUID) {
        let from = startIndex
        let to = stage.isReorderable ? targetIndex : from
        stopAutoScroll()
        withAnimation(settle) {
            // The list may have scrolled since pickup: the slot moved up with it.
            model.ghost?.origin = CGPoint(x: startFrame.minX, y: startFrame.minY - scrollShift + CGFloat(to - from) * rowHeight)
            model.ghost?.lifted = false
            model.ghost?.overTab = false
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(230))
            var instant = Transaction()
            instant.disablesAnimations = true
            withTransaction(instant) {
                if to != from { actions.reorder(id, to) }
                draggedID = nil
                dragY = 0
                scrollShift = 0
                model.ghost = nil
            }
        }
    }

    /// Released on a tab: the card shrinks into the tab and fades, the tab pops,
    /// and the list closes the gap.
    private func dropOnTab(_ id: UUID, _ target: Stage) {
        let tab = model.tabFrames[target] ?? .zero
        let size = model.ghost?.size ?? .zero
        let anchor = model.ghost?.anchor ?? .center
        stopAutoScroll()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            // Put the grabbed point on the tab's center, then shrink into it.
            model.ghost?.origin = CGPoint(x: tab.midX - anchor.x * size.width, y: tab.midY - anchor.y * size.height)
            model.ghost?.vanishing = true
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(140))
            withAnimation(slide) {
                model.dropStage = nil
                draggedID = nil
                dragY = 0
                scrollShift = 0
                actions.dropOnStage(id, target)
            }
            try? await Task.sleep(for: .milliseconds(180))
            model.ghost = nil
        }
    }
}

/// The AppKit scroll view behind a SwiftUI ScrollView, so a drag can scroll it (macOS 14 has no
/// SwiftUI API to scroll by an amount).
@MainActor
final class ScrollerBox {
    weak var scrollView: NSScrollView?

    /// How far the content is scrolled down from the top.
    var offset: CGFloat {
        guard let sv = scrollView, let doc = sv.documentView else { return 0 }
        let clip = sv.contentView.bounds
        return doc.isFlipped ? clip.minY : doc.frame.height - clip.maxY
    }

    func scroll(by dy: CGFloat) {
        guard let sv = scrollView, let doc = sv.documentView else { return }
        let clip = sv.contentView
        let maxOffset = max(doc.frame.height - clip.bounds.height, 0)
        let target = min(max(offset + dy, 0), maxOffset)
        guard target != offset else { return }
        let y = doc.isFlipped ? target : doc.frame.height - clip.bounds.height - target
        clip.scroll(to: NSPoint(x: clip.bounds.minX, y: y))
        sv.reflectScrolledClipView(clip)
    }
}

private struct ScrollViewFinder: NSViewRepresentable {
    let box: ScrollerBox

    func makeNSView(context: Context) -> NSView { FinderView(box: box) }
    func updateNSView(_ view: NSView, context: Context) {
        if box.scrollView == nil { box.scrollView = view.enclosingScrollView }
    }

    private final class FinderView: NSView {
        let box: ScrollerBox
        init(box: ScrollerBox) { self.box = box; super.init(frame: .zero) }
        required init?(coder: NSCoder) { fatalError() }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            box.scrollView = enclosingScrollView
        }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}

/// The soft empty slot left in the list while a card is dragged.
private struct DragSlot: View {
    let fading: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(Color.primary.opacity(fading ? 0.02 : 0.06))
            .overlay {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(Color.primary.opacity(fading ? 0.04 : 0.10), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
    }
}

/// The dragged card, floating above the whole strip (decision #60).
struct DragGhostView: View {
    let ghost: DragGhost

    var body: some View {
        let isDone = ghost.stage == .done
        HStack(spacing: 8) {
            Image(systemName: isDone ? "checkmark.square.fill" : "square")
                .font(.system(size: 14))
                .foregroundStyle(isDone ? Color.accentColor : .secondary)
            Text(ghost.card.title)
                .lineLimit(1)
                .truncationMode(.tail)
                .strikethrough(isDone)
                .foregroundStyle(isDone ? .secondary : .primary)
            Spacer(minLength: 0)
        }
        .font(.system(size: 13))
        .padding(.horizontal, 8)
        .frame(width: max(ghost.size.width - 8, 0), height: ghost.size.height - 4)
        .background(.thickMaterial, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.10))
        }
        .shadow(color: .black.opacity(ghost.lifted ? 0.28 : 0.08), radius: ghost.lifted ? 12 : 2, y: ghost.lifted ? 7 : 1)
        .rotationEffect(.degrees(ghost.lifted && !ghost.vanishing ? 2.5 : 0), anchor: ghost.anchor)
        // Over a tab it shrinks to about half, around the mouse pointer, so it sits on the tab.
        .scaleEffect(ghost.vanishing ? 0.12 : ghost.overTab ? 0.5 : ghost.lifted ? 1.03 : 1, anchor: ghost.anchor)
        .opacity(ghost.vanishing ? 0 : 1)
        .offset(x: ghost.origin.x + 4, y: ghost.origin.y + 2)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Rows

private struct CardRow: View {
    let card: Card
    let stage: Stage
    /// First To Do card in Expanded: subtly highlighted as the current task.
    let isNow: Bool
    let model: StripModel
    let actions: StripActions

    @State private var isHovered = false
    /// The hint of the icon the mouse went over (return or repeat date). Stays until the mouse
    /// leaves the row, so the row can re-lay out without the hint flickering.
    @State private var hint: String?

    var body: some View {
        let isDone = stage == .done
        let ticking = model.completingID == card.id

        HStack(spacing: 8) {
            Button {
                isDone ? actions.reopen(card.id) : actions.complete(card.id)
            } label: {
                Image(systemName: isDone || ticking ? "checkmark.square.fill" : "square")
                    .font(.system(size: 14))
                    .foregroundStyle(isDone || ticking ? Color.accentColor : .secondary)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(model.completingID != nil)
            .help(isDone ? "Move back to To Do" : "Mark as done")
            .accessibilityLabel(isDone ? "Reopen \(card.title)" : "Mark \(card.title) as done")

            if isRenaming {
                TitleField(card: card, actions: actions)
            } else {
                Text(card.title)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .strikethrough(isDone || ticking)
                    .foregroundStyle(isDone || ticking ? .secondary : .primary)
            }
            if card.hasNote {
                Image(systemName: "text.alignleft")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .help("Has a note")
                    .accessibilityLabel("Has a note")
            }
            // Return and repeat icons. Hovering one shows its date at once, inside the row (decision #72):
            // the system tooltip was slow and often didn't appear in this non-activating window.
            if let wakeAt = card.wakeAt {
                HintIcon(symbol: "clock.arrow.circlepath", color: nil,
                         hint: "Back \(ReturnDateText.short(wakeAt, today: model.today))",
                         spoken: "Back to To Do: \(ReturnDateText.short(wakeAt, today: model.today))",
                         shown: $hint)
            }
            if let due = card.dueDate {
                let late = actions.isLate(card.id)
                let date = ReturnDateText.short(due, today: model.today)
                HintIcon(symbol: "repeat", color: late ? .orange : nil,
                         hint: late ? "Late: for \(date)" : "For \(date)",
                         spoken: late ? "Repeat, late: for \(date)" : "Repeat, for \(date)",
                         shown: $hint)
            }
            Spacer(minLength: 0)
            if let hint {
                Text(hint)
                    .font(.system(size: 11))
                    .foregroundStyle(hint.hasPrefix("Late") ? AnyShapeStyle(Color.orange) : AnyShapeStyle(.secondary))
                    .lineLimit(1)
                    .fixedSize()
                    .transition(.opacity)
                    .accessibilityHidden(true)
            }
        }
        .popover(isPresented: datePickerShown, arrowEdge: .bottom) {
            ReturnDatePicker(
                today: model.today,
                current: card.wakeAt,
                pick: { day in actions.pickReturnDate(nil); actions.hold(card.id, day) },
                cancel: { actions.pickReturnDate(nil) }
            )
        }
        .font(.system(size: 13))
        .padding(.horizontal, 12)
        .frame(height: StripView.rowHeight)
        .background {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(rowFill)
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
        }
        .contentShape(Rectangle())
        // One-line strip: a click expands the strip (decision #56).
        // Expanded: a click opens or closes the note; a double-click renames (decision #57).
        .gesture(clickGesture, including: isRenaming ? .subviews : .all)
        .accessibilityAction(named: model.mode == .collapsed ? "Expand" : "Open note") { tapped() }
        .accessibilityAction(named: "Rename") { actions.startRename(card.id) }
        .onHover { inside in
            isHovered = inside
            if !inside { hint = nil }
        }
        .animation(.easeOut(duration: 0.12), value: isHovered)
        .animation(.easeOut(duration: 0.1), value: hint)
        .contextMenu { menu }
        .transition(.opacity)
    }

    private var isOpen: Bool { model.openNoteID == card.id }

    private var datePickerShown: Binding<Bool> {
        Binding(
            get: { model.datePickerID == card.id },
            set: { shown in if !shown, model.datePickerID == card.id { actions.pickReturnDate(nil) } }
        )
    }
    private var isRenaming: Bool { model.renamingID == card.id }

    private func tapped() {
        if model.mode == .collapsed { actions.expand() } else { actions.toggleNote(card.id) }
    }

    private var clickGesture: AnyGesture<Void> {
        if model.mode == .collapsed {
            return AnyGesture(TapGesture().onEnded { tapped() })
        }
        return AnyGesture(
            TapGesture(count: 2).onEnded { actions.startRename(card.id) }
                .exclusively(before: TapGesture().onEnded { tapped() })
                .map { _ in () }
        )
    }

    private var rowFill: AnyShapeStyle {
        if isHovered || model.openNoteID == card.id { return AnyShapeStyle(Color.primary.opacity(0.07)) }
        if isNow { return AnyShapeStyle(Color.accentColor.opacity(0.10)) }
        return AnyShapeStyle(Color.clear)
    }

    /// The "Hold Until" part of the On Hold submenus: presets, then Pick a Date….
    @ViewBuilder
    private var holdUntilSection: some View {
        Section("Hold Until") {
            ForEach(HoldPreset.allCases, id: \.self) { preset in
                Button(preset.label) { actions.hold(card.id, preset.day(from: model.today)) }
            }
            Button("Pick a Date…") { actions.pickReturnDate(card.id) }
        }
    }

    /// Right-click on a card (ui-design.md §8). App-level items live in the ⋮ menu instead.
    @ViewBuilder
    private var menu: some View {
        Button("Rename") { actions.startRename(card.id) }
        Divider()
        switch stage {
        case .todo:
            // One item for both kinds of hold (decision #70).
            Menu("Move to On Hold") {
                Button("On Hold") { actions.move(card.id, .onHold) }
                holdUntilSection
            }
        case .onHold:
            Button("Move to To Do") { actions.move(card.id, .todo) }
            Menu("Change Return Date") {
                Button("No Return Date") { actions.clearReturnDate(card.id) }
                    .disabled(card.wakeAt == nil)
                holdUntilSection
            }
        case .done:
            Button("Move to To Do") { actions.move(card.id, .todo) }
        }
        // A card a rule made is changed from the ↻ tab instead.
        if stage != .done && card.repeatID == nil {
            Button("Repeat…") { actions.repeatCard(card.id) }
        }
        Divider()
        Button("Delete") { actions.delete(card.id) }
    }
}

// MARK: - Note panel

/// Renaming a card in place. Enter or clicking away keeps it; Esc restores the old title.
private struct TitleField: View {
    let card: Card
    let actions: StripActions
    @State private var title: String
    @FocusState private var focused: Bool

    init(card: Card, actions: StripActions) {
        self.card = card
        self.actions = actions
        _title = State(initialValue: card.title)
    }

    var body: some View {
        TextField("Title", text: $title)
            .textFieldStyle(.plain)
            .focused($focused)
            // An empty title is never saved; the old one stays (data-model.md → Rules).
            .onChange(of: title) { _, new in actions.updateTitle(card.id, new) }
            .onSubmit { actions.endRename(false) }
            .onAppear { focused = true }
            .accessibilityLabel("Title")
    }
}

/// Opens under a card when you click it (ui-design.md §6): the note, saved as you type.
private struct NotePanel: View {
    let card: Card
    let model: StripModel
    let actions: StripActions

    @State private var note: String
    @FocusState private var focused: Bool

    init(card: Card, model: StripModel, actions: StripActions) {
        self.card = card
        self.model = model
        self.actions = actions
        _note = State(initialValue: card.note)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TextEditor(text: $note)
                .font(.system(size: 12))
                .scrollContentBackground(.hidden)
                .focused($focused)
                .overlay(alignment: .topLeading) {
                    if note.isEmpty {
                        Text("Add a note…")
                            .font(.system(size: 12))
                            .foregroundStyle(.tertiary)
                            .padding(.leading, 5)
                            .allowsHitTesting(false)
                    }
                }
                .onChange(of: note) { _, new in actions.updateNote(card.id, new) }
                .accessibilityLabel("Note")
        }
        .padding(10)
        .frame(height: StripView.notePanelHeight - 8)
        .background {
            // Clicks on the panel's own padding keep it open.
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(0.05))
                .onTapGesture {}
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 8)
        .onAppear { focused = true }
    }
}

/// "+ Add a card" at the end of the To Do list.
private struct AddCardRow: View {
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 12))
                    .frame(width: 14)
                Text("Add a card")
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
        .accessibilityLabel("Add a card")
    }
}

private struct DraftRow: View {
    @Bindable var model: StripModel
    let submit: () -> Void
    let escape: () -> Void
    @FocusState private var focused: Bool

    private var placeholder: String {
        if let added = model.lastAdded { return "Added “\(added)” · next card…" }
        return "New card…"
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .frame(width: 14)
            TextField(placeholder, text: $model.draftText)
                .textFieldStyle(.plain)
                .focused($focused)
                .onSubmit(submit)
                .onExitCommand(perform: escape)
                .accessibilityLabel("New task")
        }
        .font(.system(size: 13))
        .padding(.horizontal, 12)
        .frame(height: StripView.rowHeight)
        .onAppear { focused = true }
        .onChange(of: model.focusRequest) { focused = true }
        .onChange(of: model.refocusRequest) {
            focused = false
            DispatchQueue.main.async { focused = true }
        }
    }
}

// MARK: - Tabs

/// Where each tab is in the strip, so a dragged card can tell which tab it's over.
struct TabFramesKey: PreferenceKey {
    static let defaultValue: [Stage: CGRect] = [:]
    static func reduce(value: inout [Stage: CGRect], nextValue: () -> [Stage: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

private struct StageTabs: View {
    let board: Board
    /// Nil while the ↻ tab is showing.
    let selected: Stage?
    /// Lit up while a dragged card is over it.
    let dropTarget: Stage?
    /// Just received a dropped card: pops briefly.
    var pulse: Stage? = nil
    let select: (Stage) -> Void
    let repeatsSelected: Bool
    let selectRepeats: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Stage.allCases, id: \.self) { stage in
                let count = board.cards(in: stage).count
                Button { select(stage) } label: {
                    HStack(spacing: 4) {
                        Text(stage.label)
                        if count > 0 {
                            Text("\(count)").foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(tabFill(stage), in: Capsule())
                    .overlay {
                        if dropTarget == stage {
                            Capsule().strokeBorder(Color.accentColor, lineWidth: 1.5)
                        }
                    }
                    .scaleEffect(pulse == stage ? 1.18 : dropTarget == stage ? 1.08 : 1)
                    .contentShape(Capsule())
                    .background {
                        GeometryReader { proxy in
                            Color.clear.preference(
                                key: TabFramesKey.self,
                                value: [stage: proxy.frame(in: .named("strip"))]
                            )
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(stage.label), \(count) cards")
                .accessibilityAddTraits(selected == stage ? .isSelected : [])
            }
            RepeatsTabButton(selected: repeatsSelected, select: selectRepeats)
        }
        .font(.system(size: 12, weight: .medium))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .animation(.spring(response: 0.22, dampingFraction: 0.7), value: dropTarget)
        .animation(.spring(response: 0.25, dampingFraction: 0.5), value: pulse)
    }

    private func tabFill(_ stage: Stage) -> Color {
        if dropTarget == stage { return Color.accentColor.opacity(0.25) }
        return selected == stage ? Color.primary.opacity(0.10) : .clear
    }
}

// MARK: - ⋮ menu

/// Vertical three-dot menu at the right of the tab bar (decision #47).
private struct StripMenu: View {
    let hideForAnHour: () -> Void
    let quit: () -> Void

    var body: some View {
        Menu {
            Button("Hide for an Hour", action: hideForAnHour)
            Divider()
            Button("Quit SimpleTasks", action: quit)
        } label: {
            Image(systemName: "ellipsis")
                .rotationEffect(.degrees(90))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("More")
        .accessibilityLabel("More")
    }
}

extension Stage {
    var label: String {
        switch self {
        case .todo: "To Do"
        case .onHold: "On Hold"
        case .done: "Done"
        }
    }

    var emptyMessage: String {
        switch self {
        case .todo: "Nothing to do"
        case .onHold: "Nothing on hold"
        case .done: "Nothing done yet"
        }
    }
}

// MARK: - Hover controls

/// Buttons under the one-line strip (decision #78): `(+)` at the left, where the cards start, and `(⌃)`
/// in the middle, which tucks the strip into the ⌄ pill. Expanded has none: it has "+ Add a card", and
/// Esc or a click elsewhere collapses it.
private struct HoverControls: View {
    let shortcutLabel: String
    let actions: StripActions

    var body: some View {
        ZStack {
            PillButton(symbol: "chevron.up", help: "Tuck away", size: .main, action: actions.tuck)
            PillButton(symbol: "plus", help: "New card (\(shortcutLabel))", size: .main, action: actions.startDraft)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 4)
        }
        .frame(width: StripView.width)
    }
}

/// The strip tucked away: a small ⌄ pill under the menu bar. Click it to see the one-line strip again.
private struct TuckedPill: View {
    let expand: () -> Void

    var body: some View {
        Button(action: expand) {
            Image(systemName: "chevron.down")
                .font(.system(size: 7, weight: .bold))
                .foregroundStyle(.white.opacity(0.95))
                .frame(width: 30, height: 11)
                .contentShape(Rectangle()) // the whole pill, corners too: it's small
        }
        .buttonStyle(.plain)
        // Solid grey with a thin light rim, like Wispr Flow's pill; no dark outline (decision #78).
        .background(Color(white: 0.42).opacity(0.92), in: Capsule())
        .overlay { Capsule().strokeBorder(Color.white.opacity(0.55), lineWidth: 1) }
        .help("Show the strip")
        .accessibilityLabel("Show the strip")
    }
}

private struct PillButton: View {
    enum Size { case main, side }

    let symbol: String
    let help: String
    let size: Size
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size == .main ? 9 : 8, weight: .semibold))
                .frame(width: size == .main ? 28 : 22, height: size == .main ? 15 : 13)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .background(.regularMaterial, in: Capsule())
        .overlay { Capsule().strokeBorder(Color.primary.opacity(size == .main ? 0.14 : 0.08)) }
        .help(help)
        .accessibilityLabel(help)
    }
}

// MARK: - Card icons with an instant hint

/// A small icon after a card's title. Hovering it puts `hint` in the row at once (decision #72).
private struct HintIcon: View {
    let symbol: String
    /// Nil: the quiet tertiary gray. Orange: a late repeat card (decision #69).
    let color: Color?
    let hint: String
    let spoken: String
    @Binding var shown: String?

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 10, weight: symbol == "repeat" ? .semibold : .regular))
            .foregroundStyle(color.map { AnyShapeStyle($0) } ?? (shown == hint ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tertiary)))
            .padding(5)                 // a bigger target than the 10 pt glyph
            .contentShape(Rectangle())
            .padding(-5)
            .onHover { if $0 { shown = hint } }
            .accessibilityLabel(spoken)
    }
}
