# Compatibility and performance log

| Host | Godot | Device / Horizon OS | Path | Evidence |
|---|---|---|---|---|
| Apple Silicon / macOS 27.2.1 | 4.8 stable 6b1d9928d | None | Desktop | Headless editor load and sample smoke test passed |
| Same | Same | Simulated | USB Direct | Launcher environment and manifest checks passed with fixtures |
| Same | Same | Simulated | Native | Mock ADB launch and reconnect, local TCP edits, debug and release ZIP isolation passed |
| Same | Same | None | PippinVR 1.2.0 | Monado 21.0.0 reached FOCUSED on Vulkan Mobile. Touch bindings accepted after removing grip_surface. Shutdown hung during compositor teardown. |
| Same | Same | None | Android | Temurin 17, API 36, Build Tools 36.1.0, Vendors 5.2.1. Debug APK signature, libraries, manifest, key and client verified. CLI logged a shutdown_adb_on_exit error after export. |

No headset latency, tracking, occlusion or frame-time measurements are available. Record one row per combination. Use a dash for missing observations.

| Mac / OS | Godot / renderer | Quest / OS | Runtime / Vendors version | F5, F6 or native | First interaction median / max ms | Transform / script median / max ms | Restarts without install | Depth off / on ms per frame | Notes |
|---|---|---|---|---|---|---|---|---|---|
| — | — | — | — | — | — | — | — | — | — |

Measure 10 warm launches separately from first setup. Record 20 transform edits and 20 function saves, checking frame continuity and the next trigger color. Report headset prompts, stereo, 6DoF, both controllers, sleep recovery and USB reconnection. Compare both eyes with the cube in front of and behind a desk, including motion and permission denial. Keep targets in [PLAN.md](../PLAN.md) separate from results.

## 1.0.0-dev local checks

Godot 4.8 headless at a 90 fps cap, loopback TCP, independent scene and receiver updates. The test times publishing an already prepared snapshot through application in the client. It excludes editor polling, USB, rendering and the return receipt.

| Edit | Repetitions | Median | Maximum |
|---|---:|---:|---:|
| Cube position | 20 | 200 ms | 201 ms |
| Behavior replacement | 20 | 200 ms | 203 ms |

All 40 edits kept the same origin and camera instances. The frame counter advanced and all 20 trigger outcomes matched. The running editor also served the receiver extracted from the signed APK on macOS. The standalone addon passed a fresh project import, live editing, runtime and mock ADB checks without Vendors installed.

The native APK declares hand tracking, local anchor and scene permissions. The desktop test created the Vendors managers and exercised pinch hysteresis with synthetic distances. No hardware results are implied. A repeated Mac runtime test reached FOCUSED but timed out after 15 seconds during shutdown with XR_ERROR_SESSION_NOT_STOPPING. The same issue reproduced with synchronous queue submission and compute disabled.
