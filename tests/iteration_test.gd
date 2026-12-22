extends SceneTree

const Lab = preload("res://sample/main.tscn")
const Server = preload("res://addons/quest_live/server.gd")
var host := Server.new()
var device := Lab.instantiate()
var client: Node
var positions: Array[int] = []
var scripts: Array[int] = []

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.add_child(device)
	var receiver := GDScript.new()
	receiver.source_code = FileAccess.get_file_as_string("res://addons/quest_live/client.gd.txt")
	if receiver.reload() != OK:
		quit(1)
		return
	client = receiver.new()
	device.add_child(client)
	client.key = Crypto.new().generate_random_bytes(32)
	client.port = 26089
	client.set_process(true)
	if host.start(client.key, client.port) != OK:
		quit(1)
		return
	host.snapshot(device)
	var state = bytes_to_var(Marshalls.base64_to_raw(host.body))
	var origin := device.get_node("Origin").get_instance_id()
	var camera := device.get_node("Origin/Camera").get_instance_id()
	for i in 20:
		var frame: int = device.frames
		var pose: Transform3D = state[1]["Cube"].transform
		pose.origin.x = (i + 1) * 0.01
		state[1]["Cube"].transform = pose
		var elapsed := await apply_edit(state)
		if elapsed < 0 or not is_equal_approx(device.get_node("Cube").position.x, pose.origin.x):
			fail("transform", i)
			return
		positions.append(elapsed)
		state[2]["."][1] = "extends RefCounted\nfunc trigger_color(_n: int) -> Color:\n\treturn Color(%d / 20.0, 0, 0)\n" % i
		elapsed = await apply_edit(state)
		device._pressed(&"trigger_click")
		if elapsed < 0 or not is_equal_approx(device.get_node("Cube").material_override.albedo_color.r, i / 20.0):
			fail("script", i)
			return
		scripts.append(elapsed)
		if device.frames <= frame or device.presses != i + 1 or device.get_node("Origin").get_instance_id() != origin or device.get_node("Origin/Camera").get_instance_id() != camera:
			fail("state", i)
			return
	print("40 local edits PASS · 20 triggers · XR nodes and counters retained")
	for values in [positions, scripts]:
		values.sort()
		print("Local send to apply ms · median ", (values[9] + values[10]) / 2.0, " · max ", values.back())
	host.server.stop()
	quit()

func apply_edit(state: Array) -> int:
	host.body = Marshalls.raw_to_base64(var_to_bytes(state))
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 3000:
		host.poll()
		await process_frame
		if client.last == host.body and client.motion.is_empty():
			return Time.get_ticks_msec() - start
	return -1

func fail(step: String, iteration: int) -> void:
	push_error("%s failed on edit pair %d" % [step, iteration])
	quit(1)
