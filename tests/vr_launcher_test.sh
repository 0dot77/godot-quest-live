#!/bin/bash
# Mock tests for tools/vr-editor.sh: fake PippinVR.app / Newt config / Godot binary,
# then a real Godot (headless) run proving the editor process inherits a ready env.
# Run: tests/vr_launcher_test.sh   (GODOT=... to override the binary)
set -uo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
launcher="$repo/tools/vr-editor.sh"
REAL_GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
tmpbase="${TMPDIR:-/tmp}"; tmp="$(mktemp -d "${tmpbase%/}/quest_live_vr.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
fails=0

ok()   { echo "  ok   $1"; }
fail() { echo "  FAIL $1${2:+: $2}"; fails=$((fails + 1)); }
expect_contains() { case "$2" in *"$3"*) ok "$1" ;; *) fail "$1" "missing '$3' in: $2" ;; esac; }

# Clean env so the developer's shell can't leak into the cases.
run() { env -u XR_RUNTIME_JSON -u VK_ICD_FILENAMES -u DYLD_FALLBACK_LIBRARY_PATH -u QUEST_LIVE_VR \
	NEWT_STATE_DIR="$tmp/newt-empty" "$@"; }

app="$tmp/PippinVR.app"
mkdir -p "$app/Contents/Resources/OpenXR" "$app/Contents/Frameworks/Monado"
: > "$app/Contents/Frameworks/Monado/libopenxr_monado.dylib"
cat > "$app/Contents/Resources/OpenXR/monado-runtime.json" <<'J'
{"file_format_version":"1.0.0","runtime":{"name":"Mock Monado","library_path":"../../Frameworks/Monado/libopenxr_monado.dylib"}}
J
echo '{}' > "$app/Contents/Resources/OpenXR/MoltenVK_icd.json"

fake="$tmp/fake-godot"
cat > "$fake" <<'F'
#!/bin/bash
echo "ARGS=$*"
echo "XR_RUNTIME_JSON=$XR_RUNTIME_JSON"
echo "VK_ICD_FILENAMES=$VK_ICD_FILENAMES"
echo "DYLD_FALLBACK_LIBRARY_PATH=$DYLD_FALLBACK_LIBRARY_PATH"
echo "QUEST_LIVE_VR=$QUEST_LIVE_VR"
F
chmod +x "$fake"

echo "vr_launcher_test"

# 1. Bundled PippinVR.app layout -> env derived like DirectMonadoSession.
out="$(run PIPPINVR_APP="$app" "$launcher" --print-env)"
expect_contains "bundle runtime" "$out" "XR_RUNTIME_JSON=$app/Contents/Resources/OpenXR/monado-runtime.json"
expect_contains "bundle icd" "$out" "VK_ICD_FILENAMES=$app/Contents/Resources/OpenXR/MoltenVK_icd.json"
expect_contains "bundle dyld" "$out" "DYLD_FALLBACK_LIBRARY_PATH=$app/Contents/Frameworks/Monado"
expect_contains "quest link log" "$out" "QUEST_LINK_LOG=info"

# 2. Nothing installed -> clear failure, nonzero exit.
out="$(run PIPPINVR_APP="$tmp/none.app" "$launcher" --print-env 2>&1)"; rc=$?
[ $rc -ne 0 ] && ok "missing runtime exits nonzero" || fail "missing runtime exits nonzero"
expect_contains "missing runtime message" "$out" "Monado runtime manifest not found"

# 3. Newt session-manager config fallback.
mkdir -p "$tmp/newt"
printf '{"runtime":"%s","icd":"%s"}\n' "$app/Contents/Resources/OpenXR/monado-runtime.json" \
	"$app/Contents/Resources/OpenXR/MoltenVK_icd.json" > "$tmp/newt/config.json"
out="$(run PIPPINVR_APP="$tmp/none.app" NEWT_STATE_DIR="$tmp/newt" "$launcher" --print-env)"
expect_contains "newt config runtime" "$out" "XR_RUNTIME_JSON=$app/Contents/Resources/OpenXR/monado-runtime.json"

# 4. Explicit XR_RUNTIME_JSON wins over the bundle; stale explicit path falls through.
alt="$tmp/alt-runtime.json"; cp "$app/Contents/Resources/OpenXR/monado-runtime.json" "$alt"
out="$(run PIPPINVR_APP="$app" XR_RUNTIME_JSON="$alt" "$launcher" --print-env)"
expect_contains "explicit override" "$out" "XR_RUNTIME_JSON=$alt"
out="$(run PIPPINVR_APP="$app" XR_RUNTIME_JSON="$tmp/stale.json" "$launcher" --print-env)"
expect_contains "stale override ignored" "$out" "XR_RUNTIME_JSON=$app/Contents/Resources/OpenXR/monado-runtime.json"

# 5. Editor launch: env and args reach the (fake) Godot process.
out="$(run PIPPINVR_APP="$app" GODOT="$fake" "$launcher" -- --verbose)"
expect_contains "editor args" "$out" "ARGS=--editor --path $repo --rendering-driver vulkan --rendering-method mobile --verbose"
expect_contains "editor inherits runtime" "$out" "XR_RUNTIME_JSON=$app/Contents/Resources/OpenXR/monado-runtime.json"
expect_contains "editor inherits marker" "$out" "QUEST_LIVE_VR=1"
out="$(run PIPPINVR_APP="$app" GODOT="$fake" QUEST_LIVE_RENDERING_DRIVER= "$launcher")"
expect_contains "driver omitted when empty" "$out" "ARGS=--editor --path $repo"$'\n'

# 6. Real Godot: --check runs vr.gd status() inside a process that inherited the env.
if [ -x "$REAL_GODOT" ]; then
	out="$(run PIPPINVR_APP="$app" GODOT="$REAL_GODOT" "$launcher" --check 2>/dev/null)"; rc=$?
	[ $rc -eq 0 ] && ok "real godot --check exit 0" || fail "real godot --check exit 0" "rc=$rc"
	expect_contains "real godot status ok" "$out" '"ok":true'
	out="$(run GODOT="$REAL_GODOT" "$REAL_GODOT" --headless --path "$repo" --script "$repo/tools/vr_status.gd" 2>/dev/null)"; rc=$?
	[ $rc -eq 1 ] && ok "plain godot reports not ready" || fail "plain godot reports not ready" "rc=$rc"
	expect_contains "plain godot message" "$out" "XR_RUNTIME_JSON is not set"
	# GDScript unit tests, run as a child of the launcher env.
	out="$(run PIPPINVR_APP="$app" QUEST_LIVE_VR_EXPECT_OK=1 bash -c \
		'eval "$("$0" --print-env | sed "s/^/export /")" && exec "$1" --headless --path "$2" --script "$2/tests/vr_test.gd"' \
		"$launcher" "$REAL_GODOT" "$repo" 2>&1)"
	expect_contains "gdscript vr_test" "$out" "vr_test: PASS"
else
	echo "  skip real Godot checks ($REAL_GODOT not found)"
fi

[ $fails -eq 0 ] && echo "vr_launcher_test: PASS" || echo "vr_launcher_test: FAIL ($fails)"
exit $((fails > 0))
