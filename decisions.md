# Decisions

Append-only. Never edit or delete an entry. To change a decision, add a new entry that supersedes it and reference the old number.

Format: **#. Date — Decision.** Why. *(Source: user / proposed)*

"user" means it came from the interview. "proposed" means Claude filled a gap; the user can overturn it with a new entry.

---

**1. 2026-12-10 — Native macOS app in Swift (SwiftUI + AppKit), no third-party dependencies.**
Floating over full-screen apps, global hotkeys, and launch at login are native macOS features. Native is small, fast, and feels part of the system. *(user)*

**2. 2026-12-10 — Current task = first ticket in To Do. No separate "Now" flag.**
One less concept. Changing focus is just a drag to the top. *(user)*

**3. 2026-12-10 — Global shortcut is Option+Space, not Cmd+N.**
Cmd+N means "New" in nearly every app; taking it globally would break them. Option+Space is rarely used. Trade-off: it types a non-breaking space in some apps, which this shortcut will take over. *(user)*

**4. 2026-12-10 — Three stages: To Do, On Hold, Done.**
The minimum that covers "doing", "parked", and "finished". *(user)*

**5. 2026-12-10 — Expand shows 5 tickets stacked vertically, with To Do | On Hold | Done tabs at the bottom. To Do is selected by default.**
On Hold and Done are only reachable by expanding and switching tabs, keeping the default view focused on what's next. *(user)*

**6. 2026-12-10 — Drag-down "peek" also exists, separate from the Expand button.**
Drag shows as many tickets as the chosen height; Expand jumps to the 5-row view. *(user)*

**7. 2026-12-10 — Move to On Hold / To Do via right-click menu only.**
Keeps tickets visually clean; no extra hover buttons. *(user)*

**8. 2026-12-10 — Done tickets are kept forever, newest first.**
Simplest; a record of what got done. *(user)*

**9. 2026-12-10 — A ticket is a title plus an optional note.**
Title for glancing, note for detail when needed. *(user)*

**10. 2026-12-10 — Strip is always visible, on all desktops and over full-screen apps, with "Hide for an Hour" in the strip's right-click menu and the menu bar.**
The point is to never lose sight of the current task; the snooze covers screen sharing and presentations. *(user)*

**11. 2026-12-10 — Main screen only (the one with the menu bar).**
Predictable location. *(user)*

**12. 2026-12-10 — Clicking a ticket opens its note panel. New tickets come from the + button that appears on hover under the Expand button, or Option+Space.**
Click = look closer; + = add. *(user)*

**13. 2026-12-10 — Data is stored only on this Mac, in one JSON file.**
No account, no cloud, works offline. JSON is human-readable and easy to back up. *(user: local only; proposed: JSON over a database)*

**14. 2026-12-10 — New tickets go to the bottom of To Do.**
Capturing a thought must not hijack your current task. *(user)*

**15. 2026-12-10 — Delete via right-click, no confirmation, Cmd+Z to undo.**
Fast, and mistakes are recoverable. *(user)*

**16. 2026-12-10 — Menu bar icon + launch at login. No Dock icon.**
It's a background utility. The menu bar gives a home for Hide, Launch at Login, and Quit. *(user)*

**17. 2026-12-10 — Unchecking a Done ticket sends it to the bottom of To Do.**
Same rule as any ticket returning to the queue. *(user)*

**18. 2026-12-10 — Stage and order are stored as three ordered arrays, not as fields on the ticket.**
Makes invalid states (duplicate positions, a ticket in two stages) impossible to store. *(proposed)*

**19. 2026-12-10 — A draft that has text is saved when you click away; Esc discards it. An empty draft always disappears.**
Your spec says the empty ticket disappears on click-away. For a draft with text, saving protects a typed thought from a stray click. *(proposed)*

**20. 2026-12-10 — The strip stays at the size you left it; it doesn't auto-collapse on click-away.**
It's a glanceable reference, not a popup. *(proposed)*

**21. 2026-12-10 — Stage tabs appear whenever the strip shows more than one line (peek or expanded).**
One consistent rule for when tabs are visible. *(proposed)*

