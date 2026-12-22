extends SceneTree

const ADB = preload("../addons/quest_live/adb.gd")
const PACKAGE := "com.example.quest"

var failures := 0


func _initialize() -> void:
	var adb: String = get_script().resource_path.get_base_dir().path_join("adb_mock.sh")
	adb = ProjectSettings.globalize_path(adb)
	var log := OS.get_temp_dir().path_join("quest-live-adb-%d.log" % OS.get_process_id())
	OS.set_environment("QUEST_ADB_TEST_LOG", log)
	OS.set_environment("QUEST_ADB_TEST_DEVICES", "quest\tdevice\nother\toffline")
	OS.set_environment("QUEST_ADB_TEST_MODE", "")
	check(ADB.run(adb, "", "", false).ok, "single ready device detected")
	check(not ADB.rebuild(adb, "", PACKAGE, PackedByteArray()).ok, "unmatched Android preset rejected before installation")
	check(FileAccess.get_file_as_string(log) == "devices\n", "detection only lists devices")

	FileAccess.open(log, FileAccess.WRITE).close()
	var worker := Thread.new()
	if worker.start(ADB.run.bind(adb, "", PACKAGE, true)) == OK:
		var result: Dictionary = worker.wait_to_finish()
		check(result.ok, "native launch succeeds on a worker thread")
	else:
		check(false, "worker thread starts")
	check(FileAccess.get_file_as_string(log) == (
		"devices\n-s quest reverse tcp:6007 tcp:6007\n"
		+ "-s quest reverse tcp:6010 tcp:6010\n-s quest reverse tcp:6088 tcp:6088\n"
		+ "-s quest shell am start -S -W -a android.intent.action.MAIN "
		+ "-c android.intent.category.LAUNCHER com.example.quest\n"
	), "launch refreshes all three reverse mappings before restart")

	FileAccess.open(log, FileAccess.WRITE).close()
	check(ADB.run(adb, "quest", PACKAGE, true, false, adb).ok, "initial install and launch")
	check("install -r" in FileAccess.get_file_as_string(log), "APK installed on Quest")
	OS.set_environment("QUEST_MOCK_MODEL", "Phone")
	FileAccess.open(log, FileAccess.WRITE).close()
	check(not ADB.run(adb, "quest", PACKAGE, true, false, adb).ok, "non-Quest model blocked")
	check("install -r" not in FileAccess.get_file_as_string(log), "no install on phone")
	OS.set_environment("QUEST_ADB_TEST_DEVICES", "quest\tdevice\nother\tdevice")
	FileAccess.open(log, FileAccess.WRITE).close()
	check(ADB.run(adb, "quest", "", false, true).ok, "USB reconnect succeeds")
	var commands := FileAccess.get_file_as_string(log)
	check("tcp:6088" in commands and "shell am" not in commands, "reconnect preserves session")
	check("Multiple" in ADB.run(adb, "", "", false).message, "ambiguous target rejected")
	check(ADB.run(adb, "quest", "", false).ok, "explicit target selected")
	check("disconnected" in ADB.run(adb, "missing", "", false).message, "missing target reported")
	OS.set_environment("QUEST_ADB_TEST_DEVICES", "quest\tunauthorized")
	check("unauthorized" in ADB.run(adb, "", "", false).message, "USB authorization reported")
	OS.set_environment("QUEST_ADB_TEST_DEVICES", "quest\toffline")
	check("offline" in ADB.run(adb, "", "", false).message, "offline state reported")
	OS.set_environment("QUEST_ADB_TEST_DEVICES", "")
	check(not ADB.run(adb, "", "", false).ok, "empty inventory rejected")

	OS.set_environment("QUEST_ADB_TEST_DEVICES", "quest\tdevice")
	OS.set_environment("QUEST_ADB_TEST_MODE", "reverse_failure")
	FileAccess.open(log, FileAccess.WRITE).close()
	check("reverse failed" in ADB.run(adb, "", PACKAGE, true).message, "reverse failure reported")
	check("shell am" not in FileAccess.get_file_as_string(log), "failed reverse prevents restart")

	OS.set_environment("QUEST_ADB_TEST_MODE", "fallback")
	check(ADB.run(adb, "", PACKAGE, true).ok, "explicit Godot activity fallback succeeds")
	OS.set_environment("QUEST_ADB_TEST_MODE", "launch_failure")
	check(not ADB.run(adb, "", PACKAGE, true).ok, "activity errors on exit zero reported")
	check(not ADB.run(adb, "", "com.example;bad", true).ok, "invalid package rejected")

	OS.set_environment("QUEST_ADB_TEST_MODE", "")
	OS.set_environment("QUEST_MOCK_MODEL", "Quest 3")
	OS.set_environment("QUEST_ADB_TEST_DEVICES", "quest\tdevice\n192.168.4.12:5555\tdevice")
	OS.set_environment("QUEST_ADB_TEST_USB", "quest device usb:1 product:quest\n192.168.4.12:5555 device product:quest")
	FileAccess.open(log, FileAccess.WRITE).close()
	var wifi := ADB.wireless(adb, "", "enable", {})
	check(wifi.ok and wifi.link.endpoint == "192.168.4.12:5555", "bootstrapped from the only USB transport")
	commands = FileAccess.get_file_as_string(log)
	check("-s quest tcpip 5555" in commands and "-s 192.168.4.12:5555 reverse tcp:6088 tcp:6088" in commands and "shell am" not in commands, "wireless forward without restart")
	FileAccess.open(log, FileAccess.WRITE).close()
	check(ADB.wireless(adb, "", "reconnect", wifi.link).ok and "tcpip" not in FileAccess.get_file_as_string(log), "wireless reconnect needs no cable")
	check(ADB.wireless(adb, "", "disable", wifi.link).ok and "-s quest usb" in FileAccess.get_file_as_string(log), "disable network listener and restore USB")
	OS.set_environment("QUEST_REMOTE_ID", "wrong")
	FileAccess.open(log, FileAccess.WRITE).close()
	check(not ADB.wireless(adb, "", "enable", {}).ok, "reject unexpected remote identity")
	commands = FileAccess.get_file_as_string(log)
	check("-s quest usb" in commands and "5555 reverse" not in commands, "rollback on identity mismatch")
	OS.set_environment("QUEST_REMOTE_ID", "quest")
	OS.set_environment("QUEST_TEST_IP", "8.8.8.8")
	FileAccess.open(log, FileAccess.WRITE).close()
	check(not ADB.wireless(adb, "", "enable", {}).ok and "tcpip" not in FileAccess.get_file_as_string(log), "no public endpoint")
	OS.set_environment("QUEST_ADB_TEST_USB", "quest device usb:1\nother device usb:2")
	check(not ADB.wireless(adb, "", "enable", {}).ok, "ambiguous USB blocked")
	OS.set_environment("QUEST_ADB_TEST_DEVICES", "quest\tdevice")
	var mock_dir := OS.get_temp_dir().path_join("quest-live-tools-%d" % OS.get_process_id())
	DirAccess.make_dir_absolute(mock_dir)
	var discovered := mock_dir.path_join("adb")
	DirAccess.copy_absolute(adb, discovered, 0x1ED) # Mode 0755.
	OS.set_environment("PATH", mock_dir + ":" + OS.get_environment("PATH"))
	check(ADB.run("", "quest", "", false).ok, "empty path discovers ADB on PATH")
	DirAccess.remove_absolute(discovered)
	DirAccess.remove_absolute(mock_dir)
	DirAccess.remove_absolute(log)
	if failures == 0:
		print("ADB mock tests passed.")
	quit(failures)


func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)
