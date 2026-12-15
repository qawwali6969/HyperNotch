# HyperNotch 1.8.1: Quiet workspace

The themes take cues from the four provided visual references. The app draws its own artwork in SwiftUI rather than including those reference images. The files, clipboard contents, provider settings, and controls are shared across all themes; skins are not separate versions of the app.

| Appearance | In the working panel | Appearance preview |
| --- | --- | --- |
| Redline | Warm charcoal, square pixels, vermilion | City and android |
| Blueprint | Cool blue-black, fine engraved lines | Scanning iris and circuit |
| Acid | Condensed headings, heavier lines and lime | Sculpted portrait |
| Matrix | Small ivory dots and orange on graphite | A single warm LED dial |

The detailed artwork animates on pointer hover in the gallery only. No illustrated background, corner marks, animated portraits or leading decorative tile compete with files. The empty shelf has one tray symbol; the arrow reacts to a drop target. The screenshot and quota empty states get a viewfinder and an add-provider symbol. The populated shelf header shows real file and image counts and the sum of available token estimates, not a model bill. Temporary copy feedback takes precedence.

## Working with the HUD

- Choose a skin in **Settings → Appearance**. Orbital remains the default for new installs; existing saved choices carry forward.
- Motion is decorative. It never substitutes for a progress indicator, quota value, or error state, and does not inspect a camera or device or send anything over the network.
- macOS Reduce Motion disables decorative movement. Tool labels, shortcuts, and selection marks remain available without animation or color cues.
- Readability takes priority over dense artwork. Drawings do not intercept foreground controls or drag and drop.

## Validation boundaries

Use the native CI artifacts to compare the actual rendered HUD. Runner screenshots use synthetic fixtures. They do not establish appearance around a physical MacBook camera cutout, energy use in a day of normal use, or a live upgrade from a running installation. An installer is published separately from a PR merge.