**22. 2026-12-10 — Moves between stages land at the bottom of the target, except Complete, which lands at the top of Done.**
Bottom = "back in the queue"; Done is sorted by completion time. *(proposed, consistent with #14 and #17)*

**23. 2026-12-10 — Shortcut is fixed in v1 (no settings window).**
Avoids building a settings screen. Revisit if Option+Space clashes with something you use. *(proposed)*

**24. 2026-12-10 — Minimum macOS 14 (Sonoma).**
Allows the modern `@Observable` SwiftUI model and `SMAppService` for launch at login. *(proposed)*

**25. 2026-12-10 — Supersedes #21. Stage tabs appear only in Expanded mode (after clicking the Expand icon). Peek (drag-down) shows To Do tickets only, with no tabs.**
Expand is the one deliberate way to reach On Hold and Done; drag-down is just "see what's next". *(user)*

**26. 2026-12-10 — Clarifies #20. The strip doesn't collapse on click-away, but clicking the Collapse icon (bottom middle) always returns it to the one-line strip, from Expanded or Peek.**
Stays open as a reference, one click to put it away. *(user)*

**27. 2026-12-10 — Supersedes #23. The global shortcut can be changed. Default stays Option+Space. Changed from the menu bar: "Change Shortcut…".**
The user wants control over the key; a one-field shortcut recorder is the only setting, not a full settings window. *(user: changeable; proposed: menu bar placement, single recorder)*

**28. 2026-12-10 — In Peek (drag-down), hovering shows both Collapse ⌃ and Expand ⌄ side by side at the bottom middle, with + under them.**
One click either way: back to one line, or on to Expanded with tabs. *(user)*

**29. 2026-12-10 — Use SwiftUI `.onHover` for hover in the strip; no AppKit tracking-area fallback.**
The Step 0 spike showed SwiftUI hover fires in the non-activating panel while other apps are frontmost, so the extra AppKit layer isn't needed. *(proposed, verified by spike)*

**30. 2026-12-10 — Code is a Swift package at the repo root: `SimpleTasksCore` (data, rules, saving, undo; no UI) plus its tests. The app target is added in Step 2.**
Keeps the rules testable with `swift test`, with no window or Xcode project needed. *(proposed)*

**31. 2026-12-10 — Undo works by restoring a snapshot of the whole board taken before the action.**
The board is a small value type, so snapshots are cheap, and undo can never drift out of sync with the rules. Title and note typing use the text field's own undo instead. *(proposed)*

**32. 2026-12-10 — Timestamps are stored to the whole second.**
That's what ISO 8601 in tasks.json keeps, so a reloaded ticket is identical to the one in memory. *(proposed)*

**33. 2026-12-10 — A tasks.json that breaks the rules (duplicate ids, empty title, wrong completedAt) or comes from a newer version is treated like a corrupt file: moved aside, never overwritten.**
Loading bad data would break the app later in confusing ways. Moving it aside keeps it recoverable. *(proposed)*

**34. 2026-12-10 — After Enter, the fresh draft's placeholder confirms what was saved: *Added "X" · next task…*.**
New tickets go to the bottom of To Do (#14), so without this you'd see no sign the ticket was saved. *(proposed, verified on screen)*

**35. 2026-12-10 — Clicking the checkbox or + never takes the keyboard from your app; only the draft field does. Clicks work on the first try while another app is in front.**
The strip should never interrupt what you're doing. (`becomesKeyOnlyIfNeeded` + first-mouse hosting view.) *(proposed, verified on screen)*

**36. 2026-12-10 — A ticked checkbox shows the tick for ~0.25 s before the ticket moves to Done.**
Gives visible confirmation that the click registered. *(proposed, verified on screen)*

**37. 2026-12-10 — Esc or Enter on an empty draft hands the keyboard back to the app you were in.**
Capture should feel like it never left your app. *(proposed, verified on screen)*

**38. 2026-12-10 — Supersedes the layout in #12 and #28. The hover buttons are one joined pill under the strip, bottom middle: `⌄ | +` when collapsed, `⌃ | ⌄ | +` in Peek, `⌃ | +` in Expanded.**
Stacked separate buttons felt too far apart; one pill keeps Expand right next to +. *(user)*

**39. 2026-12-10 — Supersedes #38. The hover buttons are separate, in one row under the strip: Collapse ⌃ on the left, + in the middle as the main (slightly larger) button, Expand ⌄ on the right. A button that doesn't apply is hidden but keeps its space, so + never moves off center.**
+ is the action you use most; Collapse and Expand sit on either side of it. *(user)*

**40. 2026-12-10 — Supersedes #6, #28, #39 and the Peek parts of #25 and #26. No drag-down "Peek" and no drag-to-resize at all. The strip is either one line or Expanded (5 rows, scroll for more, tabs). Hover buttons: `(+) (⌄)` when collapsed, `(+) (⌃)` when expanded, + on the left as the main button, the pair centered under the strip.**
Expand + scroll already covers seeing more; dragging added a mode and a gesture without adding value. Simpler. *(user)*

**41. 2026-12-10 — Esc collapses the strip. It also discards an open new-card field and gives the keyboard back to your app, so one press puts the strip away. Supersedes the keyboard part of #35 for Expanded: while the strip is Expanded, any click on it gives it the keyboard, so Esc and ⌘Z always reach it. Collapsed is unchanged: the checkbox and + never take the keyboard.**
Esc can only reach the strip when it has the keyboard; without this it would collapse the strip sometimes and not others. In Expanded you're working in the strip, so taking the keyboard is expected. *(user)*

**42. 2026-12-10 — "Ticket" is renamed "card" everywhere: docs, glossary, and code (`Card`, `CardStore`). Earlier entries in this file keep the old word.**
Card is the word the user thinks in. *(user)*

**43. 2026-12-10 — Cards get a soft hover highlight. Reordering uses a custom drag instead of the system list drag: the card lifts and follows the mouse, the others spring out of its way, and it settles into its slot on release.**
The system list drag showed no motion and took the keyboard. The custom drag is simple and doesn't take the keyboard by itself. *(user asked for motion; proposed: how)*

**44. 2026-12-10 — Clicking a card opens its note panel under it and gives the strip the keyboard, with the cursor in the note. Clicking the card again, clicking elsewhere, Esc, switching tabs, collapsing, or starting a new card closes it; typing is saved as you go and written to disk when it closes. While a note is open, dragging is off and the expanded list grows to fit the panel.**
You click a card to read or write in it, so the keyboard should be there. Turning off drag avoids grabbing a card by accident while editing. *(proposed)*

**45. 2026-12-10 — The strip window handles ⌘X ⌘C ⌘V ⌘A and text undo itself.**
These normally come from the Edit menu, and this app has no menu bar, so without this, copy and paste didn't work in the new-card field or in notes. *(proposed; bug found while building notes)*

**46. 2026-12-10 — Clicking empty space on the strip (below the cards, around the tabs) closes an open note. Typing is already saved as you go; closing writes it to disk straight away. Clicks inside the note panel keep it open.**
Clicking "nowhere" on the strip should mean "done with this note". *(user)*

**47. 2026-12-10 — Supersedes the strip right-click menu in #10 and ui-design §8. Quit and Hide for an Hour live in a ⋮ (vertical three-dot) menu at the right end of the tab bar, Expanded only. Right-clicking a card shows only card actions (Move, Delete). Hide for an Hour works now; ⌥Space brings the strip back early.**
App-level actions don't belong in a card's menu. On the one-line strip, reach them by expanding (or from the menu bar icon, Step 6). *(user)*

**48. 2026-12-10 — The note panel shows only the note. While it's open, the card's own title becomes editable in its row, so the title appears once.**
Showing the title in the row and again in the panel looked like a duplicate. *(user reported; proposed: how)*

**49. 2026-12-10 — SimpleTasks ships as SimpleTasks.app built by `scripts/build-app.sh` (release build, Info.plist with LSUIElement, ad-hoc signature) and installed to /Applications with `--install`. Bundle id `local.simpletasks.SimpleTasks`. Only one copy runs: a second launch quits itself.**
Launch at login (SMAppService) only works from an app bundle, and running from a terminal tab kept producing duplicate or stale strips. Pulled forward from Step 7. *(proposed)*

**50. 2026-12-10 — "Change Shortcut…" opens a popover under the menu bar icon. While it's open the app takes the keyboard, the current shortcut is paused, and the next key press with ⌘, ⌥ or ⌃ becomes the new shortcut. If macOS refuses it, the old one stays. Esc or Cancel leaves it unchanged; "Reset to ⌥Space" restores the default.**
Matches ui-design → Change Shortcut. A shortcut already used by macOS itself (e.g. ⌘Space) may be accepted but never fire; there's no reliable way to detect that. *(proposed)*

**51. 2026-12-10 — The strip is 357 pt wide (15% narrower than 420).**
420 felt a bit too long across the top of the screen. *(user)*

**52. 2026-12-10 — The To Do list in Expanded ends with a "+ Add a card" row. Clicking it turns the row into the new-card field in place; after Enter, a fresh field appears there. In Expanded, ⌥Space and + also open the field there instead of under the list. Not shown in On Hold or Done, since new cards always go to To Do.**
A visible place to add a card where the list ends, like other card boards. *(user)*

**53. 2026-12-10 — Supersedes #51. The strip is 350 pt wide.**
*(user)*

**54. 2026-12-10 — "+ Add a card" is a quiet gray (brighter on hover). The new-card field's placeholder says "New card…".**
It's a secondary action and shouldn't compete with the cards; "card" matches #42. *(user: gray; proposed: placeholder wording)*

**55. 2026-12-10 — Clicking empty space on the strip also closes an open new-card field, by the click-away rule: an empty field disappears, typed text is saved.**
Same as clicking outside the strip (#19), so a stray click never loses a typed thought. *(user: cancel by clicking empty space; proposed: keep typed text)*

**56. 2026-12-10 — Supersedes the Expand button in #40. Clicking the one-line strip (the card, or "Nothing to do") expands it. There's no Expand button: hover shows `(+)` when collapsed, `(+) (⌃)` when expanded. Notes open only from the expanded list.**
The strip itself is the obvious thing to click to see more. *(user)*

**57. 2026-12-10 — Supersedes the title-editing part of #48. Rename a card by double-clicking its title in Expanded, or Right-click → Rename. The title becomes editable in place; Enter or clicking away keeps it, Esc restores the old title (Esc only cancels the rename, it doesn't collapse). The note panel no longer makes the title editable.**
A single click is for the note; renaming is rarer, so it gets the familiar Finder-style double-click. Trade-off: a single click waits ~¼ s to rule out a double-click. *(user chose from options)*

**58. 2026-12-10 — While dragging a card in Expanded, the To Do / On Hold / Done tabs are drop targets: the tab under the mouse lights up and the card fades. Dropping moves the card there (Done completes it). Cards in Done can be dragged to To Do or On Hold, though Done still can't be reordered.**
Moving by drag as well as by right-click. *(user asked; proposed: tabs as targets)*

**59. 2026-12-10 — Clicking a card toggles its note: the first click opens it, the next click closes it.**
*(user)*

**60. 2026-12-10 — Supersedes the motion in #43. While dragged, a card floats above the whole strip (so the list doesn't clip it), tilted ~2.5°, slightly larger, with a deeper shadow, following the mouse in both directions. A soft dashed slot stays in the list and springs to the landing position. Release in the list: the card straightens and settles into the slot. Over a tab it shrinks a little; released there, it shrinks into the tab and fades, the tab pops, and the list closes the gap. Dropping on Done completes the card immediately (no separate tick).**
Make dragging feel like a polished card app (Trello-like), with the same quiet look as the rest of the strip. *(user asked; proposed: the motion)*

**61. 2026-12-10 — Tuning #60: over a tab the dragged card shrinks to half size, around the mouse pointer, so it sits on the tab; on drop it shrinks the rest of the way into the tab. The window shadow is redrawn as the card moves.**
The first version shrank too little to read as "going in", and macOS kept a stale shadow outline that showed as a grey line under the card. *(user reported)*

**62. 2026-12-10 — While a card is dragged, the strip's window gets invisible extra room (48 pt below, 24 pt each side) so the floating card's shadow fades out instead of being cut off at the window edge.**
The remaining grey line (#61) was the card's own shadow clipped by the window, not the window shadow. *(user reported)*

**63. 2026-12-10 — While a card is dragged, the system window shadow is switched off and the strip draws its own soft shadow; it switches back on when the card is dropped.**
macOS builds a window's shadow from the outline of everything visible in it; the dragged card's soft shadow became part of that outline and macOS traced it with a hard line (#61, #62 didn't fix it). *(user reported)*

**64. 2026-12-10 — App icon: a soft dark-grey rounded square with one card on it (an empty checkbox and a short title line), echoing the one-line strip. Drawn in code by `scripts/make-icon.swift`; `scripts/make-icon.sh` regenerates `Resources/AppIcon.icns`, which the build copies into the app.**
So SimpleTasks is easy to find in Applications, Spotlight and Launchpad. Drawing it in code keeps it crisp at every size and easy to change. Pulled forward from Step 7. *(user approved the proposed design)*

**65. 2026-12-10 — A card in On Hold can have a return date. Right-click → Hold until ▸ (Tomorrow, In 3 days, Next Monday, In 1 week, In 1 month, Pick a date…) sets it. On that day, at the start of the day, the card moves to the top of To Do. Move to On Hold and dropping on the On Hold tab still hold with no date, until you move the card yourself. If the task is still blocked, you hold it again yourself.**
Held cards were forgotten. The top of To Do, because the strip shows only the first card: at the bottom it would be forgotten again. *(user: return date, optional; proposed: menu presets, top of To Do, start of the day)*

**66. 2026-12-10 — The return date is not written on the card. A held card with a return date shows a faint `clock.arrow.circlepath` icon after the title, like the note icon. Hover it to see "Back to To Do: Mon, Dec 14".**
Keeps the list quiet; the date is there when you want it. *(user)*

**67. 2026-12-10 — Repeating tasks are repeat rules, kept apart from cards in a fourth tab, ↻ (icon only, no count), after Done. A rule has a title, a note and a schedule: every N days / weeks / months, on a weekday or a day of the month. On each scheduled day it makes a new card at the top of To Do; the completed card stays in Done. Repeat cards show a faint ↻.**
Upcoming repeats must not mix with held cards in On Hold. *(user: separate place; proposed: tab, icon-only, form)*

**68. 2026-12-10 — The repeat schedule never moves. Completing a card early or late doesn't change the next date: every Monday is always Monday.**
Counting from the completion day shifted weekly and monthly tasks after one late week. *(user)*

**69. 2026-12-10 — A rule makes a card on every scheduled day, even when an older card from it is still open (one card per missed day, also after the Mac was off). An open card with a newer card from the same rule is late: its ↻ is orange, and its tooltip says "Late: for Mon, Dec 7". Late is calculated, never stored.**
Each occurrence is real work (rent must be paid every month). The color tells the copies apart with no extra text. *(user: always a new card; proposed: orange icon)*

**70. 2026-12-10 — Supersedes the menu part of #65. In To Do, one right-click item, Move to On Hold ▸, opens a submenu: "On Hold" (no date), then a "Hold Until" section: Tomorrow, 3 Days From Now, Next Monday, 1 Week From Now, 1 Month From Now, Pick a Date…. In On Hold, Change Return Date ▸ has No Return Date and the same Hold Until section.**
Two separate items ("Move to On Hold" and "Hold until") for one action was too much. *(user: To Do submenu and wording; proposed: the On Hold submenu)*

**71. 2026-12-10 — Pick a Date… uses a calendar drawn to match the strip, not the AppKit calendar. Clicking a day holds the card at once; no Hold or Cancel buttons. It always shows 6 weeks; today is in the accent color; days up to today are dimmed; hovering shows the date in the footer.**
The AppKit calendar had its own box, small arrows and sat off center in the popover. *(user reported; proposed: the design)*

**72. 2026-12-10 — Supersedes the tooltip part of #66. Hovering the return icon shows "Back Mon, Dec 14" at once, in small gray text at the right end of the row. It stays until the mouse leaves the row. The icon has a larger hover area than its 10 pt glyph.**
The system tooltip took about a second and often didn't appear, because the strip is a window that never becomes active. *(user reported; proposed: inline hint)*

**73. 2026-12-10 — Repeat details settled while building Step 9: a monthly rule stores its day of the month (`dayOfMonth`) apart from `startDate`, so "the 31st" stays the 31st. The repeat form saves on Enter or click-away and Esc closes it without saving (the note panel has no cancel, but a schedule is easy to get wrong). A new repeat starts as every 1 week on today's weekday. Editing a rule without touching its schedule fields keeps its dates exactly. Repeat-card hints work like the return icon (#72).**
*(proposed)*

**74. 2026-12-10 — Supersedes #20 and the click-away part of #26. A click in another app or on the desktop collapses the expanded strip, by the click-away rules (typed text saved, empty new-card field dropped, open calendar closed). Clicks in the strip's own menus and popovers don't count. ⌘Tab and changing desktops don't collapse it. The strip always starts collapsed; the remembered `stripMode` setting is removed. No pin button.**
Collapsing on an outside click is what people expect from a floating panel. Trade-off: you can't keep the list open as a reference while you work in another app. Clicks are seen with a global mouse monitor, which needs no permission. *(user: collapse on click-away, no pin; proposed: exceptions and always-collapsed start)*

**75. 2026-12-10 — After a new card starts, the strip checks three times in the first 0.3 s that the cursor is in the new-card field, and asks for focus again if not.**
Bug: after clicking + the field opened without the cursor, so you had to click it before typing (⌥Space worked). A log showed the strip had the keyboard but the field didn't: the click's end handed the keyboard to the window itself. Confirmed fixed with the same log. *(user reported; proposed: fix)*

**76. 2026-12-11 — While dragging a card in To Do or On Hold, holding it near the top or bottom edge of the list (or past it) scrolls the list, faster the closer to the edge (up to ~9 pt per frame). Over a tab it doesn't scroll. The landing slot accounts for the scroll, so a card can go from the very bottom to the very top in one drag.**
Without it a card could only move within the 5 visible rows. *(user reported)*

**77. 2026-12-11 — A card started with the new-card shortcut (⌥Space by default) goes to the top of To Do, so it becomes the current task. Several in a row with Enter keep their typed order at the top. In Expanded the new-card field shows at the top of the list, where the card will land. + and "+ Add a card" still add at the end.**
The shortcut is for "this just came up", which is usually what to do next. *(user)*

**78. 2026-12-12 — Supersedes the button layout in #40 and #56. The hover buttons sit under the strip with **+** at the left (where the cards start) and **⌃** in the middle. On the one-line strip, ⌃ tucks the strip into a small ⌄ pill under the menu bar (30 × 11 pt, Wispr Flow–sized and –styled: solid grey, thin light rim, white ⌄, no window shadow); the hover buttons are small pills too (28 × 15 pt); clicking the pill brings the one-line strip back. Expanded has no hover buttons: it has "+ Add a card", and Esc or a click elsewhere collapses it. While tucked: no hover buttons, Esc leaves it tucked, the new-card shortcut brings the strip back with the new-card field open. Like Expanded, Tucked isn't remembered: the strip always starts as one line.**
The one-line strip covered browser tabs under it. Tucking it away is one click, and the pill keeps it one click from coming back. *(user: + left, ⌃ middle, ⌄ pill like Wispr Flow's, no buttons in Expanded; proposed: Esc, shortcut, not remembered)*

**79. 2026-12-12 — When the strip gives the keyboard back (Esc, Enter on a new card, tucking), it goes to the app in front now, not the app that was in front when the strip last took the keyboard.**
The strip never becomes the active app, so the app in front is the one you're using. Activating the remembered one switched you to an app you'd left. *(user reported)*

**80. 2026-12-14 — The strip takes the keyboard as soon as it expands, instead of on the first click inside it (#41 unchanged otherwise).**
Bug: right after expanding, the first try to drag a card didn't pick it up; the second worked. The first press made the strip key, and becoming key mid-press cancelled the drag. *(user reported; proposed: fix)*
