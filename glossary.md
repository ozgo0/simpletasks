# Glossary

Plain-language meaning of every word used in the specs and in the code. If the code uses a different name, it is listed in `code:`.

## Things (entities)

**Card**
One task. Has a title (one line) and an optional note. Lives in exactly one stage at a time.
`code: Card`

**Title**
The single line of text that describes a card. Cannot be empty; a card with an empty title is never saved.

**Note**
Optional free text attached to a card, for detail. Opened by clicking the card in Expanded.

**Stage**
One of the three lists a card can be in: **To Do**, **On Hold**, **Done**. Each stage is ordered.
`code: Stage` (`.todo`, `.onHold`, `.done`)

**To Do**
Cards you intend to do, in the order you intend to do them.

**On Hold**
Cards parked for now: blocked, waiting on someone, or not now. Not shown in the one-line view.

**Done**
Completed cards, newest first. Kept forever.

**Return date**
The day a held card goes back to the top of To Do by itself. Optional: a card moved to On Hold the normal way has none and stays until you move it. Not written on the card; hover the return icon to see it.
`code: Card.wakeAt`

**Return icon**
A faint clock with an arrow going back (`clock.arrow.circlepath`) after the title of a held card that has a return date.

**Repeat rule**
A schedule that makes a new card on each scheduled day, for example "Pay the rent, monthly on the 1st". A rule is not a card: it is never in To Do, On Hold or Done. The schedule never moves when you complete a card early or late.
`code: RepeatRule`

**Repeats tab (↻)**
The fourth tab, an icon only, after Done. Lists the repeat rules with their next date. Expanded only.

**Repeat card**
A card that a repeat rule made. Shows a faint ↻ after the title; hover it to see the day the card is for.
`code: Card.repeatID, Card.dueDate`

**Late**
A repeat card that is still open (To Do or On Hold) when a newer card from the same rule exists. Its ↻ is orange. Calculated, never stored.

**Current task**
The first card in To Do. This is what the one-line strip shows. There is no separate "now" flag: to change your current task, drag another card to the top.

## The window

**Strip**
The app's only window: a thin floating bar at the top center of the main screen, always on top, visible on every desktop and over full-screen apps.

**Collapsed**
The strip showing one line: the current task.

**Expanded**
The strip after you click the one-line strip: 5 cards visible, scrollable, ending with **+ Add a card**, with the stage tabs at the bottom.

**Stage tabs**
The `To Do | On Hold | Done` switcher at the bottom of the strip, shown **only in Expanded**. To Do is selected by default.

**Tucked**
The strip shrunk into a small ⌄ pill under the menu bar, so it doesn't cover what's under it. Click the pill to see the one-line strip again (decision #78).

**Collapse button (⌃)**
Shown on hover under the middle of the one-line strip. Tucks the strip into the pill. Expanded has no hover buttons; Esc or a click elsewhere returns it to one line. The strip also collapses when you click in another app (decision #74). (There's no Expand button: click the one-line strip.)

**Add button (+)**
Shown on hover under the left end of the strip. Starts a new card.

**Draft card**
A new, empty card input waiting for you to type. Becomes a real card on Enter if it has text. Disappears if you click elsewhere while it is empty, or press Esc.

**Note panel**
The area that opens under a card when you click it, where you read or edit its title and note.

## Actions

**Capture**
Creating a card: Option+Space, or hover + click **+**. New cards go to the bottom of To Do.

**Complete**
Clicking a card's checkbox. Moves it to the top of Done.

**Reopen**
Unchecking a card in Done. Moves it to the bottom of To Do.

**Hold / Unhold**
Right-click → Move to On Hold ▸ On Hold / Move to To Do, or drag the card onto a tab. Goes to the bottom of the target stage. Holding this way sets no return date.

**Hold until**
Right-click → Move to On Hold ▸, then an item under **Hold Until** (Tomorrow, 3 Days From Now, Next Monday, 1 Week From Now, 1 Month From Now, Pick a Date…). Holds the card with a return date. In On Hold, Right-click → Change Return Date ▸.

**Return**
On its return date, a held card moves by itself to the top of To Do and becomes the current task.

**Repeat…**
Right-click a card → Repeat…, or **+ Add a repeat** in the ↻ tab. Makes a repeat rule.

**Rename**
Double-click a card's title in Expanded, or Right-click → Rename. Edit in place; Enter keeps it, Esc restores the old title.

**Reorder**
In Expanded, drag a card up or down within To Do or On Hold. It lifts and the others slide out of its way.

**Delete**
Right-click → Delete. No confirmation. Cmd+Z undoes.

**Esc**
Discards an open new card, collapses the strip, and gives the keyboard back to your app.

**Snooze (Hide for an hour)**
Hides the strip for 60 minutes. Available from the ⋮ menu on the tab bar and from the menu bar icon. Option+Space or "Show now" brings it back early.

**Global shortcut**
Option+Space by default; changeable from the menu bar (Change Shortcut…). Works from any app. Shows the strip (even if snoozed) and starts a draft card.
