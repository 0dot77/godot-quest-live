extends Node3D

signal pinched(side: int)
var held := [false, false]
var tips: Array[MeshInstance3D] = []

func _ready() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.012
	sphere.height = 0.024
	for i in 4:
		var tip := MeshInstance3D.new()
		tip.mesh = sphere
		tip.visible = false
		add_child(tip)
		tips.append(tip)

func update_pinch(side: int, distance: float) -> void:
	if distance > 0.045:
		held[side] = false
	elif distance < 0.022 and not held[side]:
		held[side] = true
		pinched.emit(side)

func _process(_delta: float) -> void:
	for side in 2:
		var tracker := XRServer.get_tracker(&"/user/hand_tracker/left" if side == 0 else &"/user/hand_tracker/right") as XRHandTracker
		var valid := tracker != null and tracker.has_tracking_data and tracker.hand_tracking_source != XRHandTracker.HAND_TRACKING_SOURCE_CONTROLLER
		var index := XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP
		var thumb := XRHandTracker.HAND_JOINT_THUMB_TIP
		if valid:
			valid = (tracker.get_hand_joint_flags(index) & tracker.get_hand_joint_flags(thumb) & XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID) != 0
		var a := tips[side * 2]
		var b := tips[side * 2 + 1]
		a.visible = valid
		b.visible = valid
		if valid:
			a.position = tracker.get_hand_joint_transform(index).origin
			b.position = tracker.get_hand_joint_transform(thumb).origin
			update_pinch(side, a.position.distance_to(b.position))
		else:
			held[side] = false
