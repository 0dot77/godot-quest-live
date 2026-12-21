extends SceneTree

func _initialize():
	test.call_deferred()

func test():
	var zip := ZIPReader.new()
	if zip.open("res://build/quest.apk") != OK:
		quit(1)
		return
	var script := GDScript.new()
	script.source_code = zip.read_file("assets/quest_live.client").get_string_from_utf8()
	if script.reload() != OK:
		quit(1)
		return
	var lab = load("res://sample/main.tscn").instantiate()
	root.add_child(lab)
	lab.get_node("Cube").position.x = 99
	var client = script.new()
	lab.add_child(client)
	client.key = zip.read_file("assets/quest_live.key")
	client.set_process(true)
	for i in 360:
		await process_frame
		if client.last != "" and lab.get_node("Cube").position.x != 99:
			print("Running editor -> packaged APK client PASS, frame ", lab.frames)
			quit(0)
			return
	push_error("No editor snapshot applied")
	quit(1)
