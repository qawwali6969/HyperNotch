# Changelog

## 1.8.1 (build 19) - Quiet workspace

- Reserve the four illustrated skins’ detailed artwork for Appearance previews. Remove idle artwork, registration marks and repeated colored borders from the working panel.
- Start the populated shelf with a real file; keep counts and estimated text tokens in its header. Empty Shelf, Shots and AI Quota now have one task-specific mark apiece.
- Keep the six saved theme IDs, shortcuts, file actions and default theme. This source change does not publish an installer.

## 1.8.0 (build 18) - Four skins

- Added Redline, Blueprint, Acid, and Matrix as optional native HUD appearances alongside Orbital and Monochrome.
- Each skin has its own artwork, interface treatment and motion; macOS Reduce Motion keeps the effects static without changing the controls.
- Added native checks for the appearance chooser and skin switching. This entry describes source changes, not publication of an installer.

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
