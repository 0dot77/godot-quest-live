extends SceneTree
## Mock tests for addons/quest_live/vr.gd (no headset, no PippinVR install).
## Run: /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script tests/vr_test.gd

const VR := preload("res://addons/quest_live/vr.gd")

var failures := 0
var fix := ""


func _init() -> void:
	fix = ProjectSettings.globalize_path("user://vr_test_fixture")
	_make_fixture()
	var good := _env()

	_expect("all set", VR.status_from(good), true, "PippinVR runtime ready: Mock Monado")
	_expect("empty env", VR.status_from({}), false, "XR_RUNTIME_JSON is not set")
	_expect("missing runtime file", VR.status_from(_with(good, "XR_RUNTIME_JSON", fix + "/nope.json")), false, "file not found")
	_expect("bad json", VR.status_from(_with(good, "XR_RUNTIME_JSON", fix + "/bad.json")), false, "not valid JSON")
	_expect("no library_path", VR.status_from(_with(good, "XR_RUNTIME_JSON", fix + "/nolib.json")), false, "no runtime.library_path")
	_expect("missing runtime lib", VR.status_from(_with(good, "XR_RUNTIME_JSON", fix + "/missinglib.json")), false, "runtime library not found")
	_expect("missing icd", VR.status_from(_with(good, "VK_ICD_FILENAMES", "")), false, "VK_ICD_FILENAMES is not set")
	_expect("bad icd", VR.status_from(_with(good, "VK_ICD_FILENAMES", fix + "/x.json")), false, "VK_ICD_FILENAMES file not found")
	_expect("missing dyld", VR.status_from(_with(good, "DYLD_FALLBACK_LIBRARY_PATH", "")), false, "DYLD_FALLBACK_LIBRARY_PATH is not set")
	_expect("bad dyld", VR.status_from(_with(good, "DYLD_FALLBACK_LIBRARY_PATH", fix + "/nodir")), false, "no existing directory")
	_expect("no launcher marker", VR.status_from(_with(good, "QUEST_LIVE_VR", "")), false, "QUEST_LIVE_VR marker missing")

	var live: Dictionary = VR.status()
	_check("status() shape", live.has("ok") and typeof(live.ok) == TYPE_BOOL and typeof(live.message) == TYPE_STRING, str(live))
	# Under tests/vr_launcher_test.sh the real launcher env is inherited: require ok.
	if OS.get_environment("QUEST_LIVE_VR_EXPECT_OK") == "1":
		_check("inherited env ready", live.ok, live.message)

	print("vr_test: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures else 0)


func _env() -> Dictionary:
	return {
		XR_RUNTIME_JSON = fix + "/App/Contents/Resources/OpenXR/monado-runtime.json",
		VK_ICD_FILENAMES = fix + "/App/Contents/Resources/OpenXR/MoltenVK_icd.json",
		DYLD_FALLBACK_LIBRARY_PATH = fix + "/App/Contents/Frameworks/Monado",
		QUEST_LIVE_VR = "1",
	}


func _with(env: Dictionary, key: String, value: String) -> Dictionary:
	var e := env.duplicate()
	e[key] = value
	return e


func _make_fixture() -> void:
	DirAccess.make_dir_recursive_absolute(fix + "/App/Contents/Resources/OpenXR")
	DirAccess.make_dir_recursive_absolute(fix + "/App/Contents/Frameworks/Monado")
	_write(fix + "/App/Contents/Frameworks/Monado/libopenxr_monado.dylib", "")
	_write(fix + "/App/Contents/Resources/OpenXR/monado-runtime.json", JSON.stringify({
		file_format_version = "1.0.0",
		runtime = {name = "Mock Monado", library_path = "../../Frameworks/Monado/libopenxr_monado.dylib"},
	}))
	_write(fix + "/App/Contents/Resources/OpenXR/MoltenVK_icd.json", "{}")
	_write(fix + "/bad.json", "{not json")
	_write(fix + "/nolib.json", JSON.stringify({runtime = {name = "x"}}))
	_write(fix + "/missinglib.json", JSON.stringify({runtime = {library_path = "./gone.dylib"}}))


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _expect(name: String, s: Dictionary, ok: bool, needle: String) -> void:
	_check(name, s.ok == ok and String(s.message).contains(needle), str(s))


func _check(name: String, cond: bool, detail: String) -> void:
	if cond:
		print("  ok   %s" % name)
	else:
		failures += 1
		printerr("  FAIL %s: %s" % [name, detail])
