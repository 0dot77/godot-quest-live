# Integrating Quest Live in a Godot 4.8 project

Use a trusted project. The debug app can execute GDScript supplied by its editor. Keep the project key and debug package private. The USB connection uses authenticated loopback TCP, with no encryption.

## Add the plugin

1. Extract the ZIP into your project root and enable Quest Live under Project Settings → Plugins. Open the scene you will run. Check the package ID in Setup. The dock reads the first Android preset on first use. Replace placeholders with the actual package ID. Optional PippinVR preview on macOS requires launching the editor via `bash addons/quest_live/tools/vr-editor.sh` from the project root. The native USB path does not need PippinVR.
2. Call the following from the running scene root once. Keep the runtime directory in the export. Close any other editor using TCP 6088.

```gdscript
func _ready() -> void:
    preload("res://addons/quest_live/runtime/live.gd").attach(self)
```

3. Select scene-owned Node3D nodes, press **Live → Sync** and save the scene. This adds the persistent group `quest_live`. Keep XR origins, tracked controllers and cameras outside it. The dock also has a removal button. Both actions support Undo.
4. Export an Android debug APK with internet permission. Install it via ADB. The dock installation button is for the bundled sample package only. Run MR Device to start your installed app and restore USB forwarding. Open the matching scene in the editor. Port 6088 carries the live edits. The debugger and file server are optional.
5. Edit local transform, visibility, StandardMaterial3D override albedo, Light3D color or energy, or Label3D text. The receiver changes only fields whose editor value changed. It duplicates the material on first update so other meshes retain their colors.

## Reload a behavior

Give an existing node a writable `behavior` property holding a RefCounted instance. Set two String metadata keys on that node in the scene. For example, `quest_script` can be `res://sample/behavior.gd` and `quest_method` can be `trigger_color`. Save this wiring before the initial export. The node may be the root or a descendant.

```gdscript
var behavior = preload("res://sample/behavior.gd").new()

func color_for_hit(count: int) -> Color:
    return behavior.trigger_color(count)
```

Save the behavior file to send a replacement. Use a zero-argument constructor and preserve the entry point signature. The previous instance can implement `quest_save()` and the replacement can implement `quest_restore(value)` for explicit state transfer. Keep these hooks and constructors free of external side effects. Parsing, entry point presence, argument count and node eligibility are checked before assignment. Runtime exceptions, incompatible types and side effects cannot be rolled back. Use trusted scripts only.

## Reload a saved scene

Install a debug export built with the 1.0 receiver. Open the scene matching the running SceneTree.current_scene. Save the scene and choose **Live → Reload saved scene**. Enable **Reload on save** to repeat on scene saves. After the first transfer the editor also watches saved or reimported dependencies. This option is local to the project and off by default. It can replace runtime state, so leave it off for uninterrupted transform editing.

Add, remove, rename and reparent nodes, update groups, or replace a referenced model, material or texture. Imported models are serialized as Godot scenes. External textures are decoded to images. The transfer includes up to 512 files, 128 MiB per file and 256 MiB total before compression. Signed chunks stream to a temporary file on the headset. Files are decompressed individually. Plan for free disk space for the transfer and extracted files. Large scenes can stall the editor or headset during packing and loading. Texture decompression can change memory use or quality.

The scene path and root class must match. Attach the client to the current scene root. Keep an XRCamera3D inside the scene in XR. The receiver stages the replacement before switching, then runs the new scene's initialization. For nodes with matching paths, native classes and script paths, the client automatically restores public, non-exported GDScript variables with matching declared types after ready. This covers numbers, booleans, strings, colors, vectors, quaternions and transforms. Use a leading underscore for fields that should reset, or add boolean metadata `quest_reset` to skip a node. Implement `quest_save()` and `quest_restore(value)` on any node to replace automatic transfer for that node, including arrays and dictionaries. Return data independent of old nodes. Reconnect runtime signals in the new scene. Object identities and arbitrary state are not preserved. Errors in constructors or callbacks cannot be rolled back.

## Interrupted transfers

The dock shows transfer progress and the time from requesting a reload through acknowledgment. Saving a newer revision supersedes an unfinished transfer. Switching scene tabs cancels a pending transfer. Cancel before the final chunk is sent. The receiver discards the partial file on the next authenticated non-scene response. If the tunnel breaks, use **Reconnect**. The same app and editor can resume the same revision at a chunk boundary. Restarting a process loses this progress.

## Rebuild and recovery

- Save your work. With exactly one Android export preset matching the literal package ID, **Setup → Build, install & run** exports a debug APK, checks the project key and receiver, installs it and restarts the app. The build uses the saved project. Check export settings and templates if it fails. Use a manual export for package placeholders or ambiguous presets.

- Reloading changes the running instance only. Reload again after restarting the app. Scene scripts and literal preload and path-based extends dependencies are bundled recursively. Use plain runtime GDScript with simple quoted paths. Tool scripts and the installed Quest Live runtime are outside this workflow. Use the behavior route for edits that should preserve node identities. Dynamic loads, shader includes, native plugins, new global classes, project settings, manifest and permission changes can require a new build. Keep production assets in the final export.
- A live property snapshot is limited to 130,000 Base64 characters. A mismatch rejects the batch. Reopen the corresponding scene or rebuild if configuration has changed. The dock measures receipt of the target, before interpolation finishes. The editor samples tracked transforms each frame and checks script files and other properties every 150 ms. A persistent authenticated connection holds one request until a change or a 250 ms heartbeat. The client interpolates ordinary transform updates for 45 ms. Initial placement, position jumps over 1 m, and mirrored or singular transforms are assigned directly. Stop any connected headset client before running the separate packaged client test on the same port.
- On cable reconnection use **Reconnect**. MR Device restarts the process. A regenerated project key or updated receiver needs one new debug install.
- For release, use a non-debug export. Check that `quest_live.key` and `quest_live.client` are absent. Do not include the raw client text through custom non-resource filters.

## Wireless ADB · development build

1. Start the installed debug app with one authorized USB Quest. Use a trusted private Wi-Fi network shared by the editor and headset. On macOS the plugin reads the headset's private IPv4 address from wlan0 and checks its serial again over Wi-Fi.
2. In **Setup → Wireless ADB**, select **Enable Wi-Fi via USB** and confirm. Leave the cable in until the matching scene has a live target and the dock confirms Wi-Fi sync. A TCP connection alone does not confirm scene delivery.
3. Unplug USB. **Live → Reconnect** retries the same device without restarting the app. The endpoint is kept in editor memory. After an editor restart or an IP change, attach USB and enable Wi-Fi again.
4. Before leaving the network, reattach the cable and choose **USB only**. This restarts the device's ADB daemon in USB mode and restores the tunnels. Closing Godot or disconnecting the cable does not turn the TCP listener off.

This uses [Android's USB bootstrap for ADB over TCP](https://developer.android.com/tools/adb#wireless) on port 5555. It is unencrypted. Avoid public or shared networks, especially when working with room scans. Use USB if your router isolates Wi-Fi clients. If setup fails and USB restoration is unconfirmed, reconnect USB and retry **USB only**.
