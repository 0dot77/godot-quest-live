extends SceneTree

const Lab = preload("res://sample/main.tscn")
const Server = preload("res://addons/quest_live/server.gd")

func _initialize() -> void:
	test.call_deferred()

func test() -> void:
	var scene := Lab.instantiate()
	var device := Lab.instantiate()
	root.add_child(device)
	root.add_child(scene)
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string("res://addons/quest_live/client.gd.txt")
	if script.reload() != OK:
		quit(1)
		return
	var client = script.new()
	device.add_child(client)
	client.key = Crypto.new().generate_random_bytes(32)
	client.set_process(true)
	var host := Server.new()
	client.port = 26088
	if host.start(client.key, client.port) != OK:
		push_error("Test port unavailable")
		quit(1)
		return
	scene.get_node("Cube").position.x = 0.25
	scene.get_node("Cube").material_override = scene.get_node("Cube").material_override.duplicate()
	scene.get_node("Cube").material_override.albedo_color = Color.BLUE
	host.snapshot(scene)
	var start: int = device.frames
	for i in 200:
		host.poll()
		OS.delay_msec(3)
		await process_frame
		if client.last != "":
			break
	if client.last == "" or device.get_node("Cube").position.x != 0.25 or device.frames <= start or device.get_node("Cube").material_override.albedo_color != Color.BLUE:
		push_error("socket sync failed")
		quit(1)
		return
	var cube := device.get_node("Cube") as Node3D
	scene.get_node("Cube").position.x = 0.5
	host.sample_motion(scene)
	var intermediate := false
	for i in 120:
		host.poll()
		OS.delay_msec(3)
		await process_frame
		if cube.position.x > 0.25 and cube.position.x < 0.5:
			intermediate = true
		if cube.position.x == 0.5 and host.confirmed == host.body.sha256_text():
			break
	if not intermediate or cube.position.x != 0.5 or host.connections != 1:
		push_error("Expected smooth movement, exact final pose and one connection")
		quit(1)
		return
	var data = bytes_to_var(Marshalls.base64_to_raw(host.body))
	data[2]["."][1] = "extends RefCounted\nfunc trigger_color(_count: int) -> Color:\n\treturn Color.RED\n"
	host.body = Marshalls.raw_to_base64(var_to_bytes(data))
	for i in 200:
		host.poll()
		OS.delay_msec(3)
		await process_frame
		if host.confirmed == host.body.sha256_text():
			break
	device._pressed(&"trigger_click")
	var ok: bool = host.confirmed == host.body.sha256_text() and device.get_node("Cube").material_override.albedo_color == Color.RED and device.presses == 1
	ok = ok and not client.accept_packet("bad signature")
	var original = device.behavior
	data[2]["."][1] = "extends RefCounted\nfunc unrelated(): pass"
	var body := Marshalls.raw_to_base64(var_to_bytes(data))
	ok = ok and not client.accept_packet(host.sign_text(client.nonce + body) + body) and device.behavior == original
	if "--invalid-source" in OS.get_cmdline_user_args():
		data[2]["."][1] = "extends RefCounted\nfunc broken("
		body = Marshalls.raw_to_base64(var_to_bytes(data))
		ok = ok and not client.accept_packet(host.sign_text(client.nonce + body) + body) and device.behavior == original
	# A broken USB tunnel must reconnect even with no script or scene changes.
	client.peer.disconnect_from_host()
	scene.get_node("Cube").position.x = 0.1
	host.sample_motion(scene)
	for i in 500:
		host.poll()
		OS.delay_msec(3)
		await process_frame
		if client.last == host.body and client.motion.is_empty():
			break
	ok = ok and host.connections == 2 and is_equal_approx(cube.position.x, 0.1)
	scene.free()
	host.server.stop()
	print("Live sync PASS" if ok else "Live sync FAIL")
	quit(0 if ok else 1)
