# CutePaste 🐾

A tiny macOS menu-bar app that plays a cute character animation near your mouse
cursor every time you **cut (⌘X)**, **copy (⌘C)**, or **paste (⌘V)**.

It listens *read-only*, so it never interferes with the real copy/paste — the
animation just rides along on top.

## Build & run

```bash
./run.sh
```

This compiles `CutePaste.app`, quits any old instance, and launches it. Look for
the **🐾** icon in your menu bar.

(To only build: `./build.sh`, then `open build/CutePaste.app`.)

## First launch: grant Accessibility

To watch for ⌘C/⌘X/⌘V globally, macOS requires **Accessibility** permission:

1. On first run the app pops the system prompt — click through to
   **System Settings → Privacy & Security → Accessibility**.
2. Enable **CutePaste**.

No restart needed — the app polls and starts reacting within ~1.5s of the grant.
You can re-open the settings pane any time from the menu-bar icon.

Even without the permission, you can preview animations from the menu bar under
**Test animation**.

## Add your own sprites

Click the menu-bar icon → **Open Sprites Folder…**. It opens (and creates):

```
~/Library/Application Support/CutePaste/Characters/
  cat/
    cut/     ← frame images: 001.png, 002.png, …   (or a single cut.gif)
    copy/    ← frame images                          (or copy.gif)
    paste/   ← frame images                          (or paste.gif)
```

- Each **character is a folder**. Add `dog/`, `fox/`, etc. — they appear under
  the **Character** submenu after you click **Reload Sprites**.
- PNGs with transparency look best. Frames play in filename order at 12 fps.
- A single animated **GIF** per action also works (auto-split into frames).
- Recommended art size: square, ~256×256 (scaled down near the cursor).

Until you add art, the app shows cute emoji placeholders so you can see it work.

## How it works

| File | Role |
|------|------|
| `EventTapMonitor.swift` | Read-only CGEvent tap detecting ⌘C/⌘X/⌘V |
| `OverlayController.swift` | Transparent click-through window at the cursor |
| `SpriteView.swift` | Frame playback + pop / float / fade animation |
| `SpriteLibrary.swift` | Loads sprite frames from disk (folder or GIF) |
| `FallbackArt.swift` | Emoji placeholders when no sprites exist |
| `AppDelegate.swift` | Menu-bar UI, permission flow, wiring |

## Known limits

- Animations follow the **mouse pointer**, not the text caret. Getting the
  blinking insertion-point location system-wide isn't reliably possible on
  macOS, so the cursor is the anchor.
- Detection is keyboard-shortcut based (⌘C/⌘X/⌘V). Copy/paste done purely via a
  menu or right-click isn't caught (a future version could add clipboard polling
  for copy/cut).
