@tool
extends RefCounted
## PippinVR USB Direct readiness check for the Godot editor process.
##
## The editor must be started by tools/vr-editor.sh so that the PippinVR
## (Monado) OpenXR runtime environment is inherited by the editor and by every
## game instance it runs (F5 / F6). This script only inspects that inherited
## environment; it never initializes OpenXR inside the editor.

const ENV_KEYS := [
	"XR_RUNTIME_JSON",
	"VK_ICD_FILENAMES",
	"DYLD_FALLBACK_LIBRARY_PATH",
	"QUEST_LIVE_VR",
]


## Readiness of the runtime environment inherited by this editor process.
static func status() -> Dictionary:
	var env := {}
	for key in ENV_KEYS:
		env[key] = OS.get_environment(key)
	return status_from(env)


## Testable core: evaluates an environment dictionary (missing key == "").
static func status_from(env: Dictionary) -> Dictionary:
	var problems: PackedStringArray = []

	var runtime_json := String(env.get("XR_RUNTIME_JSON", ""))
	var runtime_name := ""
	if runtime_json.is_empty():
		problems.append("XR_RUNTIME_JSON is not set; start the editor with tools/vr-editor.sh")
	elif not FileAccess.file_exists(runtime_json):
		problems.append("XR_RUNTIME_JSON file not found: %s" % runtime_json)
	else:
		var manifest := _check_runtime_manifest(runtime_json)
		if manifest.has("error"):
			problems.append(manifest.error)
		else:
			runtime_name = manifest.name

	var icd := String(env.get("VK_ICD_FILENAMES", ""))
	if icd.is_empty():
		problems.append("VK_ICD_FILENAMES is not set (MoltenVK ICD manifest)")
	else:
		for path in icd.split(":", false):
			if not FileAccess.file_exists(path):
				problems.append("VK_ICD_FILENAMES file not found: %s" % path)

	var lib_dir := String(env.get("DYLD_FALLBACK_LIBRARY_PATH", ""))
	if lib_dir.is_empty():
		problems.append("DYLD_FALLBACK_LIBRARY_PATH is not set (Monado frameworks)")
	else:
		var found_dir := false
		for dir in lib_dir.split(":", false):
			if DirAccess.dir_exists_absolute(dir):
				found_dir = true
				break
		if not found_dir:
			problems.append("DYLD_FALLBACK_LIBRARY_PATH has no existing directory: %s" % lib_dir)

	if String(env.get("QUEST_LIVE_VR", "")) != "1":
		problems.append("QUEST_LIVE_VR marker missing; environment was not set by tools/vr-editor.sh")

	if problems.is_empty():
		return {
			ok = true,
			message = "PippinVR runtime ready: %s (%s)" % [runtime_name, runtime_json],
		}
	return {ok = false, message = "; ".join(problems)}


static func _check_runtime_manifest(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	var data = json.data if json.parse(text) == OK else null
	if typeof(data) != TYPE_DICTIONARY:
		return {error = "XR_RUNTIME_JSON is not valid JSON: %s" % path}
	var runtime = data.get("runtime")
	if typeof(runtime) != TYPE_DICTIONARY or String(runtime.get("library_path", "")).is_empty():
		return {error = "XR_RUNTIME_JSON has no runtime.library_path: %s" % path}
	var lib := String(runtime.library_path)
	if lib.is_relative_path():
		lib = path.get_base_dir().path_join(lib).simplify_path()
	# A bare library name (no '/') is resolved by dyld search paths; only check paths.
	if lib.contains("/") and not FileAccess.file_exists(lib):
		return {error = "OpenXR runtime library not found: %s" % lib}
	return {name = String(runtime.get("name", "OpenXR runtime"))}
