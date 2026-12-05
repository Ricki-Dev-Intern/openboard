# Rich text notes (Bold, Bullets, Links)

This fork keeps OpenBoard’s notes as **Markdown** under the hood (same as upstream). Nothing in your existing notes is converted or deleted. The editor is **WYSIWYG**: you see bold, bullets, and links — not raw `**`, `- `, or `[text](url)`. Formatting tools sit behind a Teams-style **A+pen** toggle on the Notes header (top-right).

## What you’ll see in the app

1. Open a work item (click a card or row).
2. In **Notes**, the label sits top-left and the **A✎** format toggle top-right (hairline under that row). Click **A✎** to show formatting:
   - **B** — bold the selection (or ⌘B)
   - **≡** (bullet list) — turn selected lines into bullets (click again to remove)
   - **Link** — enter link text + `https://…`; inserts a clickable link (stored as Markdown)
3. Click **A✎** again to hide the tools. Placeholder / typing starts at the top-left of the content area.
4. While editing, Markdown markers stay hidden — you only see the visual effect.
5. ⌘-click a link in the note to open it in your browser.

Older OpenBoard builds, JSON export/import, and the `openboard` CLI/MCP still read these notes as Markdown.

## Install this build on a Mac (non-coder path)

This agent runs on **Linux** and **cannot** produce a Mac `.dmg` here (OpenBoard is SwiftUI / macOS-only). Build on a Mac:

### Option A — someone builds for you (recommended)

On a Mac with macOS 15+, Xcode Command Line Tools, and Rust:

```bash
git clone https://github.com/Ricki-Dev-Intern/openboard.git
cd openboard
git checkout cursor/rich-text-notes-toolbar-0957   # or merge the PR first
./build.sh --dmg
```

Then open `dist/OpenBoard-*.dmg`, drag **OpenBoard** into Applications, and if macOS blocks it: **System Settings → Privacy & Security → Open Anyway**.

Your data stays in `~/Library/Application Support/OpenBoard/` — replacing the app does not wipe tasks.

### Option B — use upstream DMG until a Mac build exists

Download the official DMG from [OpenBoard Releases](https://github.com/igorsyrbu/openboard/releases). You already get Markdown notes there; this spike’s toolbar appears only after a Mac build of this fork.

## License

OpenBoard remains **MIT**. Keep the copyright notice in `LICENSE` (igorsyrbu and OpenBoard contributors).
