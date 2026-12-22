# Quest Live

Godot 4.8 · Editor addon · MIT · 0.9.0-beta.3
Tags — XR, Quest, Android, live editing, OpenXR

## Summary

Edit 3D nodes and reload selected GDScript behaviors on a connected Quest without reinstalling the Android app for every change.

## Description

Keep the headset on while you move a prop, tune a light or test an interaction. Quest Live sends supported edits from the open Godot scene to a running debug build over USB. The dock shows when the app acknowledges an update. Reconnect USB restores forwarding without restarting the app.

Enable the addon, attach the receiver to your scene root and choose scene-owned Node3D nodes with Live → Sync. Save the scene and install a debug build. Enter the Android package ID in Setup and choose Run on Quest. See addons/quest_live/docs/integration.md for code and setup.

Tested with Godot 4.8 on Apple Silicon and Quest 3. Requires Android export support, ADB, USB debugging and a configured XR project. The separate repository sample uses Godot OpenXR Vendors for Meta features. Optional PippinVR desktop preview is experimental and may hang during shutdown.

Reload a saved scene with new nodes, imported models, textures and materials. Full reload recreates nodes and restores compatible variables. Referenced scripts and static preload dependencies travel with the scene. Rebuild for native plugins and permissions. Script updates apply to configured standalone behaviors. Use trusted projects only. The receiver can execute code and the authenticated local connection is unencrypted. Never distribute debug APKs.

## Submission notes

- [Source and sample](https://github.com/0dot77/godot-quest-live) · [16:9 cover](thumbnail.png) · [Live dock](live.png)
- AI disclosure — AI assistants helped write plugin and sample code, tests, documentation and the drawing code for the cover. The dock image is captured from Godot.
- Before submission, verify the source is publicly accessible and attach the tested addon ZIP. Keep the sample and optional dependencies separate.
