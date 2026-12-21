extends RefCounted

const MARKER = preload("res://sample/marker.tscn")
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
