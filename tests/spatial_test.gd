extends SceneTree

class Fixture extends Node3D:
	var reads := 0
	func quest_room_mesh() -> Dictionary:
		reads += 1
		var vertices := PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.BACK])
		vertices.resize(12000)
		return {"vertices": vertices, "indices": PackedInt32Array([0,1,2])}

var host := preload("res://addons/quest_live/server.gd").new()
var session := preload("res://addons/quest_live_spatial/session.gd").new()
var client
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func make_scene() -> Fixture:
	var scene := Fixture.new()
	scene.scene_file_path = "res://fixture.tscn"
	root.add_child(scene)
	var cube := MeshInstance3D.new()
	cube.name = "Cube"
	cube.mesh = BoxMesh.new()
	scene.add_child(cube)
	cube.owner = scene
	cube.add_to_group("quest_live")
	return scene

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func pump(n: int) -> void:
	for i in n:
		host.sample_motion(session.root)
		host.poll()
		session.tick()
		OS.delay_msec(10)
		await process_frame

func run() -> void:
	var scene := make_scene()
	var device := make_scene()
	var cube := scene.get_node("Cube") as Node3D
	var hand := device.get_node("Cube") as Node3D
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string("res://addons/quest_live/client.gd.txt")
	script.source_code = script.source_code.replace("func _head_pose() -> Variant:", "var simulated_head = null\nfunc _head_pose() -> Variant:\n\treturn simulated_head\nfunc _native_head_pose() -> Variant:")
	script.source_code = script.source_code.replace("func _input_poses() -> Array:", "func _input_poses() -> Array:\n\tvar local := Transform3D(Basis.IDENTITY, Vector3.RIGHT)\n\treturn [_input_side(0, local), _input_side(1, local)]\nfunc _native_inputs() -> Array:")
	if script.reload() != OK:
		quit(1)
		return
	client = script.new()
	client.port = 26471
	client.key = Crypto.new().generate_random_bytes(32)
	device.add_child(client)
	session.reset(scene)
	session.placed.connect(func(node, pose): node.transform = pose)
	host.extension = session
	if host.start(client.key, client.port) != OK:
		quit(1)
		return
	host.snapshot(scene)
	await pump(15)
	check(host.supports_return and not client.quest_edit_enabled() and not device.reads, "Disabled by default")
	session.request_room()
	await pump(50)
	check(device.reads == 1 and session.data.size() == 144020 and is_instance_valid(session.room), "Multi-chunk mesh " + session.message)
	check(host.supports_pose and not session.tracking, "Tracking requires opt-in")
	session.style_room(2, 0.65)
	check(session.room.material_override is ShaderMaterial and session.room.material_override.get_shader_parameter("side") == 2, "Opaque room shader")
	client.simulated_head = Transform3D(Basis.IDENTITY, Vector3(0, 1.65, 0))
	device.position.x = 1.0
	session.track(true)
	await pump(14)
	check(is_instance_valid(session.headset) and session.headset.position == client.simulated_head.origin and not client.quest_edit_enabled(), "Head tracking without edit permission")
	check(session.room.position.x == -1.0, "Room follows recenter")
	client.simulated_head.origin.z = -0.2
	await pump(12)
	check(session.headset.position.z < -0.1, "Live head moves")
	var scene_file := PackedScene.new()
	check(scene_file.pack(scene) == OK and scene_file.get_state().get_node_count() == 2, "Preview is not serialized")
	client.simulated_head = null
	await pump(12)
	check(not is_instance_valid(session.headset), "Hide untracked head")
	client.simulated_head = Transform3D.IDENTITY
	await pump(9)
	check(is_instance_valid(session.headset), "Tracking resumes")
	session.track(false)
	check(not is_instance_valid(session.headset), "Opt-out removes the marker immediately")
	await test_inputs()
	var path := "user://fixture.qlroom"
	check(session.save_room(path), "Save")
	session.clear_room()
	check(session.open_room(path), "Offline reopen")
	DirAccess.remove_absolute(path)
	var bad := session.data.duplicate()
	bad.encode_s32(8 + 12000 * 12, -1)
	check(not session.show_room(bad) and session.room != null, "Reject invalid indices, preserve preview")
	bad.encode_float(8, NAN)
	bad.encode_s32(8 + 12000 * 12, 0)
	check(not session.show_room(bad), "Reject nonfinite points")
	session.track(true)
	session.editing = true
	await pump(12)
	check(client.quest_edit_enabled(), "Editing enabled")
	hand.position.x = 1.25
	client.publish_transform(hand, false)
	await pump(12)
	check(is_instance_valid(session.ghost) and cube.position.x == 0, "Preview only while held")
	client.publish_transform(hand, true)
	await pump(15)
	check(cube.position.x == 1.25 and not session.ghost and hand.position.x == 1.25, "Commit on release")
	hand.position.x = 2
	client.publish_transform(hand, false)
	await pump(10)
	cube.position.x = 3
	client.publish_transform(hand, true)
	await pump(30)
	check(cube.position.x == 3 and hand.position.x == 3, "Concurrent editor change wins")
	session._place(["../Cube", cube.transform, Transform3D.IDENTITY, true])
	session._place(["Cube", cube.transform, Transform3D(Basis.IDENTITY, Vector3(NAN, 0, 0)), true])
	check(cube.position.x == 3, "Reject unsafe edits")
	session.request_room()
	session.command()
	session.cancel()
	session.receive(["bad", 0, 10, PackedByteArray()])
	check(session.partial.is_empty() and session.message.is_empty(), "Cancelled requests ignored")
	host.extension = null
	await pump(85)
	check(not client.quest_edit_enabled() and device.reads == 1, "Lease expires")
	session.reset(null)
	host.server.stop()
	print("Spatial loopback failures = ", failures)
	quit(failures)

