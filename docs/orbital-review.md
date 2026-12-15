# HyperNotch 1.7: Orbital review

## What matters at the notch

- The strip should communicate one useful state without opening the app. The camera area stays visually quiet.
- The expanded panel should have one obvious next action. An empty or paused state explains how to resume, without showing fake usage.
- Keyboard navigation is a primary path: shortcuts are discoverable, selection is visible, and Escape backs out of a transient interaction before dismissing the whole panel.
- Keep full labels and accessible names, provide a readable contrast hierarchy, honor Reduce Motion, and preserve the existing Classic appearance as a choice.
- File context and OCR are local workflows. Make it clear what gets copied, skipped, or sent to an external provider.

## Review checklist

| Surface | Check |
| --- | --- |
| App startup | Load a packaged app on hosted macOS, verify arm64 and x86_64 builds, then exercise the real AppKit panel with fixtures. |
| Closed and expanded panel | Visible content and hit region, tabs and navigation, pin and explicit close, English/Russian and classic theme. |
| Shelf and context | Files can be added, selected and assembled as a local packet; unsupported, unreadable, or sensitive-looking files are skipped with feedback. |
| Clipboard | Search and filters, pause/resume, duplicate behavior, known secret formats, existing settings survive. |
| Settings | Theme switch visible, version matches plist, update offers require a verified newer release. |
| Installer | Bundle version and ID, native architecture, ZIP structure, validation and rollback on a disposable copy. Never touch a user's installed copy in CI. |

## Release boundaries

`main` and GitHub Pages are not the app's update channel. The stable app polls the latest published release. Keep `HyperNotch-macOS.zip` as the canonical update asset. A public release is separate from a code merge and build verification. The historical 1.6.0 ZIP contains an arm64 executable only.

A matching digest supplied by GitHub and an intact ad-hoc signature are integrity checks, not a Developer ID or Apple notarization. Do not describe a runner fixture as a physical MacBook, and do not claim the 1.6.0 client gains the new installer before it has installed 1.7.

## Product references

- [Apple: Designing for macOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-macos/) informed the keyboard-first, dismissible panel and familiar Mac controls.
- [Raycast: Command aliases and hotkeys](https://manual.raycast.com/command-aliases-and-hotkeys) and [Clipboard History](https://manual.raycast.com/clipboard-history) informed direct access to repeated actions and visible history controls.
- [Apple: NSPasteboard](https://developer.apple.com/documentation/appkit/nspasteboard/) documents Universal Clipboard. Local assembly means no network request from HyperNotch, not a guarantee that macOS cannot sync the user's clipboard.
