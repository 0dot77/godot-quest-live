# Third-party notices for Quest Live 1.0.0

The [MIT license](LICENSE) covers the original Quest Live code and sample.
Third-party components retain their own licenses. This document describes the
[1.0.0 release](https://github.com/0dot77/godot-quest-live/releases/tag/v1.0.0)
and the development environment used to test it.

## What the addon distributes

The addon ZIP contains Quest Live scripts, its macOS launcher, documentation
and the project license. The sample is available separately in the repository.
Neither the ZIP nor the repository distributes the Godot engine, vendor plugin
binaries, Android SDK, PippinVR runtime or a prebuilt sample APK.

## Separately installed components

| Component | How Quest Live uses it | License or terms |
| --- | --- | --- |
| Godot Engine 4.8 | Hosts the editor plugin and runs the project. | [MIT and engine attribution](https://godotengine.org/license/) |
| Android SDK and Platform-Tools | Godot exports Android builds. Quest Live invokes the installed ADB executable to install, launch and reconnect the app. | [Android SDK License Agreement](https://developer.android.com/studio/terms) and applicable component licenses |
| Godot OpenXR Vendors 5.2.1-stable | The sample uses the Meta extensions for features including passthrough, environment depth and spatial anchors. | [MIT for the plugin's own code](https://github.com/GodotVR/godot_openxr_vendors/blob/5.2.1-stable/LICENSE), copyright 2022–present Godot XR contributors |
| Meta XR SDK | The Meta integration refers to separate SDK terms in its `meta/LICENSE-SDK` notice. | [Meta Platforms Technologies SDK License Agreement](https://developers.meta.com/horizon/licenses/oculussdk/) |
| PippinVR 1.2.0 | The optional macOS preview launcher sets environment variables so Godot can find the installed OpenXR runtime and Vulkan driver. Native Quest USB editing works without PippinVR. | [GNU GPL version 3](https://github.com/triscuitcircuit/PippinVR/blob/v1.2.0/LICENSE) |

The vendor plugin's MIT license does not cover every vendor SDK or loader.
Likewise, PippinVR's distribution includes components with separate notices.
Consult the installed package's license files before redistributing any part
of it, including Monado or MoltenVK.

## Exported Android applications

An Android export can contain libraries absent from the addon ZIP. The
Quest 3 debug build tested with 1.0.0 contained the following native libraries.
This list does not cover every dependency of a custom application.

| Library | Component and notices to check |
| --- | --- |
| `libgodot_android.so` | Godot Engine. Include the [engine copyright and license](https://godotengine.org/license/) and applicable third-party notices for the export template. |
| `libgodotopenxrvendors.so` | Godot OpenXR Vendors. Retain the [plugin copyright and MIT license](https://github.com/GodotVR/godot_openxr_vendors/blob/5.2.1-stable/LICENSE) and check the enabled vendors' terms. |
| `libopenxr_loader.so` | The tested binary matched Khronos `org.khronos.openxr:openxr_loader_for_android:1.1.63`. Its Android package declares [Apache License 2.0](https://www.apache.org/licenses/LICENSE-2.0). See the [upstream release license](https://github.com/KhronosGroup/OpenXR-SDK/blob/release-1.1.63/LICENSE). |
| `libc++_shared.so` | [Android NDK C++ runtime](https://developer.android.com/ndk/guides/cpp-support). Check the license and notices shipped with the exact toolchain used for the export. |

Before distributing an APK or AAB, inspect the final build and resolved
dependencies. Include required license texts, copyright statements and
applicable NOTICE content with the application. Check the redistribution
terms for each SDK and any changes you made. This inventory alone does not
satisfy those obligations.

Use a release export and verify that `quest_live.key` and `quest_live.client`
are absent. Never publish a Quest Live debug APK. See [Security](SECURITY.md).
