extends RefCounted

const MARKER = preload("res://sample/marker.tscn")
const MAX_VERTICES := 200000
const MAX_INDICES := 600000
const FILE := "user://quest_live_pins.json"
var room: Node
var pins: Node
var saved := {}
var status := ""
var active := false

func setup(origin: XROrigin3D) -> void:
	if ClassDB.class_exists("OpenXRFbSceneManager"):
		room = ClassDB.instantiate("OpenXRFbSceneManager")
		room.auto_create = false
		room.default_scene = MARKER
		room.connect("openxr_fb_scene_capture_completed", _captured)
		room.connect("openxr_fb_scene_data_missing", _missing)
		origin.add_child(room)
	if ClassDB.class_exists("OpenXRFbSpatialAnchorManager"):
		pins = ClassDB.instantiate("OpenXRFbSpatialAnchorManager")
		pins.scene = MARKER
		pins.connect("openxr_fb_spatial_anchor_create_failed", _pin_failed)
		pins.connect("openxr_fb_spatial_anchor_tracked", _tracked)
		pins.connect("openxr_fb_spatial_anchor_untracked", _removed)
		origin.add_child(pins)

func begin() -> void:
	if active:
		return
	active = true
	if pins and FileAccess.file_exists(FILE):
		var data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if data is Dictionary:
			saved = data
			if not saved.is_empty():
				pins.load_anchors(saved.keys(), saved)
	if room:
		room.visible = false
		if room.create_scene_anchors() != OK:
			_missing()

func _missing() -> void:
	status = "Room unavailable · left stick to scan"

func _captured(success: bool) -> void:
	if not active or not success:
		status = "Room scan cancelled"
		return
	if room.are_scene_anchors_created():
		room.remove_scene_anchors()
	room.visible = true
	status = "Room loaded" if room.create_scene_anchors() == OK else "Room unavailable"

## Reads the scanned Global Mesh on demand. Never substitutes planes or bounding boxes.
func room_mesh(root: Node3D) -> Dictionary:
	if not room or not active:
		return {"error": "Room data needs MR on Quest and the spatial data permission"}
	if not room.are_scene_anchors_created():
		return {"error": "No room loaded. Click the left stick to scan"}
	if is_zero_approx(root.global_basis.determinant()):
		return {"error": "Scene root has zero scale"}
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var found := false
	for id in room.get_anchor_uuids():
		var entity = room.get_spatial_entity(id)
		if not entity or not Array(entity.get_semantic_labels()).any(func(label): return label.to_upper() == "GLOBAL_MESH"):
			continue
		found = true
		var anchor := room.get_anchor_node(id) as XRAnchor3D
		if not anchor or not anchor.get_has_tracking_data():
			continue
		var mesh: Array = entity.get_triangle_mesh()
		if mesh.size() <= Mesh.ARRAY_INDEX or not mesh[Mesh.ARRAY_VERTEX] is PackedVector3Array or not mesh[Mesh.ARRAY_INDEX] is PackedInt32Array:
			continue
		var points: PackedVector3Array = mesh[Mesh.ARRAY_VERTEX]
		var triangles: PackedInt32Array = mesh[Mesh.ARRAY_INDEX].duplicate()
		if points.is_empty() or triangles.is_empty():
			continue
		if vertices.size() + points.size() > MAX_VERTICES or indices.size() + triangles.size() > MAX_INDICES:
			return {"error": "Room mesh exceeds %d vertices or %d indices" % [MAX_VERTICES, MAX_INDICES]}
		if triangles.size() % 3 != 0:
			return {"error": "Room mesh is invalid"}
		points = (root.global_transform.affine_inverse() * anchor.global_transform) * points
		for point in points:
			if not point.is_finite():
				return {"error": "Room mesh is invalid"}
		var base := vertices.size()
		for i in triangles.size():
			if triangles[i] < 0 or triangles[i] >= points.size():
				return {"error": "Room mesh is invalid"}
			triangles[i] += base
		vertices.append_array(points)
		indices.append_array(triangles)
	if vertices.is_empty():
		return {"error": "Global Mesh is not tracked or empty. Look around the room and retry" if found else "No Global Mesh yet. Wait for the room to load or scan it again"}
	return {"vertices": vertices, "indices": indices}

func action(button: StringName, hand: XRController3D) -> void:
	if not active or not hand:
		return
	var right := hand.tracker == &"right_hand"
	if button == &"by_button":
		if right and pins and hand.get_has_tracking_data():
			status = "Placing pin"
			pins.create_anchor(hand.global_transform, {"quest_live": true})
		elif not right and room:
			room.visible = not room.visible
			status = "Room labels on" if room.visible else "Room labels off"
	elif button == &"primary_click":
		if not right and room and room.is_scene_capture_supported():
			room.request_scene_capture()
		elif right and pins:
			var ids = pins.get_anchor_uuids()
			if not ids.is_empty():
				var closest = null
				var distance := 0.25
				for id in ids:
					var anchor = pins.get_anchor_node(id)
					if anchor and hand.get_has_tracking_data():
						var d := hand.global_position.distance_to(anchor.global_position)
						if d < distance:
							closest = id
							distance = d
				if closest != null:
					pins.untrack_anchor(closest)
				else:
					status = "Move within 25 cm of pin"

func _pin_failed(_pose: Transform3D, _data: Dictionary) -> void:
	status = "Pin unavailable"

func _tracked(_node: Node, entity: Object, fresh: bool) -> void:
	if fresh:
		saved[String(entity.uuid)] = {"quest_live": true}
		_store()
	status = "Pins · %d" % saved.size()

func _removed(_node: Node, entity: Object) -> void:
	saved.erase(String(entity.uuid))
	_store()
	status = "Pins · %d" % saved.size()

func _store() -> void:
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(saved))
