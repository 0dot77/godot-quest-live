#!/bin/bash
# Launch the Godot editor with the PippinVR USB Direct (Monado) OpenXR runtime
# environment, so the editor and every game it runs (F5/F6) inherit it.
# Only this process tree gets the variables; your login shell is untouched.
#
# Usage: tools/vr-editor.sh [--print-env | --check] [-- extra Godot args]
#
# Resolution order (first hit wins), mirroring PippinVR's DirectMonadoSession:
#   1. XR_RUNTIME_JSON / VK_ICD_FILENAMES already set and pointing at files
#   2. $PIPPINVR_APP/Contents/Resources/OpenXR/{monado-runtime.json,MoltenVK_icd.json}
#      (default PIPPINVR_APP=/Applications/PippinVR.app)
#   3. $NEWT_STATE_DIR/config.json keys "runtime" / "icd"
#      (default NEWT_STATE_DIR=~/Library/Application Support/Newt)
# DYLD_FALLBACK_LIBRARY_PATH = <runtime json>/../../../Frameworks/Monado unless set.
#
# Env knobs: GODOT (binary), QUEST_LIVE_PROJECT (project dir, default repo root),
# QUEST_LIVE_RENDERING_DRIVER (default vulkan; empty string = don't pass).
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
root="$(dirname "$here")"
if [[ "$root" == */addons/quest_live ]]; then
	root="$(cd "$root/../.." && pwd)"
fi
PROJECT="${QUEST_LIVE_PROJECT:-$root}"
PIPPINVR_APP="${PIPPINVR_APP:-/Applications/PippinVR.app}"
NEWT_STATE_DIR="${NEWT_STATE_DIR:-$HOME/Library/Application Support/Newt}"
DRIVER="${QUEST_LIVE_RENDERING_DRIVER-vulkan}"

mode=run
case "${1:-}" in
	--print-env) mode=print; shift ;;
	--check) mode=check; shift ;;
	-h|--help) sed -n '2,19p' "$0"; exit 0 ;;
esac
[ "${1:-}" = "--" ] && shift

die() { echo "vr-editor: $*" >&2; exit 1; }

newt_value() {
	local cfg="$NEWT_STATE_DIR/config.json"
	[ -f "$cfg" ] || return 1
	plutil -extract "$1" raw -o - "$cfg" 2>/dev/null
}

resolve() { # $1 env value, $2 bundled file name, $3 newt key
	if [ -n "$1" ] && [ -f "$1" ]; then echo "$1"; return; fi
	local bundled="$PIPPINVR_APP/Contents/Resources/OpenXR/$2"
	if [ -f "$bundled" ]; then echo "$bundled"; return; fi
	local v
	if v="$(newt_value "$3")" && [ -n "$v" ] && [ -f "$v" ]; then echo "$v"; return; fi
	return 1
}

runtime="$(resolve "${XR_RUNTIME_JSON:-}" monado-runtime.json runtime)" \
	|| die "Monado runtime manifest not found (install PippinVR at $PIPPINVR_APP or set XR_RUNTIME_JSON)"
icd="$(resolve "${VK_ICD_FILENAMES:-}" MoltenVK_icd.json icd)" \
	|| die "MoltenVK ICD manifest not found (set VK_ICD_FILENAMES)"
if [ -n "${DYLD_FALLBACK_LIBRARY_PATH:-}" ]; then
	dyld="$DYLD_FALLBACK_LIBRARY_PATH"
else
	dyld="$(cd "$(dirname "$runtime")/../.." && pwd)/Frameworks/Monado"
fi

export XR_RUNTIME_JSON="$runtime"
export VK_ICD_FILENAMES="$icd"
export DYLD_FALLBACK_LIBRARY_PATH="$dyld"
export QUEST_LINK_LOG="${QUEST_LINK_LOG:-info}"
export MVK_CONFIG_USE_METAL_ARGUMENT_BUFFERS="${MVK_CONFIG_USE_METAL_ARGUMENT_BUFFERS:-0}"
export MVK_CONFIG_USE_MTLHEAP="${MVK_CONFIG_USE_MTLHEAP:-0}"
export QUEST_LIVE_VR=1

if [ "$mode" = print ]; then
	for k in XR_RUNTIME_JSON VK_ICD_FILENAMES DYLD_FALLBACK_LIBRARY_PATH QUEST_LINK_LOG QUEST_LIVE_VR MVK_CONFIG_USE_METAL_ARGUMENT_BUFFERS MVK_CONFIG_USE_MTLHEAP; do
		printf '%s=%s\n' "$k" "${!k}"
	done
	exit 0
fi

[ -d "$dyld" ] || echo "vr-editor: warning: $dyld does not exist" >&2
[ -x "$GODOT" ] || die "Godot binary not executable: $GODOT"

if [ "$mode" = check ]; then
	# Ask a headless Godot (inheriting this env) to evaluate addons/quest_live/vr.gd.
	exec "$GODOT" --headless --xr-mode off --path "$PROJECT" --script "$here/vr_status.gd" "$@"
fi

args=(--editor --path "$PROJECT")
[ -n "$DRIVER" ] && args+=(--rendering-driver "$DRIVER" --rendering-method mobile)
# Exec the binary directly: `open -a` would go through LaunchServices and drop the env.
exec "$GODOT" "${args[@]}" "$@"
