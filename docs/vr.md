# VR Preview: PippinVR USB Direct → Godot editor (Mac)

PLAN.md §1. Run the Godot 4.8 editor on Apple Silicon so that F5/F6 game
instances use PippinVR's bundled Monado OpenXR runtime over USB Direct.
Status: PippinVR 1.2.0 and Vulkan Mobile reached FOCUSED without a headset. This does not verify USB transport. Automated quit stalled in Monado compositor teardown while waiting for a MoltenVK fence. The test process required termination. The launcher uses Mobile explicitly and defaults both MVK_CONFIG_USE_METAL_ARGUMENT_BUFFERS and MVK_CONFIG_USE_MTLHEAP to zero. The sample action map targets Oculus Touch without the unsupported grip_surface bindings.

## How PippinVR sets up a client (v1.2.0)

From `pippinVR-Server/Sources/pippinvr-server/DirectMonadoSession.swift`:

| Variable | Value |
|---|---|
| `XR_RUNTIME_JSON` | `PippinVR.app/Contents/Resources/OpenXR/monado-runtime.json` |
| `VK_ICD_FILENAMES` | `PippinVR.app/Contents/Resources/OpenXR/MoltenVK_icd.json` |
| `DYLD_FALLBACK_LIBRARY_PATH` | `PippinVR.app/Contents/Frameworks/Monado` (runtime json `../../../Frameworks/Monado`) |
| `QUEST_LINK_LOG` | `info` unless set |

Manifest lookup order there: bundled `Resources/OpenXR/<name>` → env var →
`~/Library/Application Support/Newt/config.json` (`runtime`, `icd`; dir
overridable with `NEWT_STATE_DIR`). PippinVR is GPL: keep it an external
dependency; nothing from it is vendored here.

## Launching the editor

```sh
tools/vr-editor.sh                 # editor for this repo, Vulkan driver
tools/vr-editor.sh --print-env     # show the resolved environment only
tools/vr-editor.sh --check         # headless Godot evaluates vr.gd status(); exit 0 = ready
tools/vr-editor.sh -- --verbose    # extra args go to Godot
```

- Resolution: explicit `XR_RUNTIME_JSON`/`VK_ICD_FILENAMES` (if the file
  exists) → `$PIPPINVR_APP` bundle (default `/Applications/PippinVR.app`) →
  Newt config. `DYLD_FALLBACK_LIBRARY_PATH` is derived unless already set.
- Knobs: `GODOT` (default `/Applications/Godot.app/Contents/MacOS/Godot`),
  `QUEST_LIVE_PROJECT` (default repo root), `QUEST_LIVE_RENDERING_DRIVER`
  (default `vulkan`, empty = don't pass).
- The script `exec`s the Godot binary directly. `open -a Godot` goes through
  LaunchServices and drops the environment; a Dock/Finder launch has none of
  it. Variables reach only the editor and its children, not your shell.
- `QUEST_LIVE_VR=1` marks an editor started this way.

## Editor-side check

`addons/quest_live/vr.gd` (`@tool extends RefCounted`):

```gdscript
var s: Dictionary = preload("res://addons/quest_live/vr.gd").status()
# {ok: bool, message: String}
```

`status()` reads the inherited environment and checks: runtime manifest exists,
parses, and its `runtime.library_path` resolves to a file; ICD file(s) exist;
a `DYLD_FALLBACK_LIBRARY_PATH` dir exists; `QUEST_LIVE_VR` is `1`. It never
starts OpenXR in the editor. `status_from(env: Dictionary)` is the same check
on an injected env (used by tests). A UI/toolbar can show `message` directly.

## Tests

```sh
tests/vr_launcher_test.sh   # launcher cases + real Godot headless checks + runs tests/vr_test.gd
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script tests/vr_test.gd
```

Mocks: a fake `PippinVR.app` tree, fake Newt `config.json`, a fake Godot
binary that echoes args/env. The real Godot 4.8 binary then proves that a
process started by the launcher sees `status().ok == true`, and a plain
launch sees `ok == false`. Headless runs print "OpenXR was requested but
failed to start" because the project enables OpenXR; that is expected.

## Not verified (needs headset + PippinVR)

- Whether Godot's own bundled MoltenVK or the `VK_ICD_FILENAMES` one is used
  (`project.godot` already sets `rendering/rendering_device/driver.macos="vulkan"`,
  so F5 instances should use Vulkan even without the editor's `--rendering-driver`).
- Actual runtime selection, stereo, 6DoF, controller input, reconnect after
  stop/sleep, and F5 vs F6 — record per PLAN.md §1 steps 3–4.
- SIP strips `DYLD_*` when a protected binary (e.g. `/bin/sh`) is in the
  chain; Godot spawns the game directly, so it should survive, but confirm
  with `OS.get_environment("DYLD_FALLBACK_LIBRARY_PATH")` in a running game.
