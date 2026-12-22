#!/bin/bash
# Run only on the isolated package fixture. Trigger an actual editor save.
set -euo pipefail
cd "$(dirname "$0")/.."
test "$(pwd -P)" = "${QUEST_FIXTURE_DIR:-}"
godot=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
cp addons/quest_live/plugin.gd plugin.backup
trap 'mv plugin.backup addons/quest_live/plugin.gd' EXIT
sed -i '' '/add_dock(dock)/a\
	_test_saved.call_deferred()
s/bridge.start(exporter.key)/bridge.start(exporter.key, 26205)/
' addons/quest_live/plugin.gd
cat >>addons/quest_live/plugin.gd <<'GD'

func _test_saved() -> void:
	await get_tree().create_timer(0.5).timeout
	var scene := EditorInterface.get_edited_scene_root()
	if not scene:
		get_tree().quit(1)
		return
	var node := MeshInstance3D.new()
	node.name = "NewBox"
	node.mesh = BoxMesh.new()
	scene.add_child(node)
	node.owner = scene
	var selection := EditorInterface.get_selection()
	selection.clear()
	selection.add_node(node)
	_mark_selected(true)
	var manager := get_undo_redo()
	var history := manager.get_history_undo_redo(manager.get_object_history_id(node))
	if not node.is_in_group("quest_live") or not history.undo() or node.is_in_group("quest_live"):
		get_tree().quit(1)
		return
	if not history.redo() or not node.is_in_group("quest_live"):
		get_tree().quit(1)
		return
	print("Editor sync Undo/Redo PASS")
	var spatial = bridge.extension
	if not spatial or spatial.root != scene:
		get_tree().quit(1)
		return
	var preview := PackedInt32Array([3, 3]).to_byte_array() + PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP]).to_byte_array() + PackedInt32Array([0, 1, 2]).to_byte_array()
	if not spatial.show_room(preview):
		get_tree().quit(1)
		return
	var panel = spatial.placed.get_connections()[0].callable.get_object()
	panel.editing.button_pressed = true
	var moved := Transform3D(Basis.IDENTITY, Vector3.RIGHT)
	spatial._place(["NewBox", node.transform, moved, true])
	if node.transform != moved or not history.undo() or node.position != Vector3.ZERO or not history.redo() or node.transform != moved:
		get_tree().quit(1)
		return
	print("Spatial placement Undo/Redo PASS")
	auto_reload.button_pressed = true
	EditorInterface.save_scene_as(scene.scene_file_path, false)
	await get_tree().create_timer(0.8).timeout
	if bridge.bundle.is_empty():
		get_tree().quit(1)
		return
	var bytes := bridge.bundle
	var offset := 4 + bytes.decode_u32(0)
	var result = bytes_to_var(bytes.slice(4, offset))
	var scene_text := ""
	for item in result[2]:
		if item[0] == "0.tscn":
			scene_text = bytes.slice(offset, offset + item[1]).decompress(item[2], FileAccess.COMPRESSION_ZSTD).get_string_from_utf8()
		offset += item[1]
	if not "NewBox" in scene_text or "RoomPreview" in scene_text or "RoomPreview" in FileAccess.get_file_as_string(scene.scene_file_path):
		get_tree().quit(1)
		return
	print("Editor save reload PASS")
	get_tree().quit()
GD
"$godot" --headless --xr-mode off --editor --max-fps 60 --quit-after 20000 sample/main.tscn 2>&1 | tee editor-test.log
grep -q 'Editor save reload PASS' editor-test.log
! grep -q 'SCRIPT ERROR' editor-test.log || exit 1
