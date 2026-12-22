@tool
extends RefCounted

const PORTS := [6007, 6010, 6088]


static func run(adb_path: String, serial: String, package: String, launch: bool, reconnect: bool = false, apk: String = "") -> Dictionary:
	var adb := adb_path.strip_edges()
	if adb.is_empty():
		adb = _discover()
		if adb.is_empty():
			return _result(false, "ADB not found. Install Android SDK Platform-Tools or set the ADB path.")

	serial = serial.strip_edges()
	package = package.strip_edges()
	if launch:
		var package_pattern := RegEx.create_from_string("^[A-Za-z][A-Za-z0-9_]*(\\.[A-Za-z][A-Za-z0-9_]*)+$")
		if package_pattern.search(package) == null:
			return _result(false, "Set the Android package ID from the Quest export preset.")

	var devices := _execute(adb, ["devices"])
	if devices.code != 0:
		return _failure("Could not list devices using " + adb, devices)

	var states := {}
	for line in (devices.output as String).split("\n"):
		var fields := line.strip_edges().split("\t", false, 1)
		if fields.size() == 2:
			states[fields[0]] = fields[1]
	if serial.is_empty():
		var ready: Array = states.keys().filter(func(id): return states[id] == "device")
		if ready.size() > 1:
			return _result(false, "Multiple ADB devices are ready. Set the Quest serial.")
		if ready.size() == 1:
			serial = ready[0]
		elif states.size() == 1:
			serial = states.keys()[0]
		else:
			return _result(false, "No ready ADB device. Connect the Quest and approve USB debugging.")
	var state: String = states.get(serial, "disconnected")
	if state != "device":
		return _result(false, "Device is %s. Check USB debugging approval." % state)
	if not launch and not reconnect:
		return _result(true, "ADB device ready.")

	var target := PackedStringArray(["-s", serial])
	if launch and not apk.is_empty():
		if not FileAccess.file_exists(apk):
			return _result(false, "Build the Quest debug APK first.")
		var model := _execute(adb, target + PackedStringArray(["shell", "getprop", "ro.product.model"]))
		if model.code != 0 or not model.output.to_lower().contains("quest"):
			return _result(false, "Could not verify Quest model. APK installation skipped.")
		var install := _execute(adb, target + PackedStringArray(["install", "-r", apk]))
		if install.code != 0 or not install.output.contains("Success"):
			return _failure("APK installation failed", install)
	for port in PORTS:
		var endpoint := "tcp:%d" % port
		var reverse := _execute(adb, target + PackedStringArray(["reverse", endpoint, endpoint]))
		if reverse.code != 0:
			return _failure("Could not reverse " + endpoint, reverse)

	if reconnect:
		return _result(true, "USB forwarding restored without restarting the app.")
	var start := target + PackedStringArray(["shell", "am", "start", "-S", "-W",
		"-a", "android.intent.action.MAIN", "-c", "android.intent.category.LAUNCHER"])
	var activity := _execute(adb, start + PackedStringArray([package]))
	if not _started(activity):
		activity = _execute(adb, start + PackedStringArray(["-n", package + "/com.godot.game.GodotAppLauncher"]))
		if not _started(activity):
			return _failure("Could not launch %s. Check that its debug APK is installed" % package, activity)
	return _result(true, "Started %s with USB forwarding." % package)


static func _discover() -> String:
	var executable := "adb.exe" if OS.has_feature("windows") else "adb"
	var path_separator := ";" if OS.has_feature("windows") else ":"
	var paths := OS.get_environment("PATH").split(path_separator, false)
	for variable in ["ANDROID_HOME", "ANDROID_SDK_ROOT"]:
		var sdk := OS.get_environment(variable)
		if not sdk.is_empty():
			paths.append(sdk.path_join("platform-tools"))
	var home := OS.get_environment("HOME")
	if not home.is_empty():
		paths.append(home.path_join("Library/Android/sdk/platform-tools"))
		paths.append(home.path_join("Android/Sdk/platform-tools"))
	paths.append("/opt/homebrew/bin")
	paths.append("/usr/local/bin")
	for directory in paths:
		var candidate := directory.path_join(executable)
		if FileAccess.file_exists(candidate) and _execute(candidate, ["version"]).code == 0:
			return candidate
	return ""


static func _started(activity: Dictionary) -> bool:
	return activity.code == 0 and not activity.output.contains("Error:") \
		and not activity.output.contains("Error type ") and not activity.output.contains("Status: timeout")


static func _execute(adb: String, args: PackedStringArray) -> Dictionary:
	var output: Array = []
	var code := OS.execute(adb, args, output, true)
	return {"code": code, "output": "".join(output).strip_edges()}


static func _failure(step: String, command: Dictionary) -> Dictionary:
	var detail: String = command.output
	if detail.is_empty():
		detail = "ADB exit code %d" % command.code
	return _result(false, "%s. %s" % [step, detail])


static func _result(ok: bool, message: String) -> Dictionary:
	return {"ok": ok, "message": message}

# Worker entry point. Only install a freshly exported debug build from the
# matching project and receiver. Never run arbitrary preset names via a shell.
static func rebuild(adb_path: String, serial: String, package: String, key: PackedByteArray) -> Dictionary:
	var config := ConfigFile.new()
	if config.load("res://export_presets.cfg") != OK:
		return _result(false, "Create an Android export preset first.")
	var matches := PackedStringArray()
	for section in config.get_sections():
		if config.get_value(section, "platform", "") == "Android" and config.get_value(section + ".options", "package/unique_name", "") == package:
			matches.append(config.get_value(section, "name", ""))
	if matches.size() != 1 or matches[0].is_empty() or matches[0].begins_with("-") or package.is_empty() or "$" in package:
		return _result(false, "Use one Android preset with this exact package ID.")
	var ready := run(adb_path, serial, package, false)
	if not ready.ok:
		return ready
	var apk := ProjectSettings.globalize_path("res://.godot/quest-live-%d.apk" % Time.get_ticks_usec())
	var output := []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--xr-mode", "off", "--path", ProjectSettings.globalize_path("res://"), "--export-debug", matches[0], apk], output, true)
	var result := _result(false, "Debug export failed. Check Android export settings and build templates.")
	var zip := ZIPReader.new()
	if code == 0 and zip.open(apk) == OK:
		var valid := key.size() == 32 and zip.read_file("assets/quest_live.key") == key and zip.read_file("assets/quest_live.client") == FileAccess.get_file_as_bytes("res://addons/quest_live/client.gd.txt")
		zip.close()
		if valid:
			result = run(adb_path, serial, package, true, false, apk)
		else:
			result = _result(false, "Debug receiver or project key mismatch. Installation skipped.")
	if FileAccess.file_exists(apk):
		DirAccess.remove_absolute(apk)
	return result
