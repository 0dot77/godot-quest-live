@tool
extends EditorPlugin

const BRIDGE := &"_quest_live_bridge_v2"
var session := preload("session.gd").new()
var bridge
var dock: EditorDock
var list: VBoxContainer
var status: Label
var info: Label
var progress: ProgressBar
var editing: CheckBox
var follow: CheckBox
var head_status: Label
var show_inputs: CheckBox
var input_status: Label
var display: OptionButton
var height: HSlider
var fetch: Button
var save: Button
var open: Button
var clear: Button
var dialog: EditorFileDialog
var ko := false
var connection := -1
var selected_root := 0
var dialog_root := 0

func _t(en: String, kr: String) -> String:
	return kr if ko else en

func _label(value: String, title := false) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if title:
		label.add_theme_font_override("font", dock.get_theme_font("bold", "EditorFonts"))
	list.add_child(label)
	return label

func _button(title: String, icon: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.icon = dock.get_theme_icon(icon, "EditorIcons")
	button.custom_minimum_size.y = 32 * EditorInterface.get_editor_scale()
	button.pressed.connect(action)
	list.add_child(button)
	return button

func _enter_tree() -> void:
	ko = TranslationServer.get_tool_locale().begins_with("ko")
	session.placed.connect(_commit)
	dock = EditorDock.new()
	dock.title = "Spatial"
	dock.layout_key = "QuestLiveSpatial"
	dock.default_slot = EditorDock.DOCK_SLOT_RIGHT_BL
	dock.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_dock(dock)
	dock.dock_icon = dock.get_theme_icon("MeshInstance3D", "EditorIcons")
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dock.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + side, roundi(10 * EditorInterface.get_editor_scale()))
	scroll.add_child(margin)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", roundi(8 * EditorInterface.get_editor_scale()))
	margin.add_child(list)
	status = _label("", true)
	status.add_theme_color_override("font_color", Color("84ded3"))
	_label(_t("Room mesh", "공간 메시"), true)
	_label(_t("Preview a scan in this scene. Only Save writes room data to disk.", "현재 씬에 스캔을 겹쳐 봅니다. 파일 저장을 눌러야 디스크에 기록됩니다."))
	fetch = _button("", "ArrowDown", _fetch)
	progress = ProgressBar.new()
	list.add_child(progress)
	info = _label("")
	display = OptionButton.new()
	display.add_item(_t("Interior · cutaway", "실내 · 앞벽 숨김"))
	display.add_item(_t("Reverse faces", "반대 면 보기"))
	display.add_item(_t("Solid · both sides", "전체 · 양면 보기"))
	list.add_child(display)
	_label(_t("Section height", "단면 높이"))
	height = HSlider.new()
	height.min_value = 5
	height.max_value = 100
	height.value = 100
	list.add_child(height)
	display.item_selected.connect(func(mode): session.style_room(mode, height.value / 100.0))
	height.value_changed.connect(func(value): session.style_room(display.selected, value / 100.0))
	follow = CheckBox.new()
	follow.text = _t("Show Quest pose", "Quest 위치와 방향 표시")
	follow.toggled.connect(session.track)
	list.add_child(follow)
	head_status = _label("")
	show_inputs = CheckBox.new()
	show_inputs.text = _t("Hands and controllers", "손과 컨트롤러 표시")
	show_inputs.toggled.connect(session.track_inputs)
	list.add_child(show_inputs)
	input_status = _label("")
	input_status.add_theme_color_override("font_color", Color("bcd4e0"))
	open = _button(_t("Open scan…", "스캔 열기…"), "Folder", _choose.bind(false))
	save = _button(_t("Save scan…", "스캔 파일 저장…"), "Save", _choose.bind(true))
	clear = _button(_t("Clear preview", "미리보기 지우기"), "Clear", session.clear_room)
	list.add_child(HSeparator.new())
	_label(_t("Quest → Godot", "Quest → Godot"), true)
	editing = CheckBox.new()
	editing.text = _t("Allow placement", "헤드셋에서 배치 허용")
	editing.toggled.connect(_toggle)
	list.add_child(editing)
	_label(_t("Grip or pinch the sample cube. Release to apply one undoable edit. Save the scene to keep it.", "샘플 큐브를 그립 또는 핀치로 잡고 놓으면 한 번의 편집으로 적용됩니다. 씬 저장 전까지 되돌릴 수 있습니다."))
	dialog = EditorFileDialog.new()
	dialog.access = EditorFileDialog.ACCESS_FILESYSTEM
	dialog.add_filter("*.qlroom", "Quest Live Room")
	dialog.file_selected.connect(_file)
	dock.add_child(dialog)
	_process(0)

func _toggle(enabled: bool) -> void:
	session.editing = enabled
	session.cancel()

func _fetch() -> void:
	editing.button_pressed = false
	if session.transfer:
		session.cancel()
	else:
		session.request_room()

func _choose(writing: bool) -> void:
	dialog_root = selected_root
	dialog.file_mode = EditorFileDialog.FILE_MODE_SAVE_FILE if writing else EditorFileDialog.FILE_MODE_OPEN_FILE
	dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	dialog.current_file = "room.qlroom" if writing else ""
	dialog.popup_file_dialog()

