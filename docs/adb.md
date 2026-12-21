# Quest native preview over ADB

## Local build

With JDK 17, Android platform-tools, API 36, Build Tools 36.1.0, debug signing and OpenXR Vendors 5.2.1 configured, use these commands from the project root. Omit the template installation flag if already installed.

```sh
G=/Applications/Godot.app/Contents/MacOS/Godot
mkdir -p build
touch build/.gdignore
"$G" --headless --xr-mode off --import
"$G" --headless --xr-mode off --install-android-build-template --export-debug Quest build/quest.apk
tools/check-apk.sh
```

The dock's initial install button verifies the sample project key, client and Quest model before installing and launching. Its reconnect button restores port forwarding without restarting the app.

## First export and install

1. Install Android SDK Platform-Tools and configure Godot's Android export tools. Enable developer mode on the Quest, connect it with a USB data cable, and approve the USB debugging prompt in the headset.
2. Create a Godot Android export preset for Quest with Gradle, OpenXR, and the required Meta vendor plugin. Give the preset a fixed Android package ID and use the same ID in Quest Live. [Godot Android XR export guide](https://docs.godotengine.org/en/stable/tutorials/xr/deploying_to_android.html)
3. To attach the debugger over USB, add `--remote-debug tcp://127.0.0.1:6007` to the preset's command-line extra arguments. If you use Godot's remote filesystem, also add `--remote-fs 127.0.0.1:6010` and start the matching editor file server before launch. A build with the custom live-sync client should connect to `127.0.0.1:6088`. Start the matching host services before launching. [Godot export flags](https://github.com/godotengine/godot/blob/4.8-stable/editor/export/editor_export_platform.cpp#L2279-L2301)
4. Export a debug APK and install it once. Use the Quest serial from `adb devices`.

   ```sh
   adb -s QUEST_SERIAL install -r path/to/quest-debug.apk
   ```

## Reuse and reconnect

Leave the ADB path blank to search PATH, Android SDK environment paths, and common SDK and Homebrew locations. If Godot was opened from Finder and the SDK uses a custom location, enter the full path to `platform-tools/adb`. With one ready device the serial can be blank. Set it explicitly when multiple devices are ready.

The launch action refreshes reverse mappings for TCP 6007 (debugger), 6010 (remote filesystem), and 6088 (custom live sync), then restarts the installed app. After reconnecting USB, use reconnect if the app is still alive. Launch again after a headset reboot. The detection action only checks ADB device readiness. A successful launch reports that Android accepted the start request. Debugger and live-sync connections depend on the APK and host services configured above.

Re-export and reinstall when changing native plugins, permissions, the manifest, baked command-line arguments, or assets that the configured sync mechanisms do not deliver.

## Mock tests

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --xr-mode off --script tests/adb_test.gd
```

With the sample open in the editor, run `"$G" --headless --xr-mode off --max-fps 60 -s tests/packaged_client.gd` to load the receiver and key directly from the APK on the Mac and apply the editor snapshot. This checks the packaged protocol without Android or USB.
