# Changelog

## 0.9.0-beta.3

- Bundle external GDScript and static dependencies with scenes. Preserve compatible variables across reloads and allow per-node state hooks.
- Stream signed chunks to disk and decompress one file at a time. Support up to 256 MiB per scene and 128 MiB per file.
- Build, install and start a debug APK from Setup. Upgrade the debug receiver once for the new protocol.

## 0.9.0-beta.2

- Reload a saved scene manually or on save, with signed chunked transfers for new nodes, imported models, textures and materials.
- Preserve the running process and connection. Restore selected root state via hooks. Install a new debug receiver once when upgrading.
- Keep ordinary motion and behavior edits on the existing low-latency path.

## 0.9.0-beta.1 · release candidate

First packaged beta for Godot 4.8, tested on Apple Silicon and Quest 3.

- Launch an installed Android debug app or restore USB forwarding without restarting it.
- Opt existing 3D nodes into live transform, visibility, material color, light and text edits.
- Reload standalone behaviors with optional state transfer and validate replacements before applying a batch.
- Stream movement over an authenticated persistent connection with 45 ms interpolation.
- Inspect sync state, node counts and receipts in the Live tab. Configure Android in Setup. Core controls follow English or Korean editor language.
- The separate repository sample includes passthrough, optional depth occlusion, hand gestures, local pins and room labels.

The addon does not install vendor SDKs or replace an OpenXR runtime. New resources, scene topology and native changes still require a build. PippinVR preview remains experimental with a known shutdown stall. Room mesh editing, automatic scene transfer and arbitrary script hot replacement are outside this release.
