@tool
extends EditorExportPlugin

const CLIENT = "res://addons/quest_live/client.gd.txt"
var key: PackedByteArray

func _get_name() -> String:
	return "QuestLiveDebug"

func _export_begin(features: PackedStringArray, debug: bool, _path: String, _flags: int) -> void:
	if debug and "android" in features and key.size() == 32:
		add_file("res://quest_live.key", key, false)
		add_file("res://quest_live.client", FileAccess.get_file_as_bytes(CLIENT), false)

func _export_file(path: String, _type: String, _features: PackedStringArray) -> void:
	if path == CLIENT:
		skip()
