# Compatibility and performance log

| Host | Godot | Device / Horizon OS | Path | Evidence |
|---|---|---|---|---|
| Apple Silicon / macOS 27.2.1 | 4.8 stable 6b1d9928d | None | Desktop | Headless editor load and sample smoke test passed |
| Same | Same | Simulated | USB Direct | Launcher environment and manifest checks passed with fixtures |
| Same | Same | Simulated | Native | Mock ADB launch and reconnect, local TCP edits, debug and release ZIP isolation passed |
| Same | Same | None | PippinVR 1.2.0 | Monado 21.0.0 reached FOCUSED on Vulkan Mobile. Touch bindings accepted after removing grip_surface. Shutdown hung during compositor teardown. |
| Same | Same | None | Android | Temurin 17, API 36, Build Tools 36.1.0, Vendors 5.2.1. Debug APK signature, libraries, manifest, key and client verified. CLI logged a shutdown_adb_on_exit error after export. |

## Quest 3 native USB test · 2026-12-22

Quest 3, Android 14 build 53145330037100520, Godot 4.8 stable, Vendors 5.2.1, project 5de733d. One signed debug APK install. Android MAIN/LAUNCHER reported 837 ms to launch. OpenXR reported 4.50 s to first frame on first run with the permission workflow. The app reached FOCUSED, created the passthrough layer and started the Meta depth provider after permission approval. Depth initially reported no frame available. Runtime samples settled near 72 fps.

An instrumented local relay temporarily served signed snapshots over ADB reverse to the installed receiver. Each timing starts at send and ends at the next authenticated matching digest receipt. It includes the 200 ms client polling interval and excludes editor preparation and visual presentation. The process ID stayed the same. The original editor snapshot was acknowledged again after all edits and forwarding was restored to the editor.

| Edit | Positive receipts | Median | Maximum |
|---|---:|---:|---:|
| Cube position | 20/20 | 236 ms | 237 ms |
| Trigger function | 20/20 | 235.5 ms | 236 ms |

Actual stereo, trigger output, hand tracking, pin persistence and occlusion still need visual checks. This run used the native Quest app. PippinVR USB Direct remains unverified on hardware.

## Recording future runs

 Record one row per combination. Use a dash for missing observations.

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

The tester confirmed the cube was visible after gaze-relative placement with depth off and confirmed that live edits appeared. Continuous dragging still showed discrete jumps.

## Quest 3 continuous motion test

After switching to a persistent TCP connection, a local Godot test host varied the cube position by ±9.5 cm twice over four seconds, sending 120 poses at 30 Hz through ADB reverse. The headset acknowledged all 120 changes. Median receipt spacing was 29.35 ms and maximum spacing was 45.60 ms. The original pose was acknowledged and the editor connection restored. Runtime samples after startup were around 72 fps.

The receiver acknowledges acceptance of a new target. It interpolates ordinary transform changes over 45 ms and can retarget mid-movement. This benchmark measures receipt spacing, not visual latency or the editor's drag event rate. The earlier 200 ms polling results describe the previous build.

## Scene reload · beta 2 · 2026-12-22

Godot 4.8 on macOS and Quest 3 over ADB reverse. With the updated debug receiver installed, a test host added a sphere with an external texture, replaced it with a box, removed it, moved the original cube and restored its position. The two textured transfers were about 198 KB each. All five updates were acknowledged in the same app process. The app logged 18, 18 and 17 descendant nodes across the three scene swaps. A startup reconnect occurred. The final run had no stereo camera mismatch after initializing the new camera's projections before rendering. Acknowledgments and logs confirm application, not visual smoothness or exact motion-to-display latency.

Desktop tests separately cover saving an edited scene through the editor, importing a generated GLB with a texture, checking transferred pixel data, interrupting a multi-chunk transfer, rejecting a mismatched root path and restoring the sample hit count. These checks do not establish compatibility with every importer, shader or custom script.

## Dependencies and state · beta 3 · 2026-12-22

The debug build worker exported and installed the sample on Quest 3. A separate test host sent a generated textured GLB, a new node script and a relative preload that were absent from the APK. Device logs reported an ArrayMesh and a texture. The dependency value changed from 19 to 23 while the runtime score remained 81. The original scene was restored. The process ID stayed the same.

A second transfer of 38,543,672 bytes included a hidden 3584 × 3584 RGB texture. The headset reported 38,535,168 image bytes. The host restored the original scene in the same connection. These are log checks. No visual assessment or upper-limit memory benchmark was performed. The local test compares the complete pixel data after reconnect. Run it with Godot 4.8 using `--headless --xr-mode off --max-fps 240 -s tests/reload_test.gd -- --large`.

## 1.0.0 · Native Quest USB · 2026-12-22

On Quest 3 with the 1.0 debug receiver, one Android process applied ten successive scene revisions and the original scene. Each revision included a generated textured GLB, a hidden 512 × 512 RGB texture and a script dependency. The headset reported a mesh and texture on every revision. The dependency output advanced from 19 through 28 and the restored counter advanced from 1 through 10.

The initial send overlapped app startup and took 4,075 ms. A deliberate TCP disconnect on the fourth transfer resumed at byte 270,000 and completed in 245 ms. The median request-to-acknowledgment time across the nine transfers without a forced disconnect was 227 ms, including startup. The final restore took 64 ms. These measurements include packaging and acknowledgment. They do not measure displayed pixels, motion-to-photon latency, a physical cable pull, or headset sleep recovery.

To repeat, connect one authorized development Quest with the matching sample installed and its private debug APK at `build/quest.apk`. Run `tests/device_reload.sh` from the repository. It restarts the sample, routes port 6088 to an isolated test host and restores the normal mapping on exit. If the test is interrupted, restart the app to restore the packaged scene. Only run it on a test session.

PippinVR 1.2.0 desktop preview was probed separately. Explicitly uninitializing OpenXR in a disposable sample still produced XR_ERROR_SESSION_NOT_STOPPING and a shutdown timeout. The workaround was discarded. Desktop USB Direct, visual occlusion, denied permissions and headset sleep still need manual validation.

## Spatial 0.3 development checkpoint · 2026-12-22

On Quest 3, the running sample acknowledged a scene over wireless ADB. A Wi-Fi import produced an in-memory room mesh. The editor recorded nine placement actions and received nine corresponding acknowledgments. Separate USB tests confirmed changing headset poses and both optical hands, with 26 joints and 25 links per fully tracked hand.

With the updated debug receiver on Quest 3 over USB, the Godot editor detected both Touch controllers and recorded pose changes for each one. On both sides, the editor received moving hand joints, switched to controller poses, then resumed hand tracking without an app restart. Automated tests cover simultaneous optical joints and Touch input, controller priority, fallback to hands, invalid samples, stale previews and exclusion from saved scenes. Physical alignment and motion latency remain unmeasured.
