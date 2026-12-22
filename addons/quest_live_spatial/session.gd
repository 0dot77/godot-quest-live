@tool
extends RefCounted

signal placed(node: Node3D, pose: Transform3D)
const LIMIT := 4800008
const MAGIC := "QLROOM01"
var root: Node3D
var editing := false
var message := ""
var transfer := ""
var partial := PackedByteArray()
var total := 0
var deadline := 0
var room: MeshInstance3D
var ghost: MeshInstance3D
var ghost_until := 0
var data := PackedByteArray()
var operation := ""
var revision := 0
var requested_revision := -1

func reset(scene: Node3D) -> void:
	cancel()
	clear_room()
	track(false)
	editing = false
	root = scene
	message = ""

func cancel(reason := "") -> void:
	revision += 1
	transfer = ""
	partial.clear()
	total = 0
	message = reason
	_clear_ghost()

func clear_room() -> void:
	if is_instance_valid(room):
		room.free()
	room = null
	scan_id = ""
	data.clear()

func tick(delta := 0.016) -> void:
	var now := Time.get_ticks_msec()
	for side in inputs:
		side.tick(delta)
	if is_instance_valid(headset):
		if now > head_until:
			_hide_head()
		else:
			headset.transform = headset.transform.interpolate_with(destination, 1.0 - exp(-32.0 * delta))
	if transfer and now > deadline:
		cancel("Room transfer timed out")
	if is_instance_valid(ghost) and now > ghost_until:
		_clear_ghost()

func request_room() -> void:
	cancel()
	transfer = Crypto.new().generate_random_bytes(16).hex_encode()
	deadline = Time.get_ticks_msec() + 15000

func command() -> Array:
	if not is_instance_valid(root) or root.scene_file_path.is_empty():
		return []
	requested_revision = revision
	if transfer:
		operation = "room"
		return ["room", root.scene_file_path, transfer, partial.size()]
	if inputs_enabled:
		operation = "inputs"
		return ["inputs", root.scene_file_path, editing, scan_id, tracking]
	if tracking:
		operation = "head"
		return ["head", root.scene_file_path, editing, scan_id]
	if editing:
		operation = "edit"
		return ["edit", root.scene_file_path]
	return []

func receive(reply: Variant) -> void:
	if revision != requested_revision or not is_instance_valid(root) or not root.is_inside_tree():
		return
	if reply is String:
		cancel(reply.left(160))
	elif operation == "room" and transfer:
		_chunk(reply)
	elif operation in ["head", "inputs"] and reply is Array and reply.size() == (4 if operation == "inputs" else 3):
		if tracking:
			_update_head(reply[1])
		var correction = reply[2]
		if scan_id and is_instance_valid(room) and correction is Transform3D and correction.is_finite() and absf(correction.basis.determinant()) > 0.000001:
			room.transform = correction
		if operation == "inputs" and inputs_enabled and reply[3] is Array and reply[3].size() == 2:
			for side in 2:
				inputs[side].update(root, side, reply[3][side])
		if editing and reply[0] is Array and not reply[0].is_empty():
			_place(reply[0])
	elif operation == "edit" and editing and reply is Array and not reply.is_empty():
		_place(reply)

func _chunk(reply: Variant) -> void:
	if not reply is Array or reply.size() != 4 or reply[0] != transfer or reply[1] != partial.size() or not reply[2] is int or not reply[3] is PackedByteArray:
		cancel("Invalid room packet")
		return
	if total == 0:
		total = reply[2]
	if total != reply[2] or total < 56 or total > LIMIT or reply[3].size() != mini(65536, total - partial.size()):
		cancel("Invalid room size")
		return
	partial.append_array(reply[3])
	deadline = Time.get_ticks_msec() + 5000
	if partial.size() == total:
		var bytes := partial
		partial = PackedByteArray()
		cancel()
		if show_room(bytes):
			scan_id = reply[0]

# Fixed-size little-endian float32 / int32 buffers. Never load a resource
# or deserialize an object from a room file.
func show_room(bytes: PackedByteArray) -> bool:
	message = "Invalid room mesh"
	if not is_instance_valid(root) or bytes.size() < 56 or bytes.size() > LIMIT:
		return false
	var count := bytes.decode_u32(0)
	var size := bytes.decode_u32(4)
	if count < 3 or count > 200000 or size < 3 or size > 600000 or size % 3 or bytes.size() != 8 + count * 12 + size * 4:
		return false
	var points := bytes.slice(8, 8 + count * 12).to_vector3_array()
	var indices := bytes.slice(8 + count * 12).to_int32_array()
	for v in points:
		if not v.is_finite() or v.length_squared() > 1000000.0:
			return false
	for i in indices:
		if i < 0 or i >= count:
			return false
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	clear_room()
	room = _overlay(mesh, Color("48cfc64d"))
	room.name = "RoomPreview"
	style_room(surface_mode, cut_fraction)
	data = bytes
	message = ""
	return true

func save_room(path: String) -> bool:
	if data.is_empty():
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		return false
	return file.store_buffer(MAGIC.to_ascii_buffer()) and file.store_buffer(data)

