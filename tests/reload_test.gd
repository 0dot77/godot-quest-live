extends SceneTree

const Server = preload("res://addons/quest_live/server.gd")
var host := Server.new()
var client
var scene_path := "res://build/reload-fixture.tscn"
var asset := "res://build/reload-model.tscn"
var texture := "res://build/reload-texture.res"

func _initialize():
	run.call_deferred()

func run():
	DirAccess.make_dir_recursive_absolute("res://build")
	var scene := Node3D.new()
	scene.name = "World"
	var packed := PackedScene.new()
	packed.pack(scene)
	ResourceSaver.save(packed, scene_path)
	scene.scene_file_path = scene_path
	root.add_child(scene)
	current_scene = scene
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string("res://addons/quest_live/client.gd.txt")
	if script.reload() != OK:
		quit(1)
		return
	client = script.new()
	scene.add_child(client)
	client.key = Crypto.new().generate_random_bytes(32)
	client.port = 26152
	client.set_process(true)
	if host.start(client.key, client.port) != OK:
		quit(1)
		return
	var width := 3584 if "--large" in OS.get_cmdline_user_args() else 512
	var image := Image.create_from_data(width, width, false, Image.FORMAT_RGB8, Crypto.new().generate_random_bytes(width * width * 3))
	var tex := ImageTexture.create_from_image(image)
	ResourceSaver.save(tex, texture)
	var model := MeshInstance3D.new()
	model.name = "Model"
	model.mesh = SphereMesh.new()
	model.material_override = StandardMaterial3D.new()
	model.material_override.albedo_texture = load(texture)
	packed.pack(model)
	ResourceSaver.save(packed, asset)
	model.free()
	var editor := Node3D.new()
	editor.name = "World"
	var instance: Node = load(asset).instantiate()
	editor.add_child(instance)
	instance.owner = editor
	packed.pack(editor)
	ResourceSaver.save(packed, scene_path)
	host.send_scene(scene_path)
	print("Bundle ", host.bundle.size(), " bytes ", host.dependencies, host.reload_status)
	DirAccess.remove_absolute(asset)
	DirAccess.remove_absolute(texture)
	if host.bundle.size() < 180000 or not await receive(true) or not current_scene.has_node("Model"):
		fail("add")
		return
	if host.resumed_at < host.CHUNK:
		fail("restart instead of resume")
		return
	print("Resumed at byte ", host.resumed_at)
	var received := current_scene.get_node("Model") as MeshInstance3D
	if not received.mesh is SphereMesh or received.material_override.albedo_texture.get_image().get_data() != image.get_data():
		fail("resource mismatch")
		return
	# Cancel an active upload and discard its temporary file, leaving the
	# current instance and the transport available for another edit.
	ResourceSaver.save(tex, texture)
	var model_copy := PackedScene.new()
	model_copy.pack(instance)
	ResourceSaver.save(model_copy, asset)
	host.send_scene(scene_path)
	for i in 180:
		host.poll()
		await process_frame
		if host.offset >= host.CHUNK:
			break
	var partial: String = client.incoming_path
	host.cancel_reload()
	for i in 180:
		host.poll()
		await process_frame
		if client.incoming == null:
			break
	if partial.is_empty() or FileAccess.file_exists(partial) or host.reload_status != "cancelled" or current_scene.get_node("Model") != received:
		fail("cancel")
		return
	DirAccess.remove_absolute(asset)
	DirAccess.remove_absolute(texture)
	print("Transfer cancellation and cleanup PASS")
	instance.free()
	var replacement := MeshInstance3D.new()
	replacement.mesh = BoxMesh.new()
	replacement.name = "Model"
	editor.add_child(replacement)
	replacement.owner = editor
	replacement.add_to_group("quest_live", true)
	packed.pack(editor)
	ResourceSaver.save(packed, scene_path)
	host.send_scene(scene_path)
	if not await receive() or not current_scene.get_node("Model").mesh is BoxMesh:
		fail("replace")
		return
	editor.scene_file_path = scene_path
	replacement.position.x = 0.375
	host.snapshot(editor)
	for i in 150:
		host.poll()
		await process_frame
		if host.confirmed == host.body.sha256_text():
			break
	if current_scene.get_node("Model").position.x != 0.375:
		fail("post-swap edits")
		return
	replacement.free()
	host.snapshot(editor)
	packed.pack(editor)
	ResourceSaver.save(packed, scene_path)
	host.send_scene(scene_path)
	if not await receive() or current_scene.has_node("Model"):
		fail("delete")
		return
	if OS.has_environment("QUEST_FIXTURE_DIR"):
		var glb: PackedScene = load("res://testmodel.glb")
		var imported := glb.instantiate()
		editor.add_child(imported)
		imported.owner = editor
		packed.pack(editor)
		ResourceSaver.save(packed, scene_path)
		host.send_scene(scene_path)
		if not await receive():
			fail("imported model")
			return
		var meshes := current_scene.find_children("*", "MeshInstance3D", true, false)
		if meshes.is_empty() or not meshes[0].mesh is ArrayMesh or not meshes[0].mesh.surface_get_material(0).albedo_texture:
			fail("GLB material")
			return
		print("Imported GLB with texture PASS")
	var player := Node.new()
	player.name = "Player"
	editor.add_child(player)
	player.owner = editor
	var script_file := "res://build/reload-player.gd"
	var helper := "res://build/reload-helper.gd"
	FileAccess.open(helper, FileAccess.WRITE).store_string("extends RefCounted\nconst ANSWER = 19\n")
	FileAccess.open(script_file, FileAccess.WRITE).store_string("""extends Node
const Helper = preload("reload-helper.gd")
var score := 1
var _private := 4
@export var spawn := 7
func answer(): return Helper.ANSWER
""")
	player.set_script(load(script_file))
	packed.pack(editor)
	ResourceSaver.save(packed, scene_path)
	host.send_scene(scene_path)
	if not await receive() or current_scene.get_node("Player").answer() != 19:
		fail("new script with preload")
		return
	var runtime := current_scene.get_node("Player")
	runtime.score = 81
	runtime.spawn = 90
	runtime._private = 82
	FileAccess.open(helper, FileAccess.WRITE).store_string("extends RefCounted\nconst ANSWER = 23\n")
	host.send_scene(scene_path)
	DirAccess.remove_absolute(helper)
	DirAccess.remove_absolute(script_file)
	if not await receive():
		fail("second script")
		return
	runtime = current_scene.get_node("Player")
	if runtime.score != 81 or runtime.spawn != 7 or runtime._private != 4 or runtime.answer() != 23:
		fail("automatic state and dependency refresh")
		return
	print("New scripts, relative preload, automatic state and editor defaults PASS")
	var before := current_scene
	host.send_scene("res://sample/main.tscn")
	if await receive() or host.reload_status != "rejected" or host.rejection != "P" or current_scene != before:
		fail("wrong scene")
		return
	# Exercise the real sample root script and state hooks too.
	var source := load("res://sample/main.tscn") as PackedScene
	var lab := source.instantiate()
	root.add_child(lab)
	client.reparent(lab, false)
	current_scene = lab
	before.free()
	lab.presses = 17
	host.send_scene("res://sample/main.tscn")
	if not await receive() or current_scene.presses != 17 or client.get_parent() != current_scene:
		fail("sample state")
		return
	editor.free()
	DirAccess.remove_absolute(scene_path)
	host.server.stop()
	print("Scene reload PASS · reconnect, external texture, model add/replace/remove, live edits, rollback")
	quit()

func receive(drop := false) -> bool:
	for i in 4000:
		host.poll()
		if drop and host.offset > 0:
			client.peer.disconnect_from_host()
			drop = false
		if host.reload_status in ["applied", "rejected"]:
			return host.reload_status == "applied" and not drop
		await process_frame
	return false

func fail(step: String):
	push_error(step + " failed · " + host.reload_status)
	quit(1)
