extends SceneTree

const Server = preload("res://addons/quest_live/server.gd")
const Hands = preload("res://addons/quest_live/runtime/hands.gd")
const Lab = preload("res://sample/main.tscn")
var failures := 0
var pinches := 0

func check(condition: bool, title: String) -> void:
	if not condition:
		failures += 1
		push_error(title)

func _initialize() -> void:
	run.call_deferred()

func packet(client, data) -> bool:
	var body := Marshalls.raw_to_base64(var_to_bytes(data))
	return client.accept_packet(client.sign_text(client.nonce + body) + body)

func run() -> void:
	var hands := Hands.new()
	root.add_child(hands)
	hands.pinched.connect(func(_side): pinches += 1)
	for gap in [0.03, 0.02, 0.02, 0.04, 0.019, 0.055, 0.015]:
		hands.update_pinch(0, gap)
	hands.update_pinch(1, 0.02)
	check(pinches == 3, "Pinch hysteresis and independent hands")
	var a := Node3D.new()
	a.scene_file_path = "res://another.tscn"
	var b := Node3D.new()
	b.scene_file_path = a.scene_file_path
	root.add_child(a)
	root.add_child(b)
	for parent in [a, b]:
		var branch := Node3D.new()
		branch.name = "Branch"
		parent.add_child(branch)
		for node in [Label3D.new(), OmniLight3D.new(), MeshInstance3D.new()]:
			node.name = node.get_class()
			branch.add_child(node)
			node.add_to_group("quest_live")
		branch.get_node("MeshInstance3D").material_override = StandardMaterial3D.new()
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string("res://addons/quest_live/client.gd.txt")
	if script.reload() != OK:
		quit(1)
		return
	var client = script.new()
	b.add_child(client)
	client.key = Crypto.new().generate_random_bytes(32)
	var bridge := Server.new()
	a.get_node("Branch/Label3D").text = "Live"
	a.get_node("Branch/OmniLight3D").light_energy = 4.0
	a.get_node("Branch/MeshInstance3D").visible = false
	bridge.snapshot(a)
	var data = bytes_to_var(Marshalls.base64_to_raw(bridge.body))
	check(packet(client, data), "Custom scene accepted")
	check(b.get_node("Branch/Label3D").text == "Live" and b.get_node("Branch/OmniLight3D").light_energy == 4.0 and not b.get_node("Branch/MeshInstance3D").visible, "Label, light and visibility")
	b.get_node("Branch/MeshInstance3D").position.x = 9
	data[1]["Branch/Label3D"].text = "Changed"
	check(packet(client, data) and b.get_node("Branch/MeshInstance3D").position.x == 9, "Preserve runtime position")
	data[1]["Branch/Label3D"].text = "Forbidden"
	data[1]["../Outside"] = data[1]["Branch/Label3D"]
	check(not packet(client, data) and b.get_node("Branch/Label3D").text == "Changed", "Atomic rejection")
	data[1].erase("../Outside")
	data[0] = "res://wrong.tscn"
	check(not packet(client, data), "Wrong scene rejected")
	data[0] = a.scene_file_path
	b.get_node("Branch/Label3D").remove_from_group("quest_live")
	check(not packet(client, data), "Unapproved target rejected")
	var moving := b.get_node("Branch/MeshInstance3D") as Node3D
	var goal := Transform3D(Basis(Vector3.UP, 0.6).scaled(Vector3.ONE * 1.5), Vector3(9.3, 0, 0))
	client._move(moving, goal, false)
	client._animate(0.015)
	check(moving.position.x > 9.0 and moving.position.x < 9.3, "Intermediate pose")
	var mid := moving.transform
	goal.origin.x = 9.6
	client._move(moving, goal, false)
	check(moving.transform == mid, "Retarget without jumping")
	client._animate(0.05)
	check(moving.transform == goal and client.motion.is_empty(), "Exact final transform")
	goal.origin.x = 12.0
	client._move(moving, goal, false)
	check(moving.transform == goal, "Teleport without sliding")
	var lab := Lab.instantiate()
	root.add_child(lab)
	var origin := lab.get_node("Origin") as XROrigin3D
	origin.top_level = true
	var camera := origin.get_node("Camera") as XRCamera3D
	var cube := lab.get_node("Cube") as MeshInstance3D
	var local_pose := cube.transform
	for yaw in [0.0, 1.5, -2.9]:
		camera.transform = Transform3D(Basis.from_euler(Vector3(-0.3, yaw, 0.1)), Vector3(2, 1.05, -3))
		var pose := camera.global_transform
		lab._pinch(0)
		check(camera.global_transform.is_equal_approx(pose), "Placement preserves tracking")
		check(camera.to_local(cube.global_position).is_equal_approx(Vector3(0, -0.04, -0.85)), "Cube centered at varied head poses")
		check(cube.transform.is_equal_approx(local_pose), "Preserve editor transform")
	lab._pinch(1)
	check(lab.presses == 1, "Right pinch changes color")
	var runner = script.new()
	lab.add_child(runner)
	runner.key = client.key
	bridge.snapshot(lab)
	data = bytes_to_var(Marshalls.base64_to_raw(bridge.body))
	data[2]["."][1] = "extends RefCounted\nvar hits = 7\nfunc quest_save(): return hits\nfunc trigger_color(_n): return Color.RED"
	check(packet(runner, data), "Install behavior")
	data[2]["."][1] = "extends RefCounted\nvar hits = 0\nfunc quest_restore(value): hits = value\nfunc trigger_color(_n): return Color.BLUE"
	check(packet(runner, data) and lab.behavior.hits == 7, "Behavior state transfer")
	data[2]["."][1] = "extends RefCounted\nfunc trigger_color(): return Color.RED"
	check(not packet(runner, data) and lab.behavior.hits == 7, "Wrong method arity")
	if ClassDB.class_exists("OpenXRFbSceneManager"):
		lab.spatial.setup(lab.get_node("Origin"))
		check(lab.spatial.room.default_scene != null and lab.spatial.pins.scene != null, "Vendor manager integration")
	print("Runtime checks: ", failures, " failures")
	quit(failures)