func open_room(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > LIMIT + 8 or file.get_buffer(8) != MAGIC.to_ascii_buffer():
		return false
	cancel()
	return show_room(file.get_buffer(file.get_length() - 8))

func _overlay(mesh: Mesh, tint: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = tint
	instance.mesh = mesh
	instance.material_override = mat
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Internal, unowned children stay out of PackedScene and the scene tree.
	root.add_child(instance, false, Node.INTERNAL_MODE_BACK)
	return instance

func _clear_ghost() -> void:
	if is_instance_valid(ghost):
		ghost.free()
	ghost = null

func _place(update: Array) -> void:
	if update.size() != 4 or not update[0] is String or not update[1] is Transform3D or not update[2] is Transform3D or not update[3] is bool:
		return
	var path: String = update[0]
	var pose: Transform3D = update[2]
	if path.is_empty() or path.begins_with("/") or ":" in path or ".." in path.split("/") or not pose.is_finite() or pose.origin.length_squared() > 1000000 or absf(pose.basis.determinant()) < 0.000001:
		return
	var node := root.get_node_or_null(NodePath(path)) as Node3D
	if not node or node.owner != root or not node.is_in_group("quest_live") or node is XROrigin3D or node is XRCamera3D or node is XRNode3D or node.top_level:
		return
	if not node.transform.is_equal_approx(update[1]):
		cancel("Editor changed during grab")
		return
	message = ""
	if update[3]:
		_clear_ghost()
		if node.transform != pose:
			placed.emit(node, pose)
		return
	var parent := node.get_parent_node_3d()
	if not parent:
		return
	var mesh := (node as MeshInstance3D).mesh if node is MeshInstance3D else null
	if not mesh and is_instance_valid(ghost) and ghost.mesh is SphereMesh:
		mesh = ghost.mesh
	if not mesh:
		mesh = SphereMesh.new()
		mesh.radius = 0.04
		mesh.height = 0.08
	if not is_instance_valid(ghost):
		ghost = _overlay(mesh, Color("ffc677b3"))
	elif ghost.mesh != mesh:
		ghost.mesh = mesh
	ghost.global_transform = parent.global_transform * pose
	ghost_until = Time.get_ticks_msec() + 750

var surface_mode := 0
var cut_fraction := 1.0
var scan_id := ""
var tracking := false
var inputs_enabled := false
const InputPreview = preload("input_preview.gd")
var inputs := [InputPreview.new(), InputPreview.new()]
var headset: Node3D
var head_until := 0
var destination := Transform3D.IDENTITY

func style_room(mode: int, fraction: float) -> void:
	surface_mode = mode
	cut_fraction = clampf(fraction, 0.0, 1.0)
	if not is_instance_valid(room):
		return
	var material := room.material_override as ShaderMaterial
	if not material:
		material = ShaderMaterial.new()
		material.shader = preload("room.gdshader")
		room.material_override = material
	var box := room.mesh.get_aabb()
	material.set_shader_parameter("side", mode)
	material.set_shader_parameter("cut_height", lerpf(box.position.y, box.end.y, cut_fraction) + 0.001)

func track_inputs(enabled: bool) -> void:
	inputs_enabled = enabled
	revision += 1
	if not enabled:
		for side in inputs:
			side.clear()

func track(enabled: bool) -> void:
	tracking = enabled
	revision += 1
	if not enabled:
		_hide_head()

func _hide_head() -> void:
	if is_instance_valid(headset):
		headset.free()
	headset = null
	head_until = 0

func _part(mesh: Mesh, point: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = point
	if mesh is CylinderMesh:
		part.rotation.x = -PI / 2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.no_depth_test = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.render_priority = 4
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	headset.add_child(part, false, Node.INTERNAL_MODE_BACK)

func _make_head() -> void:
	headset = Node3D.new()
	headset.name = "QuestHeadPreview"
	root.add_child(headset, false, Node.INTERNAL_MODE_BACK)
	var visor := BoxMesh.new()
	visor.size = Vector3(0.23, 0.125, 0.125)
	_part(visor, Vector3.ZERO, Color("ff9f31"))
	var ray := CylinderMesh.new()
	ray.top_radius = 0.011
	ray.bottom_radius = 0.011
	ray.height = 0.52
	_part(ray, Vector3(0, 0, -0.32), Color("ffe3a1"))
	var tip := CylinderMesh.new()
	tip.top_radius = 0
	tip.bottom_radius = 0.065
	tip.height = 0.15
	_part(tip, Vector3(0, 0, -0.65), Color("ffac39"))

func _update_head(pose: Variant) -> void:
	if not pose is Transform3D or not pose.is_finite() or pose.origin.length_squared() > 1000000 or not pose.basis.determinant() > 0.000001:
		_hide_head()
		return
	destination = pose.orthonormalized()
	if not is_instance_valid(headset):
		_make_head()
		headset.transform = destination
	elif headset.position.distance_squared_to(destination.origin) > 0.25:
		headset.transform = destination
	head_until = Time.get_ticks_msec() + 500
