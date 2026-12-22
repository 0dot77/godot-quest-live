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
var tracked := {}
var state := []
var scene_id := 0

# Reuse the last scene scan. Dragging should never require reading GDScript from disk.
func sample_motion(root: Node) -> void:
	if not root or root.get_instance_id() != scene_id or body.is_empty():
		return
	var changed := false
	for path in tracked:
		var node = tracked[path]
		if not is_instance_valid(node) or not node.is_inside_tree():
			continue
		if state[1][path].transform != node.transform:
			state[1][path].transform = node.transform
			changed = true
	if changed:
		body = Marshalls.raw_to_base64(var_to_bytes(state))
		changed_at = Time.get_ticks_msec()
		applied_ms = -1

func snapshot(root: Node) -> void:
	problem = ""
	tracked.clear()
	scene_id = 0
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
			tracked[path] = target
		if target.has_meta("quest_script"):
			var file := String(target.get_meta("quest_script"))
			if not file.begins_with("res://") or file != file.simplify_path() or not file.ends_with(".gd") or not FileAccess.file_exists(file):
				problem = "Invalid script path · " + path
				return
			scripts[path] = [file, FileAccess.get_file_as_string(file)]
	if nodes.is_empty() and scripts.is_empty():
		return
	scene_id = root.get_instance_id()
	state = [root.scene_file_path, nodes, scripts]
	body = Marshalls.raw_to_base64(var_to_bytes(state))
	if body.length() > 130000:
		problem = "Sync limit exceeded. Select fewer nodes."
		body = ""
	if body != previous:
		changed_at = Time.get_ticks_msec()
		applied_ms = -1

func sign_text(value: String) -> String:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, key, value.to_utf8_buffer()).hex_encode()

var pending_nonce := ""
var reply_by := 0
var connections := 0
var outgoing := PackedByteArray()
var sent_bytes := 0
var resumed_at := 0
var scene_path := ""
var reload_ms := 0
var started_at := 0
var rejection := ""

# Optional request/response extension. Each response is bound to one random
# challenge and its digest is covered by the existing authenticated receipt.
var extension: RefCounted
var supports_return := false
var supports_pose := false
var supports_inputs := false
var challenge := ""
var recipient: RefCounted
var requested_at := 0

func _return_request(now: int) -> String:
	if not supports_return or not extension or now - requested_at < 32:
		return ""
	var command: Array = extension.command()
	if command.is_empty():
		return ""
	recipient = extension
	requested_at = now
	challenge = Crypto.new().generate_random_bytes(24).hex_encode()
	return "?" + Marshalls.raw_to_base64(var_to_bytes([challenge, command]))

func poll() -> void:
	if not server.is_listening():
		return
	var now := Time.get_ticks_msec()
	if not peer and server.is_connection_available():
		peer = server.take_connection()
		peer.set_no_delay(true)
		connections += 1
		outgoing.clear()
		capable = false
		supports_return = false
		supports_pose = false
		supports_inputs = false
		challenge = ""
		recipient = null
		offset = 0
		inflight = ""
		buffer = ""
		pending_nonce = ""
		deadline = now + 1500
	if not peer:
		return
	peer.poll()
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED or now > deadline:
		peer = null
		return
	if not outgoing.is_empty():
		_flush()
		return
	if pending_nonce.is_empty():
		var size := peer.get_available_bytes()
		if size > 0:
			buffer += peer.get_string(mini(size, 100000))
			if buffer.length() > 99000:
				peer = null
				return
		if buffer.length() < 178:
			return
		var request := buffer.left(113)
		if buffer.left(178) != request + sign_text("request" + request) + "\n":
			peer = null
			return
		if request[48] == "U":
			if challenge.is_empty():
				peer = null
				return
			if not buffer.ends_with("\n") or buffer.length() == 178:
				return
			var encoded := buffer.substr(178).trim_suffix("\n")
			if encoded.sha256_text() != request.right(64):
				peer = null
				return
			var response = bytes_to_var(Marshalls.base64_to_raw(encoded))
			if not response is Array or response.size() != 2 or response[0] != challenge:
				peer = null
				return
			if recipient and recipient == extension:
				recipient.receive(response[1])
		else:
			if buffer.length() != 178:
				peer = null
				return
			supports_return = request.begins_with("QL2:")
			supports_pose = request.begins_with("QL2:H:")
			supports_inputs = request.begins_with("QL2:H:I:")
			_receipt(request[48], request.right(64))
			confirmed = request.right(64) if request[48] in ["+", "Y", "V"] else ""
			failed = request.right(64) if request[48] in ["-", "N", "W"] else ""
		challenge = ""
		recipient = null
		buffer = ""
		pending_nonce = request.left(48)
		if confirmed == body.sha256_text() and applied_ms < 0:
			applied_ms = now - changed_at
		reply_by = now if request[48] in ["C", "R"] and bundle.is_empty() else now + 250
	# Hold one authenticated request until the scene changes or a heartbeat is due.
	var payload := body
	if capable and not bundle.is_empty():
		payload = _chunk()
	elif body.is_empty() or body.length() > 130000 or confirmed == body.sha256_text() or failed == body.sha256_text():
		payload = _return_request(now)
		if payload.is_empty():
			if now < reply_by:
				return
			payload = "="
	var reply := sign_text(pending_nonce + payload) + payload + "\n"
	outgoing = reply.to_utf8_buffer()
	sent_bytes = 0
	_flush()
	pending_nonce = ""
	last_served = now
	deadline = now + (15000 if payload.left(1) in ["!", "?"] else 1500)

