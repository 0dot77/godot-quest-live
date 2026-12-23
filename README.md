# Quest Live · 1.1.0 · Godot 4.8 / macOS

Edit scenes and GDScript from Godot on your Mac while your Quest debug app keeps running. Start over USB, then switch to [wireless ADB](docs/integration.md#wireless-adb--development-build) if you need to unplug. Wireless ADB is unencrypted. Use it only on a trusted network.

[Godot Asset Store](https://store.godotengine.org/asset/0dot77/quest-live/) · [GitHub ZIP](https://github.com/0dot77/godot-quest-live/releases/download/v1.1.0/quest-live-1.1.0.zip) · [SHA-256](https://github.com/0dot77/godot-quest-live/releases/download/v1.1.0/quest-live-1.1.0.zip.sha256)

[한국어 가이드](README.ko.md) · [Test results](docs/compatibility.md) · [Security](SECURITY.md) · [Contributing](CONTRIBUTING.md)

![Quest Live](docs/store/thumbnail.png)

## Install in an existing project

Extract the ZIP beside `project.godot`. Under **Project Settings → Plugins**, enable the plugins you need.

| Task | Requirements |
| --- | --- |
| Hot reload scenes and GDScript | Quest Live 1.1.0 |
| Open saved `.qlroom` scans offline | [Quest Live Spatial 0.3.0](docs/scene-mesh.md) |
| Import a room, preview live tracking or place the sample cube from Quest | Both plugins and a debug app with spatial support |

Follow the [integration guide](docs/integration.md) to attach the debug client and mark nodes before exporting. In the [dock](docs/store/live.png), check ADB and the package ID under **Setup**, then use **Live** to run or reconnect. **Upgrading from 1.0?** Rebuild and install the debug APK once.

The [sample scene](sample/main.tscn) comes with the full repository. In USB testing, Quest 3 acknowledged [40 of 40 edits](docs/compatibility.md) in one app process. The optional PippinVR desktop preview is experimental.

## Scene hot reload

Install the 1.1 debug receiver once with **Setup → Build, install & run** or a manual Android debug export. Save the running scene, then use **Live → Reload saved scene** or enable **Reload on save**. Add or remove nodes, swap a model, change a material or update sync groups without reinstalling. The scene is recreated inside the app. Compatible script variables survive automatically. Use per-node state hooks for custom data. See [supported assets and limits](docs/integration.md#reload-a-saved-scene).

### Upgrade and recover

Save work and close the editor before replacing the addon. Rebuild the debug app once for 1.1. Keep both processes running after a cable interruption. Use **Reconnect USB** to restore forwarding and resume a partial upload. **Cancel transfer** keeps the current scene until the last chunk has been sent. See the [device test log](docs/compatibility.md) for timing and limitations.

## Start locally

Open this folder in Godot 4.8 stable. The project enables Quest Live. For a desktop smoke test, run the following from the repository root and press Space or Enter to change the cube color.

```sh
G=/Applications/Godot.app/Contents/MacOS/Godot
"$G" --path . --xr-mode off
```

### VR Preview on the Mac

Follow the [USB Direct setup](docs/vr.md). Connect in PippinVR, close the ordinary editor, then run `tools/vr-editor.sh --check` and `tools/vr-editor.sh`. Enable **Synchronize Scene Changes** and **Synchronize Script Changes** in Debug. Use VR Preview or F5 for the main scene and F6 for the current scene. A successful environment check does not establish a headset connection.

### MR Device on Quest

1. Follow [Android setup](docs/adb.md). Install the Android build template, configure the SDK, Java and debug signing, and install a compatible [OpenXR Vendors release](https://github.com/GodotVR/godot_openxr_vendors/releases). Configure Meta XR and passthrough in the Quest preset and project. Enable [Environment Depth](https://godotvr.github.io/godot_openxr_vendors/manual/meta/environment_depth.html) and check spatial data permissions for occlusion. The sample starts with depth occlusion off. On focus it places the cube 85 cm in front of the headset, then leaves it in place until recentered. CPU depth queries are outside this prototype.
2. Create the build directory with `mkdir -p build`. Export the Quest **debug** APK and install it once with `adb install -r build/quest.apk`. Use the same package ID in the dock and export preset. The sample sync does not require remote filesystem or debugger flags.
3. Keep the sample scene open. **MR Device restarts the installed app** and restores USB forwarding. During editing, leave it running. Move, rotate or scale Cube, change its material override albedo, or save a new body for [trigger_color](sample/behavior.gd) and press the trigger. Check that the frame and hit counts continue. The dock displays an acknowledgment when the client reports applying the current snapshot. Use A or X to toggle available depth occlusion.
4. Use the dock reconnect button to restore USB forwarding without restarting. MR Device performs a full restart. Rebuild for permissions, plugins, manifest changes and any unsynced assets baked into the APK.

[Use Quest Live in your own project](docs/integration.md). The dock can opt scene-owned nodes into the quest_live group. State transfer is opt-in through quest_save and quest_restore. Invalid syntax or a missing trigger method leaves the previous instance active. Runtime exceptions are not caught. The debug client executes trusted project code over loopback through ADB reverse on port 6088. Requests and responses use HMAC with fresh nonces. Traffic is unencrypted. Keep debug APKs private. Clearing editor project metadata rotates the shared key and requires reinstalling the debug build.

### Sample controls on Quest

| Input | Action |
|---|---|
| Grip or left thumb/index pinch | Bring the cube and counter back into view |
| Trigger or right thumb/index pinch | Change the cube color |
| A / X | Toggle available environment depth |
| B | Place a local pin at the tracked right controller |
| Right stick click | Remove the nearest tracked pin within 25 cm |
| Y | Toggle semantic room labels |
| Left stick click | Request a system room scan when supported |

Room and anchor operations need spatial permission. Pin identifiers stay in the app data directory. No room imagery is sent to the editor. In the Spatial 0.3.0 release, [Quest 3 tests](docs/compatibility.md) confirmed live tracking of both hands and both Touch controllers, including automatic switching. Anchor restoration, semantic labels and visual occlusion still need verification. Mac preview can hang during Monado shutdown. Use the native Quest workflow for repeated edits.

## Run the checks

Close the editor to free port 6088. Use the G variable above.

```sh
"$G" --headless --xr-mode off --editor --quit-after 45 sample/main.tscn
"$G" --headless --xr-mode off --quit-after 5
"$G" --headless --xr-mode off -s tests/live_test.gd
"$G" --headless --xr-mode off -s tests/adb_test.gd
"$G" --headless --xr-mode off -s tests/runtime_test.gd
"$G" --headless --xr-mode off --max-fps 90 -s tests/iteration_test.gd
tests/vr_launcher_test.sh
tests/export_test.sh
```

The last check builds Android data ZIPs only. Run `tools/check-apk.sh` after a debug export to check the actual package. See the [release checklist](docs/release.md) for licensing and publication plans. Original code and sample are available under the [MIT license](LICENSE). Run `tests/package_test.sh` to test a fresh ZIP install on macOS.
