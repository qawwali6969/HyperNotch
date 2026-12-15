# HyperNotch 1.8: Four skins

The themes take cues from the four provided visual references. The app draws its own artwork in SwiftUI rather than including those reference images. The files, clipboard contents, provider settings, and controls are shared across all themes; skins are not separate versions of the app.

| Appearance | Visual vocabulary | In the app |
| --- | --- | --- |
| Redline | Black ink, vermilion, warm phosphor, pixel-edged frames | A circuit terminal composition and hard-edged controls |
| Blueprint | Ice-blue CRT, circuit traces, scanning reticle | Optical motif, cool layered surfaces, thin registration marks |
| Acid | Black, acid lime, angular type and wireframe geometry | High-contrast active controls and squared panels |
| Matrix | Charcoal, warm ivory dots and small orange signals | Dot-based artwork and rounded instrument surfaces |

## Working with the HUD

- Choose a skin in **Settings → Appearance**. Orbital remains the default for new installs; existing saved choices carry forward.
- Motion is decorative. It never substitutes for a progress indicator, quota value, or error state, and does not inspect a camera or device or send anything over the network.
- macOS Reduce Motion disables decorative movement. Tool labels, shortcuts, and selection marks remain available without animation or color cues.
- Readability takes priority over dense artwork. Drawings do not intercept foreground controls or drag and drop.

## Validation boundaries

Use the native CI artifacts to compare the actual rendered HUD. Runner screenshots use synthetic fixtures. They do not establish appearance around a physical MacBook camera cutout, energy use in a day of normal use, or a live upgrade from a running installation. An installer is published separately from a PR merge.
