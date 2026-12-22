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
	data.clear()

func tick() -> void:
	var now := Time.get_ticks_msec()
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
		show_room(bytes)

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
