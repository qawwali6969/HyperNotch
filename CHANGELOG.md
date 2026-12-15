# Changelog

## 1.7.0 (build 17) - Orbital

- Reworked the compact notch and expanded HUD. Added keyboard tab navigation and a searchable command palette. Existing Classic theme selection is preserved.
- Shelf can copy eligible local text and code files as one bounded Markdown context packet. Shows what was copied and what was skipped. No AI request is made.
- Clipboard history supports search, filtered views, pins, and manual or 15-minute pauses. Tightened filtering of known secret formats and avoided copying skipped history back after the pause.
- Quota cards distinguish unknown, measured, and failed states. The app schedules a cancellable local notification only when the provider supplies a future reset time.
- Scope authenticated Dashboard connections to one profile and HTTPS origin. Old unscoped manual sessions must be reconnected.
- Stage and verify updates before swapping the installed bundle. Preserve the previous version if relaunch fails. Use the canonical release ZIP and validate its reported digest and app bundle.
- Support a verified universal macOS package in the release workflow. CI exercises both arm64 and x86_64 without publishing a release.

## 1.6.0

The [published 1.6.0 release](https://github.com/qawwali6969/HyperNotch/releases/tag/v1.6.0) used the Engineering V2 HUD and shipped an arm64 ZIP.
