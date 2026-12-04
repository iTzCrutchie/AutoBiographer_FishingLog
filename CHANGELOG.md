# Changelog

## 0.1.1

- Replaced telemetry-style journal text with six deterministic prose variations per event type, natural durations, and omission of zero fields and internal notes.
- Added configurable session minimums (120 seconds and 3 fish), with specimen, personal-best and record exceptions.
- Extended AutoBiographer's native GetMemory return path for fishing titles and woven suggestions; added varied event-specific StoryWeaver titles and voice endings within 255 bytes.
- Added `/abfl rewrite` to update bridge-owned journal descriptions in place while preserving IDs, timestamps, source metadata, and saved tales.
- Added regression coverage using real Campfire Tales memory selection and the StoryWeaver editor, plus rewrite, variation, and threshold tests.

## 0.1.0

- Added character-scoped historical milestone backfill and event-driven live sync.
- Added dry-run previews, filters, diagnostics, and duplicate recovery after partial writes.
- Added a FishingLog story kind using StoryWeaver's existing weaving and editor paths.
- Added guarded adapters for AutoBiographer 5.1.5, StoryWeaver 0.3.0, and The Fishing Log 1.1.8.
- Reserved Media/icon for user-provided artwork; no binary assets included.
