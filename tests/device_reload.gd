extends SceneTree
const MAIN := "res://sample/main.tscn"
var server = preload("res://addons/quest_live/server.gd").new()
func _initialize():
	run.call_deferred()
func run():
	if OS.get_environment("QUEST_FIXTURE_DIR") != ProjectSettings.globalize_path("res://").trim_suffix("/"):
		quit(1)
		return
	var zip := ZIPReader.new()
	zip.open(OS.get_environment("QUEST_KEY_APK"))
	if server.start(zip.read_file("assets/quest_live.key"), 26192) != OK:
		quit(1)
		return
	var original := FileAccess.get_file_as_bytes(MAIN)
	var scene = load(MAIN).instantiate()
	var box: Node = load("res://testmodel.glb").instantiate()
	box.name = "NewModel"
	scene.add_child(box)
	box.owner = scene
	box.position = scene.get_node("Cube").position + Vector3.RIGHT * 0.4
	box.scale = Vector3.ONE * 0.14
	var texture := ImageTexture.create_from_image(Image.create_from_data(512, 512, false, Image.FORMAT_RGB8, Crypto.new().generate_random_bytes(786432)))
	ResourceSaver.save(texture, "res://probe.res")
	var hidden := MeshInstance3D.new()
	hidden.name = "TransferFixture"
	hidden.visible = false
	hidden.mesh = BoxMesh.new()
	hidden.material_override = StandardMaterial3D.new()
	hidden.material_override.albedo_texture = load("res://probe.res")
	scene.add_child(hidden)
	hidden.owner = scene
	var probe := Node.new()
	probe.name = "StateProbe"
	scene.add_child(probe)
	probe.owner = scene
	FileAccess.open("res://helper.gd", FileAccess.WRITE).store_string("extends RefCounted\nconst N = 19\n")
	FileAccess.open("res://probe.gd", FileAccess.WRITE).store_string("""extends Node
const Helper = preload("helper.gd")
var score := 1
func _ready():
	verify.call_deferred()
func verify():
	var mesh = get_parent().get_node("NewModel").find_children("*", "MeshInstance3D", true, false)[0]
	print("QuestLiveTest GLB=", mesh.mesh is ArrayMesh, " texture=", mesh.mesh.surface_get_material(0).albedo_texture != null, " result=", Helper.N, " score=",score)
	score += 1
""")
	probe.set_script(load("res://probe.gd"))
	var packed := PackedScene.new()
	packed.pack(scene)
	ResourceSaver.save(packed, MAIN)
	var times := []
	var interrupted := false
	for i in 11:
		if i == 10:
			FileAccess.open(MAIN, FileAccess.WRITE).store_buffer(original)
		else:
			FileAccess.open("res://helper.gd", FileAccess.WRITE).store_string("extends RefCounted\nconst N = %d\n" % (i + 19))
		server.send_scene(MAIN)
		var start := Time.get_ticks_msec()
		while Time.get_ticks_msec() - start < 30000:
			server.poll()
			if i == 3 and not interrupted and server.offset >= 180000:
				server.peer.disconnect_from_host()
				interrupted = true
			if server.reload_status in ["applied", "rejected", "upgrade"]:
				break
			await process_frame
		print("Stage ", i, " ", server.reload_status, " ms ", server.reload_ms, " resumed ", server.resumed_at)
		if server.reload_status != "applied" or (i == 3 and server.resumed_at < 180000):
			quit(1)
			return
		if i != 3 and i != 10:
			times.append(server.reload_ms)
		for j in 45:
			server.poll()
			await process_frame
	times.sort()
	print("Reload median (ms, excluding forced drop and restore) ", times[4])
	scene.free()
	quit()
