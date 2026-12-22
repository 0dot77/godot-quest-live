extends SceneTree

const Lab = preload("res://sample/main.tscn")
const Hands = preload("res://addons/quest_live/runtime/hands.gd")
var failures := 0

class FakeSync extends Node:
	var enabled := true
	var calls := []
	func quest_edit_enabled() -> bool:
		return enabled
	func publish_transform(node: Node3D, final: bool) -> void:
		calls.append([node, node.transform, final])

class FakeEntity extends RefCounted:
	var labels := PackedStringArray(["GLOBAL_MESH"])
	var mesh := []
	func get_semantic_labels() -> PackedStringArray:
		return labels
	func get_triangle_mesh() -> Array:
		return mesh

class FakeRoom extends Node:
	var created := true
	var entities := {}
	var anchors := {}
	func are_scene_anchors_created() -> bool:
		return created
	func get_anchor_uuids() -> Array:
		return entities.keys()
	func get_spatial_entity(id) -> Object:
		return entities[id]
	func get_anchor_node(id) -> Node:
		return anchors[id]

func check(condition: bool, title: String) -> void:
	if not condition:
		failures += 1
		push_error(title)

func _initialize() -> void:
	run.call_deferred()

func arrays(vertices: PackedVector3Array, indices: PackedInt32Array) -> Array:
	var mesh := []
	mesh.resize(Mesh.ARRAY_MAX)
	mesh[Mesh.ARRAY_VERTEX] = vertices
	mesh[Mesh.ARRAY_INDEX] = indices
	return mesh

func put(tracker: XRPositionalTracker, pose: Transform3D) -> void:
	tracker.set_pose(&"default", pose, Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)

func new_tracker(kind: XRPositionalTracker, title: StringName, type: int) -> XRPositionalTracker:
	kind.type = type
	kind.name = title
	XRServer.add_tracker(kind)
	return kind

func pinch(tracker: XRHandTracker, center: Vector3, basis: Basis, gap: float) -> void:
	var valid := XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID | XRHandTracker.HAND_JOINT_FLAG_ORIENTATION_VALID
	var side := Vector3(gap / 2, 0, 0)
	for joint in [[XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP, center + side], [XRHandTracker.HAND_JOINT_THUMB_TIP, center - side], [XRHandTracker.HAND_JOINT_WRIST, center + Vector3(0, 0, 0.15)]]:
		tracker.set_hand_joint_transform(joint[0], Transform3D(basis, joint[1]))
		tracker.set_hand_joint_flags(joint[0], valid)
	tracker.hand_tracking_source = XRHandTracker.HAND_TRACKING_SOURCE_UNOBSTRUCTED
	tracker.has_tracking_data = true

func run() -> void:
	var lab := Lab.instantiate()
	root.add_child(lab)
	# Drive frames by hand for deterministic checks.
	lab.set_process(false)
	lab.get_node("Origin").top_level = true
	test_room(lab)
	test_controller(lab)
	test_hand(lab)
	lab.free()
	print("Sample spatial checks: ", failures, " failures")
	quit(failures)

