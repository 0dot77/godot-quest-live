extends RefCounted

## Call once from the running scene root. No network code ships with release builds.
static func attach(root: Node) -> Node:
	if not OS.is_debug_build() or not FileAccess.file_exists("res://quest_live.key"):
		return null
	var tree := root.get_tree()
	if tree and tree.has_meta("_quest_live_switch"):
		return tree.get_meta("_quest_live_switch")
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string("res://quest_live.client")
	if script.reload() != OK:
		return null
	var client: Node = script.new()
	root.add_child(client)
	return client
