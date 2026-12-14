# Roadmap

Build order for v1. Each step ends with something you can run and try. Riskiest parts first, so surprises show up early.

## Step 0: Spike the window (risk check) ✅ done 2026-12-10
Prove the hard platform parts before building features. Code: `Spike/` (throwaway).
- [x] Borderless non-activating `NSPanel` at top center of the main screen, under the menu bar/notch
- [x] Stays visible on every desktop and over a full-screen app
- [x] Hover is detected while another app is active
- [x] Panel can take keyboard input without taking frontmost status from your app; clicking another app returns focus
- [x] Option+Space registered globally

**Done when:** a blank strip floats over a full-screen Safari, and Option+Space puts a cursor in it.

**Findings:**
- SwiftUI `.onHover` fires inside the non-activating panel while another app is frontmost; the extra AppKit tracking area isn't needed.
- Size the panel from `NSHostingView.intrinsicContentSize` after `layoutSubtreeIfNeeded()`, then re-pin the top edge; `fittingSize` on a wrapper view returned 0×0.
- Carbon `RegisterEventHotKey` works with no Accessibility prompt.
- Draft rules work as specified: Enter saves and keeps a fresh draft open; click-away saves typed text and drops an empty draft.

## Step 1: Data and persistence ✅ done 2026-12-10
Code: `Sources/SimpleTasksCore/`, tests: `Tests/SimpleTasksCoreTests/` (run `swift test`).
- [x] `Card` model and `CardStore` with the three ordered lists
- [x] All transitions from [data-model.md](data-model.md), enforcing the invariants
- [x] Load/save `tasks.json` (atomic write, corrupt-file backup, debounced typing)
- [x] Unit tests for every transition and invariant (40 tests passing)
- [x] Undo/redo for add, complete, reopen, move, reorder, delete (pulled forward from Step 4; the menu wiring stays in Step 4)

**Done when:** tests pass and data survives quitting and relaunching.

## Step 2: Collapsed strip + capture ✅ done 2026-12-10
Code: `Sources/SimpleTasks/`. Run: `swift run SimpleTasks`.
- [x] One-line view showing the current task, empty state
- [x] Draft row: Option+Space and hover **+**
- [x] Enter saves and opens the next draft; Esc / click-away rules
- [x] Checkbox completes the current task; the next one appears
- [x] Right-click strip → Quit SimpleTasks (Hide for an Hour comes in Step 6)

**Done when:** you can capture tasks from any app and work through them one by one. *This is the first version worth using daily.*

## Step 3: Expand and tabs ✅ done 2026-12-10
- [x] Hover controls: `(+)` collapsed, `(+) (⌃)` expanded; click the one-line strip to expand (decision #56)
- [x] Expanded mode: 5 rows, scrolling, To Do | On Hold | Done tabs with counts (tabs only here)
- [x] Collapse ⌃ returns to one line; no auto-collapse on click-away; mode remembered across launches (changed by decision #74: collapses on outside clicks, always starts collapsed)
- ~~Peek mode (drag the bottom edge)~~ dropped, decision #40

## Step 4: Organize ✅ done 2026-12-10
- [x] Drag to reorder in To Do and On Hold: card lifts, others slide aside (decision #43)
- [x] Hover highlight on cards
- [x] Right-click card menu: Move to On Hold / To Do, Delete
- [x] Uncheck in Done → bottom of To Do (done in Step 3)
- [x] Undo/Redo (⌘Z / ⇧⌘Z) while the strip has the keyboard
- [x] Esc collapses the strip and gives the keyboard back (decision #41)

## Step 5: Notes ✅ done 2026-12-10
- [x] Click a card → note panel under it; title editable in place, note autosaves (decisions #44, #48)
- [x] Note indicator (≡) on cards with notes
- [x] Click empty strip space, the card again, elsewhere, or Esc to close (decision #46)
- [x] ⌘X ⌘C ⌘V ⌘A work in text fields (decision #45)
- [x] ⋮ menu on the tab bar: Hide for an Hour, Quit (decision #47)

## Step 6: Menu bar, snooze, login ✅ done 2026-12-10
- [x] Menu bar icon and menu (Hide/Show Now, shortcut, Change Shortcut…, Launch at Login, Quit)
- [x] Hide for an Hour from the ⋮ menu, auto-return after 60 min, ⌥Space brings it back (done in Step 5)
- [x] Hide for an Hour / Show Now in the menu bar
- [x] Change Shortcut… popover: record, validate, swap safely, reset to ⌥Space
- [x] Launch at Login (on by default)
- [x] No Dock icon (`LSUIElement`)
- [x] Runs as SimpleTasks.app from /Applications (`scripts/build-app.sh --install`), one copy only (pulled from Step 7)

## Step 7: Polish and ship to yourself
- [x] Animations (hover, drag, drop, expand) and VoiceOver labels
- [ ] Check light mode (built on system materials; only tried in dark so far)
- [ ] Check reposition on display changes (built: re-centers when screens change; not tried with an external display)
- [x] App icon (decision #64; done in Step 6)
- [x] Build a signed `.app`, put it in /Applications (done in Step 6)

**Done when:** you've used it for a week and nothing annoys you.

## Step 8: Hold until (return date) ✅ done 2026-12-10

Spec: data-model.md (`wakeAt`), ui-design §8 and §11, decisions #65, #66.

- [x] `Card.wakeAt`, `tasks.json` version 2 (v1 files still load)
- [x] Hold until / Clear return date transitions, invariant 5, undo; tests
- [x] Return check at launch, on Mac wake and at midnight; returned cards go to the top of To Do; tests with a fake clock
- [x] Right-click → Move to On Hold ▸ submenu (decision #70) and the Pick a Date… popover
- [x] Return icon with hover tooltip

**Done when:** a card held until tomorrow is at the top of To Do the next morning, and a card held with no date stays.

## Step 9: Repeats ✅ done 2026-12-10

Spec: data-model.md (Repeat rule), ui-design §4 (Card icons) and §11, decisions #67–#69.

- [x] `RepeatRule`, `Card.repeatID` / `dueDate`, `repeats` in `tasks.json`
- [x] Schedule math (days, weeks, months, short months) and card making for every missed day; tests with a fake clock
- [x] Late calculation; tests
- [x] ↻ tab: rule list, + Add a repeat, repeat form, delete with undo
- [x] Right-click → Repeat… on a card
- [x] ↻ icon on cards, gray or orange, with hover tooltip

**Done when:** "Every Monday" makes a card each Monday, a missed Monday leaves an orange card next to the new one, and On Hold has no repeat rules in it.

## Later (only if real use asks for it)
Not planned. Each needs a decision entry before it's built.
- Clear Done / archive old Done
- iCloud sync between Macs
- Export