func test_room(lab: Node) -> void:
	check(lab.quest_room_mesh().has("error"), "Desktop reports an error")
	var room := FakeRoom.new()
	root.add_child(room)
	lab.spatial.room = room
	check(lab.quest_room_mesh().has("error"), "Inactive session reports an error")
	lab.spatial.active = true
	room.created = false
	check(lab.quest_room_mesh().has("error"), "Missing room reports an error")
	room.created = true
	check(lab.quest_room_mesh().has("error"), "Room without Global Mesh reports an error")

	lab.global_transform = Transform3D(Basis(Vector3.UP, 0.8), Vector3(1, 0.4, -2))
	lab.get_node("Origin").global_transform = Transform3D(Basis(Vector3.UP, -0.3), Vector3(0.2, 0, 0.5))
	var points := PackedVector3Array([Vector3.ZERO, Vector3(1, 0, 0), Vector3(0, 0, 2)])
	var trackers := []
	for i in 2:
		var tracker := new_tracker(XRPositionalTracker.new(), StringName("room_%d" % i), XRServer.TRACKER_ANCHOR)
		trackers.append(tracker)
		var anchor := XRAnchor3D.new()
		anchor.tracker = tracker.name
		lab.get_node("Origin").add_child(anchor)
		var entity := FakeEntity.new()
		entity.mesh = arrays(points, PackedInt32Array([0, 2, 1]))
		room.entities[i] = entity
		room.anchors[i] = anchor
	room.entities[1].labels = PackedStringArray(["TABLE"])
	check(lab.quest_room_mesh().has("error"), "Untracked Global Mesh reports an error")
	put(trackers[0], Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(2, 1, -1)))
	put(trackers[1], Transform3D(Basis.IDENTITY, Vector3(-3, 0, 0)))

	var result: Dictionary = lab.quest_room_mesh()
	check(result.get("vertices", []).size() == 3 and result.get("indices") == PackedInt32Array([0, 2, 1]), "Only the Global Mesh is exported")
	if result.has("vertices"):
		for i in 3:
			check(lab.to_global(result.vertices[i]).is_equal_approx(room.anchors[0].to_global(points[i])), "Vertices are scene root local")
	room.entities[1].labels = PackedStringArray(["global_mesh"])
	result = lab.quest_room_mesh()
	check(result.get("vertices", []).size() == 6 and result.get("indices") == PackedInt32Array([0, 2, 1, 3, 5, 4]), "Rooms merge with rebased indices")
	check(room.entities[1].mesh[Mesh.ARRAY_INDEX] == PackedInt32Array([0, 2, 1]), "Source mesh is untouched")

	room.entities.erase(1)
	var entity: FakeEntity = room.entities[0]
	for bad in [[0, 1, 3], [0, -1, 2], [0, 1]]:
		entity.mesh = arrays(points, PackedInt32Array(bad))
		check(lab.quest_room_mesh().has("error"), "Invalid indices rejected")
	entity.mesh = arrays(PackedVector3Array([Vector3.ZERO, Vector3(NAN, 0, 0), Vector3.ONE]), PackedInt32Array([0, 1, 2]))
	check(lab.quest_room_mesh().has("error"), "Non-finite vertices rejected")
	entity.mesh = []
	check(lab.quest_room_mesh().has("error"), "Empty native mesh rejected")
	var many := PackedVector3Array()
	many.resize(200000)
	var faces := PackedInt32Array()
	faces.resize(600000)
	entity.mesh = arrays(many, faces)
	check(lab.quest_room_mesh().get("indices", []).size() == 600000, "Exact limits accepted")
	faces.resize(600003)
	entity.mesh = arrays(many, faces)
	check(lab.quest_room_mesh().has("error"), "Index limit")
	many.resize(200001)
	entity.mesh = arrays(many, PackedInt32Array([0, 1, 2]))
	check(lab.quest_room_mesh().has("error"), "Vertex limit")

	for tracker in trackers:
		XRServer.remove_tracker(tracker)
	lab.spatial.room = null
	lab.spatial.active = false
	room.free()