# Never block the editor while a sleeping headset stops reading.
func _flush() -> void:
	var result := peer.put_partial_data(outgoing if sent_bytes == 0 else outgoing.slice(sent_bytes))
	if result[0] != OK:
		peer = null
		outgoing.clear()
		return
	sent_bytes += int(result[1])
	if sent_bytes == outgoing.size():
		outgoing.clear()

func cancel_reload() -> void:
	if bundle.is_empty():
		return
	revision = ""
	bundle.clear()
	inflight = ""
	offset = 0
	reload_status = "cancelled"

# A signed stop-and-wait transfer shares the live connection. Each chunk
# fits the existing packet limit. A new save supersedes any partial upload.
const CHUNK := 90000
var bundle := PackedByteArray()
var revision := ""
var offset := 0
var inflight := ""
var reload_status := ""
var dependencies := {}
var capable := false

func send_scene(path: String) -> void:
	bundle.clear()
	revision = ""
	inflight = ""
	started_at = Time.get_ticks_msec()
	resumed_at = 0
	rejection = ""
	scene_path = path
	dependencies.clear()
	var packer := preload("bundle.gd").new()
	var bytes := packer.build(path)
	if bytes.is_empty() or bytes.size() > 260 * 1024 * 1024:
		reload_status = packer.error if packer.error else "Encoded scene exceeds 260 MiB"
		return
	dependencies = packer.paths
	bundle = bytes
	revision = Crypto.new().generate_random_bytes(32).hex_encode()
	offset = 0
	inflight = ""
	reload_status = "queued"

func _receipt(kind: String, digest: String) -> void:
	capable = kind in ["V", "W", "C", "D", "E", "R", "P", "K", "X"]
	if not capable and not bundle.is_empty():
		reload_status = "upgrade"
	if not capable or revision.is_empty():
		return
	if kind == "R" and not bundle.is_empty():
		var pos := digest.right(8).hex_to_int()
		if digest.left(56) == revision.left(56) and pos > 0 and pos < bundle.size() and pos % CHUNK == 0:
			resumed_at = pos
			offset = pos
		else:
			offset = 0
		inflight = ""
		return
	if digest == revision and kind in ["D", "E", "P", "K", "X"]:
		reload_ms = Time.get_ticks_msec() - started_at
		rejection = kind if kind != "D" else ""
		reload_status = "applied" if kind == "D" else "rejected"
		bundle.clear()
		inflight = ""
		return
	if kind == "C" and digest == inflight:
		offset += CHUNK
		inflight = ""
	elif not inflight.is_empty():
		offset = 0
		inflight = ""

func _chunk() -> String:
	var end := mini(offset + CHUNK, bundle.size())
	var payload := "!%s:%d:%d:" % [revision, offset, bundle.size()] + Marshalls.raw_to_base64(bundle.slice(offset, end))
	inflight = payload.sha256_text()
	reload_status = "%d%%" % int(100.0 * end / bundle.size())
	return payload
