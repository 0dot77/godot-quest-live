extends Node3D

func setup_scene(entity: Object) -> void:
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.001
	label.font_size = 30
	if entity.custom_data.get("quest_live", false):
		label.text = "PIN"
		label.modulate = Color("82ffd9")
		var marker := MeshInstance3D.new()
		var shape := SphereMesh.new()
		shape.radius = 0.035
		shape.height = 0.07
		marker.mesh = shape
		add_child(marker)
		label.position.y = 0.08
	else:
		label.text = " / ".join(entity.get_semantic_labels())
		if label.text.is_empty():
			return
		label.modulate = Color("ffca85")
	add_child(label)
