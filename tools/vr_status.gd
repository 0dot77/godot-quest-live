extends SceneTree
## Prints addons/quest_live/vr.gd status() for the current process env.
## Exit code 0 when ready, 1 otherwise. Used by `tools/vr-editor.sh --check`.

func _init() -> void:
	var s: Dictionary = load("res://addons/quest_live/vr.gd").status()
	print(JSON.stringify(s))
	quit(0 if s.ok else 1)