func _file(path: String) -> void:
	if dialog_root != selected_root or not selected_root:
		return
	var writing := dialog.file_mode == EditorFileDialog.FILE_MODE_SAVE_FILE
	if writing and not path.to_lower().ends_with(".qlroom"):
		return
	var ok := session.save_room(path) if writing else session.open_room(path)
	session.message = "" if ok else _t("Check file format and permissions", "파일 형식과 접근 권한을 확인하세요")

func _commit(node: Node3D, pose: Transform3D) -> void:
	if session.root != EditorInterface.get_edited_scene_root() or not editing.button_pressed:
		return
	var history := get_undo_redo()
	history.create_action("Place from Quest", UndoRedo.MERGE_DISABLE, session.root)
	history.add_do_property(node, "transform", pose)
	history.add_undo_property(node, "transform", node.transform)
	history.commit_action()

func _detach() -> void:
	if bridge and bridge.extension == session:
		bridge.extension = null
	bridge = null

func _process(delta: float) -> void:
	var base := EditorInterface.get_base_control()
	var current = base.get_meta(BRIDGE) if base.has_meta(BRIDGE) else null
	var scene := EditorInterface.get_edited_scene_root() as Node3D
	var id := scene.get_instance_id() if scene else 0
	if id != selected_root:
		selected_root = id
		editing.button_pressed = false
		follow.button_pressed = false
		show_inputs.button_pressed = false
		session.reset(scene)
	if bridge != current:
		_detach()
		bridge = current
		if bridge:
			bridge.extension = session
		connection = -1
	var online: bool = bridge != null and bridge.peer != null and bridge.supports_return and Time.get_ticks_msec() - bridge.last_served < 2000
	var link: int = bridge.connections if online else -1
	if connection != link or not bridge:
		follow.button_pressed = false
		show_inputs.button_pressed = false
		if editing.button_pressed or session.transfer:
			editing.button_pressed = false
			session.cancel()
		connection = link
	session.tick(delta)
	var ready: bool = online and scene != null and not scene.scene_file_path.is_empty()
	status.text = _t("Open a 3D scene", "3D 씬을 여세요") if not scene else (_t("Connected · ADB", "ADB 연결됨") if ready else _t("Offline · open a saved scan", "오프라인 · 저장한 스캔 열기"))
	if scene and scene.scene_file_path.is_empty():
		status.text = _t("Save scene to connect", "씬을 저장하면 연결됩니다")
	elif bridge and bridge.peer and not bridge.supports_return and bridge.last_served:
		status.text = _t("Update the debug APK", "디버그 APK를 업데이트하세요")
	var capable: bool = online and "supports_pose" in bridge and bridge.supports_pose
	var can_show: bool = capable and "supports_inputs" in bridge and bridge.supports_inputs
	show_inputs.disabled = not ready or not can_show or not session.transfer.is_empty()
	input_status.visible = show_inputs.button_pressed or (ready and capable and not can_show)
	if show_inputs.button_pressed:
		var names := {"": _t("Waiting", "대기"), "hand": _t("Hand", "손"), "controller": _t("Controller", "컨트롤러")}
		input_status.text = _t("Blue L · %s   /   Pink R · %s", "하늘색 왼쪽 · %s   /   분홍색 오른쪽 · %s") % [names[session.inputs[0].kind], names[session.inputs[1].kind]]
	elif input_status.visible:
		input_status.text = _t("Update the debug APK for hand tracking", "손 표시에는 새 디버그 APK가 필요합니다")
	follow.disabled = not ready or not capable or not session.transfer.is_empty()
	head_status.visible = follow.button_pressed or (ready and not capable)
	if not capable:
		head_status.text = _t("Update the debug APK for tracking", "위치 표시에는 새 디버그 APK가 필요합니다")
	elif is_instance_valid(session.headset):
		head_status.text = _t("Tracking · orange arrow", "추적 중 · 주황색 화살표")
	else:
		head_status.text = _t("Waiting for headset tracking", "헤드셋 추적 대기 중")
	fetch.disabled = not ready
	fetch.text = _t("Cancel import", "가져오기 취소") if session.transfer else _t("Import from Quest", "Quest에서 가져오기")
	progress.visible = not session.transfer.is_empty()
	progress.max_value = maxi(1, session.total)
	progress.value = session.partial.size()
	open.disabled = not scene or progress.visible
	save.disabled = session.data.is_empty() or progress.visible
	clear.disabled = save.disabled
	editing.disabled = not ready or progress.visible or bridge.tracked.is_empty()
	if editing.disabled:
		editing.button_pressed = false
	info.text = session.message
	if not info.text and not session.data.is_empty():
		info.text = _t("%d triangles · reimport after recenter", "삼각형 %d개 · 재정렬 후 다시 가져오세요") % (session.data.decode_u32(4) / 3)
	info.visible = not info.text.is_empty()

func _exit_tree() -> void:
	_detach()
	session.reset(null)
	remove_dock(dock)
	dock.queue_free()
