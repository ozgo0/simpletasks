# UI Design

Everything the user can see and do. The guiding rule: **calm when ignored, instant when needed.** Controls appear on hover and disappear otherwise.

## Placement

- Top center of the main screen (the one with the menu bar), directly under the menu bar / notch.
- Fixed width: 350 pt (decision #53). Grows **downward only**.
- Always on top, on every desktop, over full-screen apps.
- Rounded corners, subtle translucent material (follows light/dark mode), soft shadow.

## 1. Collapsed (default)

```
                    ┌──────────────────────────────────────┐
                    │ ☐  Write Q4 report                   │
                    └──────────────────────────────────────┘
```

- One line: checkbox + title of the **current task** (top of To Do).
- Long titles are truncated with "…".
- Not interactive until hovered, except the checkbox and the title.

**Empty state** (To Do is empty):
```
                    ┌──────────────────────────────────────┐
                    │    Nothing to do · ⌥Space to add     │
                    └──────────────────────────────────────┘
```

## 2. Hover

```
                    ┌──────────────────────────────────────┐
                    │ ☐  Write Q4 report                   │
                    └──────────────────────────────────────┘
                     (+)               (⌃)      ← Add (left), Tuck away (middle)
```

- Hovering the strip reveals **+** under its left end and **⌃** under its middle (decision #78).
- **⌃ tucks the strip away** into a small ⌄ pill under the menu bar, so it doesn't cover the browser tabs under it. **Click the pill** to get the one-line strip back. Esc leaves it tucked; the new-card shortcut brings the strip back with the new-card field open. The strip always starts as one line.
- **Clicking the card** (anywhere but its checkbox) **expands the strip**. There's no Expand button (decision #56).
- Controls fade out ~0.5 s after the mouse leaves.
- There is no drag-to-resize: the strip is either one line or Expanded.

## 3. (removed)

The drag-down "Peek" view was dropped (decision #40). Expanded is the only way to see more than the current task.

## 4. Expanded (click Expand)

```
                    ┌──────────────────────────────────────┐
                    │ ☐  Write Q4 report          ← now    │
                    │ ☐  Reply to Anna                     │
                    │ ☐  Book dentist                      │
                    │ ☐  Fix login bug                     │
                    │ ☐  Buy milk                          │
                    │               ⋮                      │  ← scroll for more
                    ├──────────────────────────────────────┤
                    │   [To Do]    On Hold    Done    ↻  ⋮ │
                    └──────────────────────────────────────┘
                                                ← no hover buttons in Expanded (decision #78)
```

- 5 rows visible, scroll for more. The height is fixed.
- The last row of To Do is **+ Add a card**. Clicking it turns that row into the new-card field; after Enter, a fresh field appears there for the next card. In Expanded, ⌥Space and the + button open the field in the same place (decision #52).
- Stage tabs at the bottom. **This is the only mode with tabs.** To Do is selected by default every time it opens.
- The first To Do row is subtly highlighted as "now".
- **Esc** or a click in another app returns to the one-line strip (no Collapse button since decision #78).
- **Clicking in another app or on the desktop collapses the strip** (decision #74). Typed text is saved by the click-away rules; the app you clicked keeps the keyboard. Clicks inside the strip, its menus and its popovers (Pick a Date…, the repeat form's menus) never collapse it. ⌘Tab and changing desktops don't collapse it, since no click happens.
- The strip always starts collapsed when the app launches.

### Tabs

| Tab | Contents | Order | Checkbox |
|---|---|---|---|
| To Do | All To Do cards | Yours (drag) | Empty; click → Done |
| On Hold | Parked cards | Yours (drag) | Empty; click → Done |
| Done | Completed cards, struck through, dimmed | Newest first, fixed | Checked; uncheck → bottom of To Do |
| ↻ Repeats | Repeat rules, not cards (see §11) | Soonest next date first, fixed | None |

Each stage tab shows a count when non-zero: `To Do 7 · On Hold 2 · Done 41`. The **↻** tab is an icon only, with no count, because rules are not tasks to do (decision #67). Its tooltip says "Repeats".

### Card icons

Small, faint icons after the title, the same size as the note indicator. Hover an icon to see its details in a tooltip. They show on the one-line strip and in Expanded.

| Icon | SF Symbol | Shown when | Tooltip |
|---|---|---|---|
| ≡ | `line.3.horizontal` | The card has a note | — |
| Return | `clock.arrow.circlepath` | The card is in On Hold and has a return date | Not a tooltip: hovering the icon shows "Back Mon, Dec 14" at once, in gray at the right end of the row, until the mouse leaves the row (decision #72) |
| ↻ gray | `repeat` | The card was made by a repeat rule | Hover: "For Mon, Dec 14" in the row (decision #72) |
| ↻ **orange** | `repeat` | The card is **late**: a newer card from the same rule exists (decision #69) | Hover: "Late: for Mon, Dec 7" in orange, in the row |

- The order is ≡, then return, then ↻. A card shows only the icons that apply.
- No dates are written on the card itself (decision #66). The date is only in the tooltip.
- Orange is the system orange. It is the only extra color in the app.
- In Done, a repeat card shows a gray ↻, never orange.

## 5. Creating a card (draft)

Triggered by **Option+Space** from anywhere, or hover → **+**.

```
                    ┌──────────────────────────────────────┐
                    │ ☐  Write Q4 report                   │
                    │ ┆  New card…█                        │  ← draft, focused
                    └──────────────────────────────────────┘
```

- The strip shows (even if snoozed) and a draft row appears under the visible cards, with the cursor in it. Typing goes straight in.
- **Enter** with text → card saved at the bottom of To Do; a fresh draft opens right away for the next one.
- **Enter** on an empty draft → closes the draft.
- **Clicking anywhere else** → an empty draft disappears; a draft that has text is saved (never lose a typed thought).
- **Esc** → discards the draft, collapses the strip, and gives the keyboard back (decision #41).
- After drafting ends, the strip returns to its previous mode (collapsed stays collapsed).
- Focus returns to the app you were in.

## 6. Note panel (click a card)

In Expanded, clicking a card (any stage) opens its note panel inline, under the card. The strip grows to fit.

```
                    ┌──────────────────────────────────────┐
                    │ ☐  Reply to Anna█                    │  ← title, editable in place
                    │ ┌──────────────────────────────────┐ │
                    │ │ About the invoice from Nov.      │ │  ← note, editable
                    │ │ Ask for the PO number.           │ │
                    │ └──────────────────────────────────┘ │
                    │ ☐  Book dentist                      │
                    └──────────────────────────────────────┘
```

- Title and note are both editable here. Changes save automatically.
- Clicking the card again, clicking empty space on the strip, or clicking elsewhere closes the panel (your note is saved). **Esc** closes it and collapses the strip (decision #41).
- A single click on the card opens the note; clicking the card again closes it (decision #59).
- **Rename:** double-click the card's title (or Right-click → Rename) to edit it in place. Enter or clicking away keeps it; Esc puts the old title back (decision #57).
- Opening a note gives the strip the keyboard, with the cursor in the note.
- Clearing the title isn't saved: the old title stays until you type a new one.
- While a note is open, cards can't be dragged; the expanded list grows to fit the panel.
- Only one note panel open at a time.
- Cards with a note show a small note indicator (e.g. a faint ≡) after the title. Return and repeat icons follow it (see Card icons in §4).

## 7. Reorder (drag)

- Hovering a card shows a soft highlight.

- In Expanded, press a card and drag. The card lifts out of the list with a slight tilt, a little larger, with a deeper shadow, and follows the mouse freely (it floats above the strip, so the list never clips it). A soft dashed slot stays in the list and glides to where the card will land; the other cards slide out of its way.
- Release in the list: the card straightens and settles into the slot.
- Over another tab: the tab lights up and the card shrinks to about half, around the mouse pointer (decision #61). Release: the card shrinks into the tab and fades, the tab pops, its count updates, and the gap in the list closes (decision #60).
- Reordering works in To Do and On Hold, not in Done.
- Dropping a card at the top of To Do makes it the current task.
- **Drag to another stage:** while dragging, the To Do / On Hold / Done tabs are drop targets. The tab under the mouse lights up and the card fades; drop to move it there (Done completes it). Cards in Done can be dragged to To Do or On Hold (decision #58).
- Dropping a card on On Hold holds it with **no return date**. The ↻ tab is not a drop target.

## 8. Context menus (right-click)

**On a card:**
| In To Do | In On Hold | In Done |
|---|---|---|
| Rename | Rename | Rename |
| Move to On Hold ▸ | Move to To Do | Move to To Do |
| | Change Return Date ▸ | |
| Repeat… | Repeat… | — |
| Delete | Delete | Delete |

**Move to On Hold ▸** (To Do) is one submenu for both kinds of hold (decision #70):

```
Move to On Hold ▸   On Hold                ← no date: stays until you move it
                    ── HOLD UNTIL ──
                    Tomorrow
                    3 Days From Now
                    Next Monday
                    1 Week From Now
                    1 Month From Now
                    Pick a Date…
```

- **On Hold** holds the card with no date (decision #65). Dragging a card to the On Hold tab does the same.
- The **Hold Until** items move the card to the bottom of On Hold with that return date.

**Change Return Date ▸** (On Hold) has **No Return Date** (grayed out when the card has none), then the same **Hold Until** section. It changes the date in place.

- **Pick a Date…** opens a small calendar popover under the card (decision #71):
  - Month name with ‹ › arrows. You can't go back before tomorrow's month.
  - Always 6 weeks, so the size doesn't change between months. Days of other months are faint.
  - Today's number is in the accent color. Today and earlier days are dimmed and can't be picked.
  - The current return date, if any, is a filled accent circle. Hovering a day shows a soft circle.
  - **Clicking a day holds the card at once**, like the menu items. No Hold or Cancel button: Esc or clicking outside closes it.
  - The footer says "Pick the day it comes back", "Now: Mon, Dec 21", or, while hovering, "Back to To Do: Mon, Dec 14".
- **Repeat…** opens the repeat form (§11) with the card's title. It is not shown on a card that a rule already made. To change that rule, use the ↻ tab.

- Delete has no confirmation. **Cmd+Z** undoes it (and complete, move, reorder) while the strip has the keyboard. Delete and Move give the strip the keyboard; in Expanded, any click does.

**⋮ menu** (vertical three dots, right end of the tab bar, Expanded only):
- Hide for an Hour
- Quit SimpleTasks

Right-clicking a card shows only card actions (decision #47).

## 9. Menu bar icon

A small monochrome icon in the menu bar. Menu:

```
Hide for an Hour        (or "Show Now" while hidden)
─────────────────
New Task Shortcut: ⌥Space
Change Shortcut…
✓ Launch at Login
─────────────────
Quit SimpleTasks
```

### Change Shortcut

"Change Shortcut…" opens a small popover under the menu bar icon:

```
┌───────────────────────────────────┐
│ New task shortcut                 │
│ ┌───────────────────────────────┐ │
│ │  Press new shortcut…          │ │
│ └───────────────────────────────┘ │
│ Reset to ⌥Space          Cancel   │
└───────────────────────────────────┘
```

- Press the new key combination; it's saved and active immediately, and the popover closes.
- It must include at least one of ⌘ ⌥ ⌃ (a bare letter would fire while typing everywhere).
- If macOS refuses the combination (already taken), show "That shortcut isn't available" and keep the old one.
- Esc or Cancel leaves it unchanged. "Reset to ⌥Space" restores the default.
- This is the only setting in the app.

## 10. Hidden (snoozed)

- Strip disappears for 60 minutes, then comes back by itself.
- Option+Space or menu bar → Show Now brings it back early.

## 11. Hold until and Repeats

### Hold until (return date)

```
                    │ ☐  Renew passport            ⟲      │  ← return icon; hover: "Back to To Do: Mon, Dec 14"
                    │ ☐  Learn Spanish                     │  ← held with no date
```

- On the return date, at the start of the day, the card moves from On Hold to the **top of To Do** and becomes the current task. The return icon disappears.
- If the task is still blocked, hold it again yourself. The app never holds it again for you.
- Moving the card to To Do yourself removes its return date.

### Repeats tab (↻)

```
                    ┌──────────────────────────────────────┐
                    │ ↻  Water plants   Every 3 days  Dec 13│
                    │ ↻  Weekly report  Every Monday  Dec 14│
                    │ ↻  Pay the rent   Monthly, 1st  Jan 1 │
                    │    + Add a repeat                     │
                    ├──────────────────────────────────────┤
                    │   To Do 7   On Hold 2   Done 41  [↻] ⋮│
                    └──────────────────────────────────────┘
```

- Each row is a **rule**: title, schedule in short words, next date in gray. There is no checkbox: you can't complete a rule.
- The rows are sorted by next date, soonest first. You can't drag them.
- **+ Add a repeat** (last row, quiet gray like **+ Add a card**) opens the repeat form in place.
- Click a rule to open the repeat form under it, to change its title, note or schedule. Clicking it again or empty space saves and closes; Esc closes without saving. Changes apply to future cards only.
- Right-click a rule: **Edit**, **Delete**. Delete has no confirmation; Cmd+Z undoes it. Cards it already made stay, as normal cards.
- With no rules, the tab says "No repeats yet" and gives an example.
- The schedule text: "Every day", "Every 3 days", "Every Monday", "Every 2 weeks, Monday", "Monthly, 1st", "Every 3 months, 15th".

### Repeat form

```
                    │  Pay the rent█                        │  ← title
                    │  Every [ 1 ] [ months ▾ ]  on day [ 1 ]│
                    │  First: Jan 1                          │  ← gray, calculated
                    │ ┌──────────────────────────────────┐  │
                    │ │ Note…                            │  │
                    │ └──────────────────────────────────┘  │
```

- A new repeat starts as **Every 1 week on** today's weekday.
- **Every [N] [day(s) ▾ / week(s) ▾ / month(s) ▾]**, then one more field that depends on the unit:
  - days: **from [date]**, default today.
  - weeks: **on [weekday ▾]**, default today's weekday.
  - months: **on the [1st–31st ▾]**, default today's day of the month.
- **First card:** shows the day the first card will come. It is read-only.
- Enter in the title or the number, or clicking away (another rule, another tab, empty strip space, another app), saves. **Esc closes the form without saving** and does not collapse the strip. An empty title is not saved. A small "↩ Save   esc Cancel" hint is at the bottom right (decision #73).
- When you edit a rule and don't change its schedule fields, its dates stay exactly as they were.
- If the first day is today, the first card appears at the top of To Do at once.
- From **Right-click → Repeat…** on a card, the form opens in the ↻ tab with the card's title and note. The card stays where it is and becomes the first card of the rule.

### How repeat cards appear

- On each scheduled day, at the start of the day, the rule makes a **new card at the top of To Do**, with the rule's title and note and a gray ↻.
- The app always makes the new card, also when an older card from the same rule is still open. The older card stays where it is, and its ↻ turns **orange** (late).
- If the Mac was off for several scheduled days, the app makes one card for each day when it starts. All except the newest are orange.
- Completing a card early or late never moves the schedule (decision #68).

## Keyboard summary

| Key | Where | Does |
|---|---|---|
| ⌥ Space (changeable) | Anywhere | Show strip + new draft |
| Enter | Draft | Save, open next draft |
| Esc | Strip has the keyboard | Discard draft, collapse, give the keyboard back |
| ⌘ Z | Strip has the keyboard | Undo last change |
| ⇧ ⌘ Z | Strip has the keyboard | Redo |

## Visual style

- System font (SF Pro), 13 pt titles. No custom colors beyond the system accent for the checkbox and "now" highlight, and system orange for a late repeat icon.
- Light and dark mode follow macOS.
- Animations: short (≈150 ms) for expand/collapse, row insert/remove, and checkbox → Done.
- Accessibility: every control has a label for VoiceOver; full keyboard use of drafts and notes.
