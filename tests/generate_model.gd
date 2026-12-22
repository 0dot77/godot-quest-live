extends SceneTree

# Only called inside the disposable package test project.
func _initialize():
	if OS.get_environment("QUEST_FIXTURE_DIR") != ProjectSettings.globalize_path("res://").trim_suffix("/"):
		quit(1)
		return
	var scene := Node3D.new()
	var mesh := MeshInstance3D.new()
	mesh.name = "Crate"
	scene.add_child(mesh)
	mesh.mesh = BoxMesh.new()
	var material := StandardMaterial3D.new()
	var image := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	material.albedo_texture = ImageTexture.create_from_image(image)
	mesh.mesh.material = material
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var err := document.append_from_scene(scene, state)
	if err == OK:
		err = document.write_to_filesystem(state, "res://testmodel.glb")
	scene.free()
	quit(err)