func test_controller(lab: Node) -> void:
	var cube: MeshInstance3D = lab.get_node("Cube")
	var origin: Node3D = lab.get_node("Origin")
	var hand: XRController3D = lab.get_node("Origin/Right")
	var tracker := new_tracker(XRControllerTracker.new(), &"right_hand", XRServer.TRACKER_CONTROLLER)
	var home: Transform3D = lab.transform
	var start := cube.transform
	var near := Transform3D(Basis(Vector3.UP, 0.4), origin.to_local(cube.global_position))
	put(tracker, near)

	# No client, an old client and disabled editing all keep the original grip action.
	var sync := FakeSync.new()
	sync.enabled = false
	for client in [null, lab.get_node("Light"), sync]:
		lab.sync = client
		lab.transform = home
		tracker.set_input(&"grip_click", true)
		check(lab.transform != home and cube.transform == start and lab.grab_source == null, "Grip recenters when not editing")
		tracker.set_input(&"grip_click", false)
		lab._process(0.0)
	check(sync.calls.is_empty(), "Disabled editing never publishes")

	sync.enabled = true
	lab.transform = home
	put(tracker, near.translated(Vector3(0, 0, 2)))
	tracker.set_input(&"grip_click", true)
	check(lab.grab_source == null and lab.transform != home, "Grip away from the cube still recenters")
	tracker.set_input(&"grip_click", false)

	lab.transform = home
	put(tracker, near)
	cube.remove_from_group("quest_live")
	tracker.set_input(&"grip_click", true)
	check(lab.grab_source == null, "Unsynced cube is not grabbed")
	tracker.set_input(&"grip_click", false)
	cube.add_to_group("quest_live")

	lab.transform = home
	tracker.set_input(&"grip_click", true)
	check(lab.grab_source == hand and lab.transform == home, "Nearby grip grabs without recentering")
	lab._process(0.0)
	check(cube.transform.is_equal_approx(start), "Grab does not jump")
	var held := hand.global_transform.affine_inverse() * cube.global_transform
	put(tracker, Transform3D(Basis(Vector3.RIGHT, 0.7) * near.basis, near.origin + Vector3(0.3, 0.2, -0.1)))
	lab._pinch(0)
	lab._queue_placement()
	for i in 8:
		lab._process(0.0)
	check(cube.global_transform.is_equal_approx(hand.global_transform * held), "Cube follows position and rotation")
	check(lab.transform == home and lab.place_after_frames == 5, "Recenter waits for release")
	check(sync.calls.size() == 9 and sync.calls.all(func(c): return c[0] == cube and not c[2]) and sync.calls[-1][1] == cube.transform, "Publishes the local pose each frame")
	var moved := cube.transform
	tracker.set_input(&"grip_click", false)
	lab._process(0.0)
	check(sync.calls.size() == 10 and sync.calls[-1][2] and sync.calls[-1][1] == moved and cube.transform == moved, "Release publishes the final pose")
	lab._process(0.0)
	check(sync.calls.size() == 10, "Final pose is published once")
	lab.place_after_frames = 0

	# Editing switched off, then tracking lost, while held.
	for reason in ["disabled", "tracking"]:
		sync.calls.clear()
		sync.enabled = true
		put(tracker, Transform3D(Basis.IDENTITY, origin.to_local(cube.global_position)))
		tracker.set_input(&"grip_click", true)
		check(lab.grab_source == hand, "Grab again")
		if reason == "disabled":
			sync.enabled = false
		else:
			tracker.invalidate_pose(&"default")
		lab._process(0.0)
		check(lab.grab_source == null and sync.calls.size() == 1 and sync.calls[0][2], "Grab ends once: " + reason)
		tracker.set_input(&"grip_click", false)
	var presses: int = lab.presses
	tracker.set_input(&"trigger_click", true)
	check(lab.presses == presses + 1, "Trigger still changes color")
	XRServer.remove_tracker(tracker)
	lab.sync = null
	sync.free()

func test_hand(lab: Node) -> void:
	var cube: MeshInstance3D = lab.get_node("Cube")
	var origin: Node3D = lab.get_node("Origin")
	var sync := FakeSync.new()
	lab.sync = sync
	lab.hands = Hands.new()
	origin.add_child(lab.hands)
	lab.hands.set_process(false)
	lab.hands.pinched.connect(lab._pinch)
	var tracker := new_tracker(XRHandTracker.new(), &"/user/hand_tracker/right", XRServer.TRACKER_HAND) as XRHandTracker
	var center := origin.to_local(cube.global_position)
	var start := cube.global_transform
	var presses: int = lab.presses
	pinch(tracker, center, Basis.IDENTITY, 0.015)
	lab.hands._process(0.0)
	check(lab.grab_source == 1 and lab.presses == presses, "Nearby pinch grabs instead of changing color")
	var turn := Basis(Vector3.UP, 0.6)
	pinch(tracker, center + Vector3(0.1, 0.2, 0.3), turn, 0.03)
	lab.hands._process(0.0)
	lab._process(0.0)
	var goal := origin.global_transform * Transform3D(turn, center + Vector3(0.1, 0.2, 0.3)) * Transform3D(Basis.IDENTITY, center).affine_inverse() * origin.global_transform.affine_inverse() * start
	check(cube.global_transform.is_equal_approx(goal), "Cube follows the pinch")
	pinch(tracker, center, Basis.IDENTITY, 0.06)
	lab.hands._process(0.0)
	lab._process(0.0)
	check(lab.grab_source == null and sync.calls.size() == 2 and sync.calls[1][2] and cube.global_transform.is_equal_approx(goal), "Opening the pinch commits")
	pinch(tracker, center + Vector3(0, 0, 3), Basis.IDENTITY, 0.015)
	lab.hands._process(0.0)
	check(lab.grab_source == null and lab.presses == presses + 1, "Distant pinch still changes color")
	XRServer.remove_tracker(tracker)
	lab.sync = null
	sync.free()
