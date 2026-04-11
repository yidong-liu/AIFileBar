# AIFileBar

<p align="center">
  <img src="./docs/assets/aifilebar-icon-option-3-256.png" alt="AIFileBar icon" width="128" height="128" />
</p>

AIFileBar is a native macOS menu bar app for collecting and browsing local files mentioned by AI coding tools.

It listens to real OpenCode and Codex events, extracts file paths from those events, and shows them in a searchable desktop UI with a file tree, file cards, unread state, filtering, and quick open actions.

## Screenshot

![AIFileBar screenshot](./docs/assets/aifilebar-main-window.png)

## Why AIFileBar

- Event-driven file collection from OpenCode and Codex
- No workspace directory scanning to discover files
- Menu bar unread count based on the current filtered result set
- File tree plus file card layout for fast browsing
- Quick actions for open, reveal in Finder, copy path, and Quick Look
- Local-only workflow for macOS developers

## Features

- Collect file references from OpenCode event streams
- Collect file references from Codex session JSONL events
- Search by file name, full path, or source
- Filter by date range and by referenced vs modified event time
- Track unread vs read file state
- Batch selection and stop-listening actions
- Menu bar entry with `AIF` indicator and unread count
- System settings for editor preference, theme, language, monitored roots, ignored roots, and config import/export

## How It Works

AIFileBar does not scan your project folders to guess which files matter.

Instead, it only accepts file paths extracted from AI tool events:

- OpenCode: parsed from live local event streams
- Codex: parsed from incremental reads of `~/.codex/sessions/**/*.jsonl`

This keeps the app aligned with actual AI activity instead of filesystem noise.

## Requirements

- macOS 13+
- Swift 5.9+
- OpenCode and/or Codex available locally for live event collection

## Local Development

Run from Swift Package Manager:

```bash
swift run AIFileBar
```

Open in Xcode:

```bash
open Package.swift
```

## Project Structure

- `Sources/AIFileBarApp/` - app source code
- `Tests/AIFileBarAppTests/` - tests
- `specs/001-menu-bar-ai-file-collection/` - feature spec, plan, and tasks

## Configuration

AIFileBar includes a system settings page for:

- preferred editor
- OpenCode integration
- monitored roots and ignored roots
- theme and language
- local configuration file import/export

The default config file path is:

```text
~/Library/Application Support/AIFileBar/settings.json
```

## Open Source

This project is intended to be open source.

If you use local AI coding tools and want a clean way to see which files were referenced or modified during agent workflows, AIFileBar is built for that workflow.

## License

MIT. See `LICENSE`.
