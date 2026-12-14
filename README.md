# SimpleTasks

A tiny macOS task manager that lives in a thin strip at the top center of your screen.

## The problems it solves

1. **Remembering what's next.** You have a task, but you're in the middle of other things. SimpleTasks keeps your current task visible on screen at all times, in one line, without taking over your screen.
2. **Capturing a thought fast.** When something pops into your head, you shouldn't have to open a browser, go to Trello or Notion, and find the right board. Press **Option+Space**, type, press **Enter**. Done.

## What it does

- Shows **one line**: the task you're doing right now (the top of your To Do list).
- **Click the strip** to expand it: 5 cards (scroll for more), **+ Add a card**, and the three tabs **To Do | On Hold | Done**. Press **Esc** or click in another app to go back to one line.
- **Option+Space** (or hover the strip and click **+**) creates a card. The shortcut puts it at the top of To Do; **+** and **+ Add a card** put it at the end. The shortcut can be changed from the menu bar icon. **Enter** saves it and opens another empty one. Clicking elsewhere throws away an empty card.
- **Hover the strip and click ⌃** (in the middle under it) to tuck it into a small ⌄ pill when it's covering something, like browser tabs. **Click the pill** to bring the strip back.
- **Hold and drag** a card to change its order.
- **Click the checkbox** to mark a card done. It moves to Done.
- In the expanded list, **click a card** to open its note.
- **Right-click** a card to move it to On Hold / To Do, or delete it (Cmd+Z undoes).
- **⋮** at the right of the tab bar (or the menu bar icon): hide the strip for an hour, or quit.

## What it deliberately does not do

No accounts, no cloud, no sync, no due dates, no tags, no priorities, no projects, no reminders, no sharing. Your tasks live in one file on this Mac.

## Requirements

- macOS 14 (Sonoma) or later
- Built with Swift (SwiftUI + AppKit), no third-party dependencies

## Build and install

```bash
scripts/build-app.sh --install
```

Builds `SimpleTasks.app`, replaces `/Applications/SimpleTasks.app`, and opens it. Only one copy runs at a time. For development, `swift run SimpleTasks` and `swift test` still work.

## Docs

| Doc | What's in it |
|---|---|
| [glossary.md](glossary.md) | The words we use and what they mean |
| [system-architecture.md](system-architecture.md) | How the app is put together |
| [data-model.md](data-model.md) | What is stored, the states, and how cards move between them |
| [ui-design.md](ui-design.md) | Every screen, state, and interaction |
| [decisions.md](decisions.md) | Decisions made and why (append-only) |
| [roadmap.md](roadmap.md) | Build order |