func test_inputs() -> void:
	check(host.supports_inputs and not session.inputs_enabled, "Input tracking is opt-in")
	var hand := XRHandTracker.new()
	hand.name = &"/user/hand_tracker/left"
	hand.type = XRServer.TRACKER_HAND
	hand.has_tracking_data = true
	hand.hand_tracking_source = XRHandTracker.HAND_TRACKING_SOURCE_UNOBSTRUCTED
	for i in 26:
		hand.set_hand_joint_flags(i, XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID)
		hand.set_hand_joint_transform(i, Transform3D(Basis.IDENTITY, Vector3.UP * i * 0.01))
	XRServer.add_tracker(hand)
	var right := XRControllerTracker.new()
	right.name = &"right_hand"
	right.type = XRServer.TRACKER_CONTROLLER
	right.set_pose(&"grip", Transform3D.IDENTITY, Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	right.set_pose(&"aim", Transform3D(Basis.IDENTITY, Vector3.FORWARD), Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	XRServer.add_tracker(right)
	session.track_inputs(true)
	await pump(15)
	var left = session.inputs[0]
	var controller = session.inputs[1]
	check(left.kind == "hand" and left.count == 51 and left.goal[1][0] == Vector3.RIGHT, "26 joints and 25 links in root coordinates")
	check(controller.kind == "controller" and controller.count == 4 and controller.goal[1].origin == Vector3.RIGHT + Vector3.FORWARD, "Independent grip and aim")
	check(not client.quest_edit_enabled() and not session.headset, "Inputs do not enable head stream or editing")
	var packed := PackedScene.new()
	check(packed.pack(session.root) == OK and packed.get_state().get_node_count() == 2, "Live input previews never saved")
	hand.set_hand_joint_flags(5, 0)
	await pump(10)
	check(left.count == 49, "Lost fingertip and its bone disappear")
	var touch := XRControllerTracker.new()
	touch.name = &"left_hand"
	touch.type = XRServer.TRACKER_CONTROLLER
	touch.profile = "/interaction_profiles/oculus/touch_controller"
	touch.set_pose(&"grip", Transform3D.IDENTITY, Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	XRServer.add_tracker(touch)
	await pump(10)
	check(left.kind == "controller", "Tracked Touch wins over simultaneous optical joints")
	touch.invalidate_pose(&"grip")
	await pump(10)
	check(left.kind == "hand", "Inactive Touch falls back to hand")
	XRServer.remove_tracker(touch)
	hand.hand_tracking_source = XRHandTracker.HAND_TRACKING_SOURCE_CONTROLLER
	right.invalidate_pose(&"grip")
	await pump(10)
	check(not left.node and not controller.node, "No stale controller or synthesized hand")
	left.update(session.root, 0, [Transform3D.IDENTITY, Transform3D.IDENTITY])
	check(left.kind == "controller", "Controller replaces hand")
	left.until = 0
	left.tick(0.016)
	check(not left.node, "Timeout hides preview")
	left.update(session.root, 0, [1, PackedVector3Array()])
	check(not left.node, "Invalid hand packet rejected")
	session.track_inputs(false)
	XRServer.remove_tracker(hand)
	XRServer.remove_tracker(right)
