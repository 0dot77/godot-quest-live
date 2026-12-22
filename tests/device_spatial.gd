extends SceneTree

# Run with adb reverse tcp:6088 tcp:26472. Probe only the signed return path.
# No room query and no application of returned poses.
class Probe extends RefCounted:
	var count := 0
	func command() -> Array:
		return ["edit", "res://sample/main.tscn"]
	func receive(reply: Variant) -> void:
		if reply is Array:
			count += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var zip := ZIPReader.new()
	if zip.open("res://build/quest-spatial.apk") != OK:
		quit(1)
		return
	var host := preload("res://addons/quest_live/server.gd").new()
	var probe := Probe.new()
	host.extension = probe
	if host.start(zip.read_file("assets/quest_live.key"), 26472) != OK:
		quit(1)
		return
	var scene := preload("res://sample/main.tscn").instantiate()
	root.add_child(scene)
	host.snapshot(scene)
	var until := Time.get_ticks_msec() + 22000
	while Time.get_ticks_msec() < until:
		host.poll()
		if probe.count >= 5 and host.confirmed == host.body.sha256_text():
			print("Quest USB snapshot and signed return PASS")
			quit()
			return
		OS.delay_msec(5)
		await process_frame
	print("USB timeout, connections ", host.connections, ", replies ", probe.count)
	quit(1)
