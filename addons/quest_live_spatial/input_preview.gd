@tool
extends RefCounted

# OpenXR joint order: palm, wrist, then thumb through little finger.
const PARENT := [1, -1, 1, 2, 3, 4, 1, 6, 7, 8, 9, 1, 11, 12, 13, 14, 1, 16, 17, 18, 19, 1, 21, 22, 23, 24]
const TIPS := [5, 10, 15, 20, 25]
var node: MultiMeshInstance3D
var kind := ""
var until := 0
var current := []
var goal := []
var count := 0

func clear() -> void:
	if is_instance_valid(node):
		node.free()
	node = null
	kind = ""
	current = []
	goal = []

func _create(root: Node3D, side: int) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 10
	sphere.rings = 5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.render_priority = 5
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color("38cdff") if side == 0 else Color("ff67b5")
	sphere.material = mat
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = sphere
	batch.instance_count = 52
	batch.visible_instance_count = 0
	node = MultiMeshInstance3D.new()
	node.name = "QuestLeftPreview" if side == 0 else "QuestRightPreview"
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node, false, Node.INTERNAL_MODE_BACK)

func _kind(value: Variant) -> String:
	if not value is Array or value.size() != 2:
		return ""
	if value[0] is int and value[0] > 0 and value[0] < (1 << 26) and value[1] is PackedVector3Array and value[1].size() == 26:
		for point in value[1]:
			if not point.is_finite() or point.length_squared() > 1000000:
				return ""
		return "hand"
	for pose in value:
		if not pose is Transform3D or not pose.is_finite() or pose.origin.length_squared() > 1000000 or not pose.basis.determinant() > 0.000001:
			return ""
	return "controller"

func update(root: Node3D, side: int, value: Variant) -> void:
	var next := _kind(value)
	if next.is_empty():
		clear()
		return
	if not is_instance_valid(node):
		_create(root, side)
	goal = value
	if next == "controller":
		goal = [value[0].orthonormalized(), value[1].orthonormalized()]
	if next != kind or (next == "hand" and current[0] != value[0]):
		current = goal.duplicate(true)
	kind = next
	until = Time.get_ticks_msec() + 500

func _part(pose: Transform3D, size: Vector3, brightness := 1.0) -> void:
	node.multimesh.set_instance_transform(count, Transform3D(pose.basis * Basis.from_scale(size), pose.origin))
	node.multimesh.set_instance_color(count, Color(brightness, brightness, brightness))
	count += 1

func _bone(a: Vector3, b: Vector3, radius: float) -> void:
	var offset := b - a
	if offset.length_squared() < 0.0000001:
		return
	var basis := Basis(Quaternion(Vector3.UP, offset.normalized()))
	_part(Transform3D(basis, (a + b) * 0.5), Vector3(radius, offset.length() * 0.56, radius), 0.74)

func tick(delta: float) -> void:
	if kind.is_empty():
		return
	if Time.get_ticks_msec() > until or not is_instance_valid(node):
		clear()
		return
	var weight := 1.0 - exp(-38.0 * delta)
	count = 0
	if kind == "hand":
		var points: PackedVector3Array = current[1]
		for i in PARENT.size():
			if current[0] & (1 << i):
				var to: Vector3 = goal[1][i]
				points[i] = points[i].lerp(to, weight) if points[i].distance_squared_to(to) < 0.25 else to
		for i in PARENT.size():
			if not current[0] & (1 << i):
				continue
			var parent: int = PARENT[i]
			if parent >= 0 and current[0] & (1 << parent):
				_bone(points[parent], points[i], 0.006)
			var radius := 0.013 if i in TIPS or i < 2 else 0.008
			_part(Transform3D(Basis.IDENTITY, points[i]), Vector3.ONE * radius)
	else:
		for i in 2:
			current[i] = current[i].interpolate_with(goal[i], weight) if current[i].origin.distance_squared_to(goal[i].origin) < 0.25 else goal[i]
		var grip: Transform3D = current[0]
		var aim: Transform3D = current[1]
		_part(grip, Vector3(0.034, 0.07, 0.036))
		_part(grip.translated_local(Vector3(0, 0.055, -0.018)), Vector3(0.05, 0.025, 0.061), 0.75)
		var end := aim * Vector3(0, 0, -0.45)
		_bone(aim.origin, end, 0.007)
		_part(Transform3D(Basis.IDENTITY, end), Vector3.ONE * 0.016)
	node.multimesh.visible_instance_count = count
