#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
godot=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
tools/package-addon.sh
archive=build/quest-live-addon.zip
unzip -Z1 "$archive" > "$work/files"
if grep -Ev '^addons/quest_live/' "$work/files" || grep -Ei '\.(apk|key|so|aar|keystore|jks|dylib)$|(^|/)\.\./' "$work/files"; then exit 1; fi
unzip -q "$archive" -d "$work"
test -s "$work/addons/quest_live/LICENSE"
source_root="$PWD"
cd "$work"
check() {
    "$godot" --headless --xr-mode off "$@" 2>&1 | tee run.log
    if grep -Eq 'ERROR:|Failed to load script|Failed to load plugin' run.log; then exit 1; fi
}
cat > project.godot <<'PROJECT'
config_version=5
[application]
config/name="Empty Quest Live project"
[editor_plugins]
enabled=PackedStringArray("res://addons/quest_live/plugin.cfg")
PROJECT
cat > export_presets.cfg <<'PRESET'
[preset.0]
name="Second project"
platform="Android"
export_filter="all_resources"
include_filter=""
exclude_filter=""
[preset.0.options]
package/unique_name="org.example.secondproject"
PRESET
check --import
grep -q 'quest_live' .godot/editor/project_metadata.cfg
rm -rf addons/quest_live
unzip -q "$source_root/build/quest-live-spatial.zip"
sed -i '' 's|addons/quest_live/|addons/quest_live_spatial/|' project.godot
check --import
check --editor --quit-after 10
unzip -q "$source_root/build/quest-live-addon.zip"
cd "$source_root"
cp -R project.godot export_presets.cfg sample tests openxr_action_map.tres "$work/"
cd "$work"
check --import
export QUEST_FIXTURE_DIR="$(pwd -P)"
check -s tests/generate_model.gd
check --import
check --editor --quit-after 40 sample/main.tscn
check --quit-after 10
for suite in live adb runtime iteration reload sample_spatial spatial; do
    check --max-fps 90 -s "tests/${suite}_test.gd"
done
tests/editor_reload_test.sh
tests/export_test.sh
echo "Packaged addon PASS"
