# SHRIMP SHIFT — Tideworks
An offline 3D voxel shrimp-farm simulator by K8O5 Arcade. Four ponds, 16 collectible shrimp varieties, automated runners, dock finds, market contracts and lab research.

**The first loop:** Tap Feed to speed up the first hatch. A few shrimp stock up, then Sell Batch pays shells. Or hold the stock for a better-paying order. Upgrade capacity and output and save for new ponds. Runners sell surplus automatically; the Dex shows your collection and the Log tracks goals. When you return, claim production earned while away (up to six hours per absence). Local saves are automatic. No account, ads, network, or in-app purchases.

Touch: tap a pond to select, double-tap to zoom, drag to orbit, pinch to zoom. Keyboard: 1–4 ponds, F feed, Space harvest, Z zoom. The app is designed for portrait. English UI.

Source uses Godot 4.8 Compatibility, original procedural 3D models and original synthesized audio. Fonts are used under the SIL OFL (notices in art). Android: install matching export templates, configure the SDK and JDK, and supply your own release signing key. Keys are not included.

Headless integration smoke: `godot --headless --path . -- --selftest`.

## Android 1.1

The v1.1 Android build supports ARM64 devices with Android 7.0 or later.
The update keeps existing saves when installed over v1.0.
SHA-256 of the signed APK: `a90a2f08cd37430db3ca3d8ad59f4dd5ef17c5917dc73da70f12b5024c2d81cd`.

## Open the source

Import `project.godot` in Godot 4.8 and press **F6** with the scene open, or **F5** to launch the project.
The game does not need external services. License notices for bundled fonts are in `art/`.
