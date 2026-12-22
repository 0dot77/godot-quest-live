extends Node3D

var behavior = preload("res://sample/behavior.gd").new()
var presses := 0
var frames := 0
var depth: Object
var mode := "Desktop"
var sync: Node
const SCENE_PERMISSION := "com.oculus.permission.USE_SCENE"
var requested := false
var depth_enabled := false
var place_after_frames := 0
var spatial := preload("res://sample/spatial.gd").new()
const Hands = preload("res://addons/quest_live/runtime/hands.gd")

func _ready() -> void:
	for hand in [$Origin/Left, $Origin/Right]:
		hand.button_pressed.connect(_pressed.bind(hand))
	var xr := XRServer.find_interface("OpenXR") as OpenXRInterface
	if xr and xr.is_initialized():
		get_viewport().use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		mode = "VR"
		# Only the sample content moves. Tracking and physical anchors stay in XR space.
		$Origin.top_level = true
		if has_node("Counter"):
			$Counter.pixel_size = 0.0005
			if has_node("Cube"):
				$Counter.position = $Cube.position + Vector3.UP * 0.20
		if get_node_or_null("Cube") is MeshInstance3D and $Cube.material_override is StandardMaterial3D:
			$Cube.material_override.emission_enabled = true
			$Cube.material_override.emission = Color("086460")
		xr.session_focussed.connect(_queue_placement)
		xr.pose_recentered.connect(_queue_placement)
		_queue_placement()
		var hands := Hands.new()
		$Origin.add_child(hands)
		hands.pinched.connect(_pinch)
		if OS.has_feature("android"):
			spatial.setup($Origin)
			get_tree().on_request_permissions_result.connect(_permission_result)
			xr.session_begun.connect(_begin_mr.bind(xr))
			xr.session_stopping.connect(_stop_depth)
	sync = preload("res://addons/quest_live/runtime/live.gd").attach(self)

func _queue_placement() -> void:
	place_after_frames = 5

func _place_in_front() -> void:
	if not get_node_or_null("Cube") is Node3D:
		return
	var view: Transform3D = $Origin/Camera.global_transform.orthonormalized()
	var target := view * Vector3(0, -0.04, -0.85)
	global_transform = Transform3D(view.basis, target - view.basis * $Cube.position)
	print("QuestLive: placed in view=", $Origin/Camera.is_position_in_frustum($Cube.global_position), " mode=", mode)

func _pinch(side: int) -> void:
	_pressed(&"grip_click" if side == 0 else &"trigger_click")

func _begin_mr(xr: OpenXRInterface) -> void:
	if XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND not in xr.get_supported_environment_blend_modes():
		return
	xr.environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND
	get_viewport().transparent_bg = true
	mode = "MR"
	if Engine.has_singleton("OpenXRMetaEnvironmentDepthExtension") and ClassDB.class_exists("OpenXRMetaEnvironmentDepth"):
		depth = Engine.get_singleton("OpenXRMetaEnvironmentDepthExtension")
	if SCENE_PERMISSION in OS.get_granted_permissions():
		_start_depth()
	elif not requested:
		requested = true
		if OS.request_permission(SCENE_PERMISSION):
			_start_depth()

func _permission_result(permission: String, granted: bool) -> void:
	if permission == SCENE_PERMISSION and granted and mode == "MR":
		_start_depth()

func _start_depth() -> void:
	spatial.begin()
	if depth_enabled and depth and depth.is_environment_depth_supported() and not depth.is_environment_depth_started():
		depth.start_environment_depth()
		if depth.is_environment_depth_started():
			if not $Origin/Camera.has_node("Depth"):
				var node: Node = ClassDB.instantiate("OpenXRMetaEnvironmentDepth")
				node.name = "Depth"
				$Origin/Camera.add_child(node)
			$Origin/Camera/Depth.visible = true
			mode = "MR + Depth"

func _stop_depth() -> void:
	spatial.active = false
	if has_node("Origin/Camera/Depth"):
		$Origin/Camera/Depth.visible = false
	if depth and depth.is_environment_depth_started():
		depth.stop_environment_depth()
	mode = "VR"

func _exit_tree() -> void:
	_stop_depth()

func _pressed(button: StringName, hand: XRController3D = null) -> void:
	spatial.action(button, hand)
	if button == &"grip_click":
		_place_in_front()
	elif button == &"ax_button" and depth:
		if mode == "MR + Depth":
			depth_enabled = false
			depth.stop_environment_depth()
			$Origin/Camera/Depth.visible = false
			mode = "MR"
		elif mode == "MR" and SCENE_PERMISSION in OS.get_granted_permissions():
			depth_enabled = true
			_start_depth()
	elif button == &"trigger_click":
		presses += 1
		if get_node_or_null("Cube") is MeshInstance3D and $Cube.material_override is StandardMaterial3D:
			$Cube.material_override.albedo_color = behavior.trigger_color(presses)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		_pressed(&"trigger_click")

func _process(_delta: float) -> void:
	frames += 1
	if place_after_frames > 0:
		place_after_frames -= 1
		if place_after_frames == 0:
			_place_in_front()
	if has_node("Counter"):
		$Counter.text = "%s   /   %d   /   hits %d   /   %d fps\n%s" % [mode, frames, presses, Engine.get_frames_per_second(), spatial.status]

func quest_save() -> Dictionary:
	return {"frames": frames, "presses": presses, "pose": transform, "depth": depth_enabled}

func quest_restore(saved: Dictionary) -> void:
	frames = saved.frames
	presses = saved.presses
	transform = saved.pose
	place_after_frames = 0
	depth_enabled = saved.depth
	if mode != "Desktop" and SCENE_PERMISSION in OS.get_granted_permissions():
		_begin_mr(XRServer.find_interface("OpenXR") as OpenXRInterface)
