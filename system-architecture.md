# System Architecture

How SimpleTasks is put together. One process, one window, one file. Nothing talks to the network.

## Overview

```
┌──────────────────────────────── SimpleTasks.app (menu-bar app, no Dock icon) ───────────────────────────────┐
│                                                                                                              │
│   HotkeyService ──(Option+Space)──┐                                                                          │
│                                   ▼                                                                          │
│   MenuBarController ──────▶  StripController  ◀──────  SnoozeService                                         │
│   (status item menu)         (owns the panel,           (hide for 1 hour,                                    │
│                               size & position)           timer to show again)                                │
│                                   │                                                                          │
│                                   ▼                                                                          │
│                              StripPanel (NSPanel) ── hosts ──▶ SwiftUI views (StripView, CardRow, ...)     │
│                                                                      │                                       │
│                                                                      ▼                                       │
│                                                              CardStore (@Observable)                       │
│                                                              + UndoManager                                   │
│                                                                      │                                       │
│                                                                      ▼                                       │
│                                                              Persistence ──▶ tasks.json                      │
│                                                                                                              │
│   LoginItemService (launch at login)                                                                         │
└──────────────────────────────────────────────────────────────────────────────────────────────────────────────┘
```

## Components

### App shell
- SwiftUI `App` with an `NSApplicationDelegate` adaptor.
- `LSUIElement = YES` in Info.plist: no Dock icon, no app menu bar. The app is reached only through the strip, the menu bar icon, and the global shortcut.
- Single instance.

### StripPanel (the window)
A custom `NSPanel` subclass hosting SwiftUI through `NSHostingView`.

| Need | How |
|---|---|
| Doesn't steal focus from the app you're working in | Style mask includes `.nonactivatingPanel` |
| Can still receive typing for a draft card / note | Override `canBecomeKey` → `true`; make key only when typing is needed |
| Always on top | `level = .statusBar` (above normal and floating windows) |
| Visible on every desktop (Space) | `collectionBehavior` includes `.canJoinAllSpaces` |
| Visible over full-screen apps | `collectionBehavior` includes `.fullScreenAuxiliary` |
| Not in Cmd+Tab / Mission Control clutter | `.ignoresCycle`, `.stationary` |
| No title bar, rounded, slightly translucent | Borderless, transparent background, SwiftUI draws the shape with a material |
| Main screen only | Positioned on the screen with the menu bar, `NSScreen.screens.first` (not `NSScreen.main`, which follows the focused window) |

### StripController
Owns the panel's **mode** (`collapsed`, `expanded`), its frame, and its visibility. Stage tabs are rendered only in `expanded`. The mode changes by clicking the one-line strip (expand), the Collapse button, Esc, or a click in another app (a global mouse monitor, decision #74). It always starts collapsed.
- Positions the panel horizontally centered, directly under the menu bar (below the notch on MacBooks), using the screen's `visibleFrame`.
- Grows the panel **downward only**; the top edge never moves.
- Repositions when screens change (`NSApplication.didChangeScreenParametersNotification`).
- Exposes `startDraft()`, `show()`, `hide()` for the hotkey, menu bar, and snooze.

### HotkeyService
Registers the global shortcut (default **Option+Space**) with the Carbon `RegisterEventHotKey` API. This does not require Accessibility permission. On press: `StripController.show()` then `startDraft()`, and the panel becomes key so typing goes straight in.

Changing the shortcut: `register(newShortcut)` first tries to register the new combination. If that succeeds, it unregisters the old one and saves the new one to `UserDefaults`; if it fails, the old one stays active and the error is shown. On launch, it registers the saved shortcut, falling back to Option+Space.

### Single copy
At launch, if another SimpleTasks process is already running, the new one quits. Two strips would stack and fight over the shortcut.

### Packaging
`scripts/build-app.sh` builds the release binary, wraps it in `SimpleTasks.app` with `Resources/Info.plist` (`LSUIElement`), and signs it ad hoc. `--install` puts it in /Applications and opens it. Launch at login only works from the .app.

### ShortcutRecorder
The small popover opened by "Change Shortcut…". While open, it captures the next key press with a local `NSEvent` monitor, requires at least one of ⌘ ⌥ ⌃, and hands the result to `HotkeyService.register`. Esc cancels.

### MenuBarController
An `NSStatusItem` with a small icon and a menu:
- Hide for an Hour / Show Now (toggles depending on state)
- New Task Shortcut (shows the current one) / Change Shortcut… (opens ShortcutRecorder)
- Launch at Login ✓
- Quit SimpleTasks

### SnoozeService
Holds `hiddenUntil: Date?` (in memory only; relaunching the app shows the strip). Hides the panel, schedules a timer for 60 minutes, then shows it again. Option+Space or "Show Now" cancels the snooze.

### LoginItemService
Uses `SMAppService.mainApp` (`register()` / `unregister()` / `status`) for launch at login. On by default on first run.

### CardStore
The single source of truth, an `@Observable` class on the main actor.
- Holds three ordered arrays: `todo`, `onHold`, `done`.
- All mutations go through store methods (`add`, `complete`, `reopen`, `move(to:)`, `reorder`, `delete`, `updateTitle`, `updateNote`), which enforce the rules in [data-model.md](data-model.md).
- Each mutation registers its inverse with an `UndoManager`, so Cmd+Z works for delete, complete, reopen, move, and reorder while the strip is key.
- After each mutation, asks `Persistence` to save.

### Persistence
- File: `~/Library/Application Support/SimpleTasks/tasks.json`.
- Loaded once at launch. If missing, start empty. If unreadable, rename it to `tasks.corrupt-<timestamp>.json` and start empty (never silently overwrite user data).
- Saved with an **atomic write** after every change. Typing in a title or note is debounced (~0.5 s) to avoid a write per keystroke; any pending save is flushed on quit.

## Key flows

**Capture with the shortcut**
1. User presses Option+Space in any app.
2. HotkeyService → StripController shows the strip (cancels snooze if any), inserts a draft at the bottom of the visible list, makes the panel key.
3. User types, presses Enter → `CardStore.add(title)` → saved → a new draft appears.
4. User presses Esc or clicks into another app → panel resigns key → empty draft is discarded → focus returns to the user's app (it never left as the active app, because the panel is non-activating).

**Complete**
Checkbox click → `CardStore.complete(id)` → card moves to top of Done → if it was the current task, the strip now shows the next To Do card.

**Snooze**
Right-click strip / menu bar → Hide for an Hour → panel ordered out → timer → panel ordered front again.

## What there isn't
No server, no network calls, no analytics, no database engine, no third-party packages.

## Risks to check early (spike)
- Hover tracking and drag-to-reorder inside a **non-activating** panel: confirm SwiftUI `.onHover` and drag gestures fire while another app is active.
- Panel placement under the notch on MacBooks and over full-screen apps on macOS 14 and the current macOS.
- Option+Space types a non-breaking space in some apps; registering it globally takes that over. The user can change the shortcut if it bothers them (see decisions.md #27).
