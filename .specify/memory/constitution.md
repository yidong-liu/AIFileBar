# AIFileBar Constitution

## Core Principles

### I. Menu Bar First
Every core capability must be reachable from the macOS menu bar flow in two clicks or less. Settings pages can extend behavior, but the primary user value is fast discovery, preview, and opening of AI-generated files directly from the status bar.

### II. Local File Truth
The product treats the local filesystem as the source of truth. Features must prefer real file paths, local metadata, and Finder-compatible actions over inferred cloud state or proprietary tool internals.

### III. Safe by Default
The app must avoid destructive behavior. It may scan, preview, reveal, open, and copy paths, but it must not modify, move, or delete user files unless a future spec explicitly adds that behavior with confirmation rules.

### IV. Incremental Performance
Scanning and presentation must stay responsive on normal developer machines. New work should preserve fast startup, bounded result sets, and visible status feedback when folders are large or temporarily unavailable.

### V. Spec Before Expansion
Any major capability expansion, such as real-time watchers, AI-tool-specific adapters, tagging, or indexing, must start with spec artifacts in `specs/` so scope, assumptions, and acceptance criteria stay explicit.

## Product Constraints

The primary platform is macOS 13 and later, using SwiftUI and native system services such as Finder integration and Quick Look. Initial scope focuses on local single-user usage, local folders, and AI-generated files created by tools such as Codex, OpenCode, or manual downloads. Cloud sync, team sharing, and destructive file management remain out of scope unless a future spec adds them.

## Delivery Workflow

All feature work should maintain alignment across `spec.md`, `plan.md`, and `tasks.md` when those artifacts exist. Build verification with `swift build` is the minimum quality gate for app changes. When behavior changes affect file scanning, menu bar interaction, or preview/open flows, the implementation should also include concrete manual verification steps in the related spec artifacts.

## Governance

This constitution overrides ad hoc implementation choices. Changes to these principles require updating this document and the affected spec artifacts in the same change. Reviews should check that new work remains menu-bar-centered, local-file-safe, and bounded in scope.

**Version**: 1.0.0 | **Ratified**: 2026-04-10 | **Last Amended**: 2026-04-10
