# Data Model

Everything SimpleTasks stores, the states a card can be in, and the rules for moving between them.

## Entity: Card

| Field | Type | Required | Notes |
|---|---|---|---|
| `id` | UUID | yes | Assigned on creation, never changes |
| `title` | String | yes | One line. Trimmed. Never empty |
| `note` | String | no | Free text, empty string by default |
| `createdAt` | Date | yes | Set on creation |
| `completedAt` | Date? | no | Set when moved to Done, cleared when moved out of Done |
| `wakeAt` | Date? | no | **Return date.** Only on cards in On Hold. On this day the card goes back to the top of To Do (decision #65) |
| `repeatID` | UUID? | no | The repeat rule that made this card (decision #67) |
| `dueDate` | Date (day)? | no | The scheduled day this repeat card is for. Set if and only if `repeatID` is set |

The card has **no `stage` or `position` field**. Its stage is which list it's in, and its position is its index in that list. This makes impossible states (two cards at the same position, a card in two stages) impossible to write.

The card has **no "late" field**. Late is calculated (see [Repeat rules](#entity-repeat-rule)).

## Entity: Repeat rule

A rule is **not a card**. It is never in To Do, On Hold or Done. It lives in the `↻` Repeats tab and makes a new card on each scheduled day (decision #67).

| Field | Type | Required | Notes |
|---|---|---|---|
| `id` | UUID | yes | Assigned on creation, never changes |
| `title` | String | yes | Copied to each new card. Never empty |
| `note` | String | no | Copied to each new card |
| `every` | Int | yes | 1 or more |
| `unit` | `day` \| `week` \| `month` | yes | |
| `startDate` | Date (day) | yes | The first scheduled day. Also fixes the weekday (`week`) |
| `dayOfMonth` | Int? | `month` only | 1–31. Kept apart from `startDate` so "the 31st" stays the 31st even when the first day was Nov 30 (decision #73) |
| `nextDate` | Date (day) | yes | The next day the rule will make a card |
| `createdAt` | Date | yes | Set on creation |

### Schedule

**The schedule never moves** (decision #68). Completing a card early or late doesn't change the next date. The scheduled days are:

- `day`: `startDate`, `startDate + every` days, `+ 2 × every` days, …
- `week`: the same weekday as `startDate`, every `every` weeks.
- `month`: day `dayOfMonth` of the month, every `every` months counted from `startDate`'s month. If a month is too short (e.g. the 31st), use the last day of that month.

Examples: every 1 week from Mon Dec 14 = every Monday. Every 1 month from Jan 1 = the 1st of every month. Every 3 days from Dec 10 = Dec 10, 13, 16, 19…

### Making cards

At the start of each day (00:00 local time), and when the app starts or the Mac wakes, for every rule:

1. While `nextDate` ≤ today: make a new card (`title`, `note`, `repeatID`, `dueDate = nextDate`) at the **top of To Do**, then move `nextDate` to the next scheduled day.
2. **One card for every scheduled day, always** (decision #69). An open card from an older day does not stop a new one. If the Mac was off for 3 Mondays, 3 cards appear.
3. If more than one card appears at the same time, the newest `dueDate` is on top.

### Late

An open card (To Do or On Hold) is **late** when its `dueDate` is earlier than the rule's most recent scheduled day that is today or earlier. In plain words: a newer card from the same rule exists. Late is never stored. Cards in Done are never late.

## Storage file: `tasks.json`

Location: `~/Library/Application Support/SimpleTasks/tasks.json`

```json
{
  "version": 2,
  "todo": [
    { "id": "8F2C…", "title": "Write Q4 report", "note": "", "createdAt": "2026-12-10T09:12:00Z" },
    { "id": "5B19…", "title": "Weekly report", "note": "", "createdAt": "2026-12-14T00:00:00Z",
      "repeatID": "A41F…", "dueDate": "2026-12-14" }
  ],
  "onHold": [
    { "id": "C33E…", "title": "Renew passport", "note": "Waiting for photos", "createdAt": "2026-12-01T08:00:00Z",
      "wakeAt": "2026-12-14" },
    { "id": "D201…", "title": "Learn Spanish", "note": "", "createdAt": "2026-11-20T08:00:00Z" }
  ],
  "done": [
    { "id": "77B0…", "title": "Book dentist", "note": "", "createdAt": "2026-12-09T10:00:00Z", "completedAt": "2026-12-10T08:30:00Z" }
  ],
  "repeats": [
    { "id": "A41F…", "title": "Weekly report", "note": "", "every": 1, "unit": "week",
      "startDate": "2026-12-07", "nextDate": "2026-12-21", "createdAt": "2026-12-06T10:00:00Z" },
    { "id": "B77E…", "title": "Pay the rent", "note": "", "every": 1, "unit": "month", "dayOfMonth": 1,
      "startDate": "2027-01-01", "nextDate": "2027-01-01", "createdAt": "2026-12-10T10:00:00Z" }
  ]
}
```

- Array order **is** the display order for `todo`, `onHold` and `done`.
- `todo[0]` is the **current task**.
- `done` is ordered newest-completed first.
- `repeats` is shown soonest `nextDate` first; its array order doesn't matter.
- `version` lets future versions migrate the file. A version 1 file loads with `repeats = []` and is saved as version 2.

## Stages

| Stage | Meaning | Ordered by | Shown in one-line strip |
|---|---|---|---|
| To Do | Will do, in this order | User (drag) | First card only |
| On Hold | Parked, with or without a return date | User (drag) | No |
| Done | Finished | Completion time, newest first | No |

Repeat rules are not a stage.

## Transitions

```
            add (bottom)          rule makes a card (top)
                │                        │
                ▼                        ▼
          ┌──────────────────────────────────┐  complete (top of Done)  ┌──────────┐
          │              To Do               │ ───────────────────────▶ │   Done   │
          │                                  │ ◀─────────────────────── │          │
          └──────────────────────────────────┘  reopen (bottom of To Do)└──────────┘
             ▲            ▲         │                                       ▲
  move to    │  return    │         │ move to On Hold (bottom, no date)     │
  To Do      │  date      │         │ hold until (bottom, with date)        │
  (bottom)   │  (top)     │         ▼                                       │
           ┌──────────────────────────────────┐   complete (top of Done)    │
           │             On Hold              │ ────────────────────────────┘
           └──────────────────────────────────┘

  delete: from any stage → gone (undoable with Cmd+Z)
```

| Action | From | To | Position in target | Side effects |
|---|---|---|---|---|
| Add | — | To Do | Bottom | `createdAt = now` |
| Complete (check) | To Do, On Hold | Done | Top | `completedAt = now`, `wakeAt = nil` |
| Reopen (uncheck) | Done | To Do | Bottom | `completedAt = nil` |
| Move to On Hold | To Do, Done | On Hold | Bottom | `completedAt = nil`; no `wakeAt` |
| Hold until (date) | To Do, On Hold | On Hold | Bottom (from To Do); same place (in On Hold) | `wakeAt = date` |
| Clear return date | On Hold | same | same | `wakeAt = nil` |
| Move to To Do | On Hold, Done | To Do | Bottom | `completedAt = nil`, `wakeAt = nil` |
| **Return** (automatic) | On Hold | To Do | **Top** | On the `wakeAt` day: `wakeAt = nil` |
| **Rule makes a card** (automatic) | — | To Do | **Top** | See [Making cards](#making-cards) |
| Reorder | To Do, On Hold | same | Where dropped | `wakeAt` is kept |
| Delete | any | removed | — | Undoable |
| Edit title / note | any | same | same | On a repeat card, changes only this card, not the rule |

| Rule action | Side effects |
|---|---|
| Add a repeat | New rule. If its first day is today, a card appears at the top of To Do now |
| Make a card repeat (Right-click → Repeat…) | New rule from the card's title and note. The card stays where it is and becomes the rule's card for today (`repeatID`, `dueDate = today`); `nextDate` = the next scheduled day after today |
| Edit a rule | Changes future cards only. Cards that already exist don't change. If the schedule changes, `nextDate` = the first new scheduled day after today |
| Delete a rule | No new cards. Its open and done cards stay, as normal cards (`repeatID = nil`, `dueDate = nil`). Undoable |

When more than one card returns at the same time, they keep their On Hold order, at the top of To Do.

Return dates and new repeat cards happen at the start of the day (00:00 local time). The app checks when it starts, when the Mac wakes, and at midnight. If the Mac was off, they happen when the app starts again. These automatic moves are not undoable with Cmd+Z.

Not allowed:
- Reordering inside Done (always sorted by completion time).
- Saving a card or a rule with an empty title. Clearing the title of an existing card and leaving the field restores the previous title.
- A return date of today or earlier (the picker starts at tomorrow).

## Rules (invariants)

1. Every card is in exactly one stage.
2. `id`s are unique across all stages and rules.
3. `title` is never empty after trimming whitespace.
4. A card has `completedAt` if and only if it is in Done.
5. A card has `wakeAt` only if it is in On Hold.
6. A card has `dueDate` if and only if it has `repeatID`, and that rule exists.
7. A rule's `nextDate` is always a scheduled day of that rule.
8. Every change is written to disk before the app quits.

## Settings (not in tasks.json)

Stored in `UserDefaults`:

| Key | Type | Default |
|---|---|---|
| `launchAtLogin` | Bool | true (mirrors `SMAppService` status) |
| `newTaskShortcut` | `{ keyCode: Int, modifiers: Int }` | Option+Space; must include ⌘, ⌥ or ⌃ |

Snooze state is **not** persisted: relaunching shows the strip.
