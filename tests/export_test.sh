#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
godot=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -R project.godot export_presets.cfg addons sample "$work/"
cd "$work"
sed -i '' '/add_export_plugin(exporter)/a\
	test_export.call_deferred()
' addons/quest_live/plugin.gd
cat >> addons/quest_live/plugin.gd <<'GD'

func test_export() -> void:
	await get_tree().create_timer(0.5).timeout
	var platform := EditorExportPlatformAndroid.new()
	var preset := platform.create_preset()
	for debug in [true, false]:
		var file := "debug.zip" if debug else "release.zip"
		var result := platform.export_zip(preset, debug, OS.get_environment("QUEST_TEST_DIR").path_join(file))
		if result != OK:
			get_tree().quit(1)
			return
	get_tree().quit()
GD
QUEST_TEST_DIR="$work" "$godot" --editor --headless --xr-mode off --quit-after 3000 --max-fps 60
unzip -Z1 debug.zip > debug.list
unzip -Z1 release.zip > release.list
grep -qx quest_live.client debug.list
grep -qx quest_live.key debug.list
! grep -Eq 'quest_live\.(client|key)|client\.gd' release.list || exit 1
echo "Debug/release export PASS"
