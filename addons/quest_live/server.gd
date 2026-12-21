@tool
extends RefCounted

var key: PackedByteArray
var server := TCPServer.new()
var peer: StreamPeerTCP
var buffer := ""
var deadline := 0
var body := ""
var last_served := 0
var confirmed := ""
var failed := ""

func start(secret: PackedByteArray, port := 6088) -> Error:
	key = secret
	return server.listen(port, "127.0.0.1")

var problem := ""
var changed_at := 0
var applied_ms := -1

func snapshot(root: Node) -> void:
	problem = ""
	var previous := body
	body = ""
	if not root or root.scene_file_path.is_empty():
		return
	var nodes := {}
	var scripts := {}
	var targets := root.find_children("*", "", true, false)
	targets.push_front(root)
	for target in targets:
		var path := String(root.get_path_to(target))
		if target.is_in_group("quest_live") and target is Node3D:
			var props := {"transform": target.transform, "visible": target.visible}
			if target is GeometryInstance3D and target.material_override is StandardMaterial3D:
				props.color = target.material_override.albedo_color
			if target is Light3D:
				props.light = target.light_color
				props.energy = target.light_energy
			if target is Label3D:
				props.text = target.text
			nodes[path] = props
		if target.has_meta("quest_script"):
			var file := String(target.get_meta("quest_script"))
			if not file.begins_with("res://") or file != file.simplify_path() or not file.ends_with(".gd") or not FileAccess.file_exists(file):
				problem = "스크립트 경로 확인 · " + path
				return
			scripts[path] = [file, FileAccess.get_file_as_string(file)]
	if nodes.is_empty() and scripts.is_empty():
		return
	body = Marshalls.raw_to_base64(var_to_bytes([root.scene_file_path, nodes, scripts]))
	if body.length() > 130000:
		problem = "동기화 용량 초과 · 대상 수를 줄이세요"
		body = ""
	if body != previous:
		changed_at = Time.get_ticks_msec()
		applied_ms = -1

func sign_text(value: String) -> String:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, key, value.to_utf8_buffer()).hex_encode()

func poll() -> void:
	if not server.is_listening():
		return
	if not peer and server.is_connection_available():
		peer = server.take_connection()
		buffer = ""
		deadline = Time.get_ticks_msec() + 1000
	if not peer:
		return
	peer.poll()
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		peer = null
		return
	var size := peer.get_available_bytes()
	if size > 0:
		buffer += peer.get_string(mini(size, 179))
	if buffer.length() >= 178:
		var nonce := buffer.left(48)
		var request := buffer.left(113)
		if buffer == request + sign_text("request" + request) + "\n" and not body.is_empty() and body.length() <= 130000:
			confirmed = request.right(64) if request[48] == "+" else ""
			failed = request.right(64) if request[48] == "-" else ""
			var payload := body
			if confirmed == body.sha256_text():
				if applied_ms < 0:
					applied_ms = Time.get_ticks_msec() - changed_at
				payload = "="
			peer.put_data((sign_text(nonce + payload) + payload + "\n").to_utf8_buffer())
			last_served = Time.get_ticks_msec()
		peer = null
	elif Time.get_ticks_msec() > deadline or peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		peer = null
