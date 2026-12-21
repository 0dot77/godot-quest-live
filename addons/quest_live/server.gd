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

func start(secret: PackedByteArray) -> Error:
	key = secret
	return server.listen(6088, "127.0.0.1")

func snapshot(root: Node) -> void:
	body = ""
	if not root or root.scene_file_path != "res://sample/main.tscn":
		return
	var cube := root.get_node_or_null("Cube") as MeshInstance3D
	if cube and cube.material_override is StandardMaterial3D:
		var source := FileAccess.get_file_as_string("res://sample/behavior.gd")
		body = Marshalls.raw_to_base64(var_to_bytes([cube.transform, cube.material_override.albedo_color, source]))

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
	var size := peer.get_available_bytes()
	if size > 0:
		buffer += peer.get_string(mini(size, 179))
	if buffer.length() >= 178:
		var nonce := buffer.left(48)
		var request := buffer.left(113)
		if buffer == request + sign_text("request" + request) + "\n" and not body.is_empty() and body.length() <= 130000:
			confirmed = request.right(64) if request[48] == "+" else ""
			failed = request.right(64) if request[48] == "-" else ""
			peer.put_data((sign_text(nonce + body) + body + "\n").to_utf8_buffer())
			last_served = Time.get_ticks_msec()
		peer = null
	elif Time.get_ticks_msec() > deadline or peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		peer = null
