@tool
extends EditorPlugin

const SAMPLE := "org.godotengine.questlive"
var emblem: Control
var auto_reload: CheckBox
var reload_info: Label
var transfer_bar: ProgressBar
var cancel_button: Button
var reload_due := 0
var reload_path := ""
var details: Label
var selection_info: Label
var enable_button: Button
var disable_button: Button
var korean := false
var device_actions: Array[Button] = []
const VR = preload("vr.gd")
const ADB = preload("adb.gd")
var bridge := preload("server.gd").new()
var exporter := preload("export.gd").new()
var dock: EditorDock
var bar: HBoxContainer
var box: VBoxContainer
var status: Label
var live: Label
var path: LineEdit
var serial: LineEdit
var package_id: LineEdit
var wifi := {}
var wifi_prompt: ConfirmationDialog
var wifi_status: Label
var wifi_wait := -1
var worker := Thread.new()
var elapsed := 0.0
var settings: EditorSettings

func _enter_tree() -> void:
	settings = EditorInterface.get_editor_settings()
	var secret: String = settings.get_project_metadata("quest_live", "secret", "")
	if secret.length() != 64:
		secret = Crypto.new().generate_random_bytes(32).hex_encode()
		settings.set_project_metadata("quest_live", "secret", secret)
	exporter.key = secret.hex_decode()
	add_export_plugin(exporter)
	dock = EditorDock.new()
	dock.title = "Quest Live"
	dock.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	dock.layout_key = "QuestLive"
	dock.default_slot = EditorDock.DOCK_SLOT_RIGHT_BL
	var scale := EditorInterface.get_editor_scale()
	korean = TranslationServer.get_tool_locale().begins_with("ko")
	dock.dock_icon = _icon("XROrigin3D")
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, roundi(8 * scale))
	dock.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", roundi(9 * scale))
	margin.add_child(column)
	var panel := PanelContainer.new()
	var style := _surface(Color("102637"), 10, 11)
	style.set_border_width_all(maxi(1, roundi(scale)))
	style.border_color = Color("24495a")
	panel.add_theme_stylebox_override("panel", style)
	column.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(10 * scale))
	panel.add_child(row)
	emblem = Control.new()
	emblem.custom_minimum_size = Vector2(35, 35) * scale
	emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	emblem.draw.connect(_draw_emblem)
	row.add_child(emblem)
	var summary := VBoxContainer.new()
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(summary)
	live = _text(summary, "")
	live.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	live.add_theme_color_override("font_color", Color("92f5db"))
	live.add_theme_font_override("font", _base().get_theme_font("bold", "EditorFonts"))
	details = _text(summary, "")
	details.add_theme_color_override("font_color", Color("b3cad6"))
	_small(details)
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(tabs)
	tabs.add_theme_stylebox_override("panel", _surface(Color.TRANSPARENT, 0, 0))
	tabs.tab_alignment = TabBar.ALIGNMENT_CENTER
	for state in ["selected", "hovered", "unselected"]:
		var selected: bool = state == "selected"
		var tab_style := _surface(Color("23615e") if selected else Color("142638") if state == "hovered" else Color("1a2e3d"), 5, 6)
		tab_style.content_margin_left = 16 * scale
		tab_style.content_margin_right = 16 * scale
		tabs.add_theme_stylebox_override("tab_" + state, tab_style)
		tabs.add_theme_color_override("font_" + state + "_color", Color("cafff0") if selected else Color("bfd0da"))
	box = _page(tabs, _tr("Live", "라이브"))
	_heading(_tr("Quest device", "Quest 기기"))
	var run := _action(box, _tr("Run on Quest", "Quest에서 실행"), _device.bind(true), "Play")
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var fill := StyleBoxFlat.new()
		fill.set_corner_radius_all(roundi(7 * scale))
		fill.set_content_margin_all(7 * scale)
		fill.bg_color = {"normal": Color("80e3cf"), "hover": Color("a8f4df")}.get(state, Color("56c5b5"))
		run.add_theme_stylebox_override(state, fill)
		var suffix: String = "" if state == "normal" else "_" + state
		run.add_theme_color_override("font" + suffix + "_color", Color("0c2933"))
		run.add_theme_color_override("icon" + suffix + "_color", Color("0c2933"))
	run.add_theme_font_override("font", _base().get_theme_font("bold", "EditorFonts"))
	_action(box, _tr("Reconnect", "재연결"), _reconnect, "Reload")
	_hint(_tr("Run restarts the app. Reconnect keeps it running.", "실행하면 앱이 다시 시작됩니다. 재연결하면 현재 실행을 유지합니다."))
	box.add_child(HSeparator.new())
	_heading(_tr("Scene sync", "씬 동기화"))
	selection_info = _hint("")
	var actions := HBoxContainer.new()
	box.add_child(actions)
	enable_button = _button(actions, _tr("Sync", "동기화"), _mark_selected.bind(true), "Add")
	disable_button = _button(actions, _tr("Remove", "해제"), _mark_selected.bind(false), "ZoomLess")
	disable_button.tooltip_text = _tr("Stop syncing the selected nodes. Nodes stay in your scene.", "선택한 노드를 씬에 남겨두고 동기화만 해제합니다.")
	box.add_child(HSeparator.new())
	_heading(_tr("Scene hot reload", "씬 핫 리로드"))
	_button(box, _tr("Reload saved scene", "저장한 씬 다시 불러오기"), _reload_saved, "Reload")
	auto_reload = CheckBox.new()
	auto_reload.text = _tr("Reload on save", "저장 시 자동 리로드")
	auto_reload.button_pressed = settings.get_project_metadata("quest_live", "auto_reload", false)
	auto_reload.toggled.connect(_toggle_reload)
	box.add_child(auto_reload)
	reload_info = _hint(_tr("Recreates the scene, including new nodes and assets. Runtime state may reset.", "새 노드와 리소스를 포함해 씬을 다시 만듭니다. 실행 상태가 초기화될 수 있습니다."))
	transfer_bar = ProgressBar.new()
	transfer_bar.show_percentage = false
	transfer_bar.custom_minimum_size.y = roundi(6 * scale)
	transfer_bar.add_theme_stylebox_override("background", _surface(Color("102637"), 3, 0))
	transfer_bar.add_theme_stylebox_override("fill", _surface(Color("80e3cf"), 3, 0))
	box.add_child(transfer_bar)
	transfer_bar.hide()
	cancel_button = _button(box, _tr("Cancel transfer", "전송 취소"), _cancel_reload, "Stop")
	cancel_button.hide()
	scene_saved.connect(_saved)
	resource_saved.connect(_resource_saved)
	EditorInterface.get_resource_filesystem().resources_reimported.connect(_reimported)
	box = _page(tabs, _tr("Setup", "설정"))
	_heading(_tr("Android build", "Android 빌드"))
	package_id = _field("package", _tr("Package ID", "패키지 ID"), _package_default())
	serial = _field("serial", _tr("Device serial", "기기 시리얼"), "")
	serial.placeholder_text = _tr("Auto · one device", "한 대 연결 시 자동")
	serial.secret = true
	path = _field("adb", _tr("ADB executable", "ADB 실행 파일"), "")
	path.placeholder_text = _tr("Auto-detect", "자동 탐색")
	_action(box, _tr("Check connection", "ADB 연결 확인"), _device.bind(false), "Search")
	box.add_child(HSeparator.new())
	_heading(_tr("Wireless ADB", "무선 ADB"))
	wifi_status = _hint(_tr("Connect via USB first. Use trusted Wi-Fi only.", "먼저 USB를 연결하세요. 신뢰하는 Wi-Fi에서만 사용하세요."))
	wifi_prompt = ConfirmationDialog.new()
	wifi_prompt.title = _tr("Enable wireless ADB?", "무선 ADB를 켤까요?")
	wifi_prompt.dialog_text = _tr("Opens unencrypted TCP port 5555 on the Quest.\nKeep USB attached until sync is confirmed.\nUse USB only before leaving this network.", "Quest의 TCP 5555 포트를 엽니다. 통신은 암호화되지 않습니다.\n동기화를 확인할 때까지 USB를 연결해 두세요.\n네트워크를 떠나기 전 USB 전용으로 전환하세요.")
	wifi_prompt.confirmed.connect(_wireless.bind("enable"))
	dock.add_child(wifi_prompt)
	_action(box, _tr("Enable Wi-Fi via USB", "USB로 무선 ADB 켜기"), _confirm_wifi, "NetworkMaster")
	_action(box, _tr("USB only · turn Wi-Fi ADB off", "USB 전용 · 무선 ADB 끄기"), _wireless.bind("disable"), "Stop")
	box.add_child(HSeparator.new())
	_heading(_tr("Debug APK", "디버그 APK"))
	if FileAccess.file_exists("res://sample/main.tscn") and _package_default() == SAMPLE:
		_action(box, _tr("Install & run sample", "샘플 설치 및 실행"), _install, "ArrowDown")
	_action(box, _tr("Build, install & run", "빌드·설치 후 실행"), _rebuild, "Play").tooltip_text = _tr("Exports saved files and replaces the debug app. Restarts Quest Live.", "저장된 파일로 디버그 앱을 교체하고 다시 실행합니다.")
	_hint(_tr("Install the updated debug APK once. Rebuild for native plugins or permissions.", "새 디버그 APK를 한 번 설치하세요. 권한·네이티브 플러그인 변경 시 다시 빌드하세요."))
	box.add_child(HSeparator.new())
	_heading(_tr("PippinVR · Experimental", "PippinVR · 실험 기능"))
	var vr := VR.status()
	var runtime := _text(box, _tr("Runtime configured", "런타임 설정됨") if vr.ok else _tr("Optional · launch with vr-editor.sh", "선택 사항 · vr-editor.sh로 실행"))
	runtime.tooltip_text = vr.message
	if vr.ok:
		_hint(_tr("Mac preview may hang on exit. USB hot reload runs independently.", "Mac 미리보기가 종료 중 멈출 수 있습니다. USB 핫 리로드는 독립적으로 동작합니다."))
	status = _text(column, "")
	status.visible = false
	add_dock(dock)
	_base().set_meta(&"_quest_live_bridge_v2", bridge)
	bar = HBoxContainer.new()
	bar.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_control_to_container(CONTAINER_TOOLBAR, bar)
	_button(bar, "VR Preview", _preview, "XROrigin3D").tooltip_text = _tr("Experimental Mac preview with PippinVR", "PippinVR을 사용하는 실험적 Mac 미리보기")
	_action(bar, "MR Device", _device.bind(true), "Android").tooltip_text = _tr("Restart the installed Quest app", "설치된 Quest 앱 재시작")
	if bridge.start(exporter.key) != OK:
		live.add_theme_color_override("font_color", Color("ffc28e"))
		live.text = _tr("Sync unavailable", "동기화 중지")
		details.text = _tr("Port 6088 is in use. Close the other editor.", "6088 포트가 사용 중입니다. 다른 에디터를 닫으세요.")
	_refresh_selection()

func _surface(color: Color, radius: int, padding: int) -> StyleBoxFlat:
	var scale := EditorInterface.get_editor_scale()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(roundi(radius * scale))
	style.set_content_margin_all(padding * scale)
	return style

func _draw_emblem() -> void:
	emblem.draw_set_transform(Vector2.ZERO, 0, emblem.size / 36.0)
	emblem.draw_colored_polygon(PackedVector2Array([Vector2(18, 0), Vector2(34, 9), Vector2(18, 18), Vector2(2, 9)]), Color("9df7df"))
	emblem.draw_colored_polygon(PackedVector2Array([Vector2(2, 11), Vector2(17, 20), Vector2(17, 36), Vector2(2, 27)]), Color("24b8af"))
	emblem.draw_colored_polygon(PackedVector2Array([Vector2(34, 11), Vector2(19, 20), Vector2(19, 36), Vector2(34, 27)]), Color("167577"))
	emblem.draw_circle(Vector2(31, 29), 6, Color("102637"), true, -1, true)
	emblem.draw_circle(Vector2(31, 29), 4, live.get_theme_color("font_color"), true, -1, true)

func _small(label: Label) -> void:
	label.add_theme_font_size_override("font_size", roundi(_base().get_theme_font_size("font_size", "Label") * 0.9))

func _hint(value: String) -> Label:
	var label := _text(box, value)
	_small(label)
	label.modulate.a = 0.82
	return label

func _base() -> Control:
	return EditorInterface.get_base_control()

func _icon(id: String) -> Texture2D:
	return _base().get_theme_icon(id, "EditorIcons")

func _tr(en: String, ko: String) -> String:
	return ko if korean else en

func _package_default() -> String:
	var preset := ConfigFile.new()
	if FileAccess.file_exists("res://export_presets.cfg") and preset.load("res://export_presets.cfg") == OK:
		for section in preset.get_sections():
			if preset.get_value(section, "platform", "") == "Android":
				var id := str(preset.get_value(section + ".options", "package/unique_name", ""))
				return id if not "$" in id else ""
	return ""

func _page(tabs: TabContainer, title: String) -> VBoxContainer:
	var page := ScrollContainer.new()
	page.name = title
	page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(page)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", roundi(7 * EditorInterface.get_editor_scale()))
	page.add_child(list)
	return list

func _text(parent: Control, value: String) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = value
	parent.add_child(label)
	return label

func _heading(value: String) -> void:
	var label := _text(box, value)
	label.add_theme_font_override("font", _base().get_theme_font("bold", "EditorFonts"))

func _button(parent: Control, title: String, action: Callable, icon: String) -> Button:
	var button := Button.new()
	button.text = title
	button.icon = _icon(icon)
	button.pressed.connect(action)
	if parent != bar:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 31 * EditorInterface.get_editor_scale()
	parent.add_child(button)
	return button

func _action(parent: Control, title: String, action: Callable, icon: String) -> Button:
	var button := _button(parent, title, action, icon)
	device_actions.append(button)
	return button

func _field(id: String, title: String, initial: String) -> LineEdit:
	_hint(title)
	var field := LineEdit.new()
	field.text = settings.get_project_metadata("quest_live", id, initial)
	field.text_changed.connect(func(value): settings.set_project_metadata("quest_live", id, value))
	box.add_child(field)
	return field

func _notice(value: String, error := false) -> void:
	status.visible = not value.is_empty()
	status.text = value.left(180)
	status.tooltip_text = value
	status.remove_theme_color_override("font_color")
	if error:
		status.add_theme_color_override("font_color", _base().get_theme_color("error_color", "Editor"))

func _refresh_selection() -> void:
	var root := EditorInterface.get_edited_scene_root()
	var count := 0
	var marked := 0
	for node in EditorInterface.get_selection().get_selected_nodes():
		if node is Node3D and (node == root or node.owner == root):
			count += 1
			if node.is_in_group("quest_live"):
				marked += 1
	enable_button.disabled = count == marked
	disable_button.disabled = marked == 0
	selection_info.text = _tr("Select a 3D node in the scene tree.", "씬 트리에서 3D 노드를 선택하세요.") if count == 0 else _tr("%d selected · %d synced", "%d개 선택 · %d개 동기화") % [count, marked]

func _mark_selected(enabled: bool) -> void:
	var root := EditorInterface.get_edited_scene_root()
	var changes := []
	for node in EditorInterface.get_selection().get_selected_nodes():
		if node is Node3D and (node == root or node.owner == root) and node.is_in_group("quest_live") != enabled:
			changes.append(node)
	if changes.is_empty():
		_notice(_tr("Select a node in this scene.", "현재 씬에서 노드를 선택하세요."))
		return
	var undo := get_undo_redo()
	undo.create_action(_tr("Quest Live · Update targets", "Quest Live · 대상 변경"))
	for node in changes:
		if enabled:
			undo.add_do_method(node, "add_to_group", "quest_live", true)
			undo.add_undo_method(node, "remove_from_group", "quest_live")
		else:
			undo.add_do_method(node, "remove_from_group", "quest_live")
			undo.add_undo_method(node, "add_to_group", "quest_live", true)
	undo.commit_action()
	_notice(_tr("Changed %d nodes. Save and reload the scene.", "%d개 대상 변경 · 저장 후 씬을 다시 불러오세요.") % changes.size())

func _preview() -> void:
	var result := VR.status()
	if result.ok:
		EditorInterface.play_main_scene()
	else:
		dock.make_visible()
		_notice(_tr("Start the editor with vr-editor.sh for VR Preview.", "VR 미리보기는 vr-editor.sh로 에디터를 실행하세요."), true)
		status.tooltip_text = result.message

func _install() -> void:
	if package_id.text.strip_edges() != SAMPLE:
		_notice(_tr("Check the sample package ID.", "샘플 패키지 ID를 확인하세요."), true)
		return
	var apk := ProjectSettings.globalize_path("res://build/quest.apk")
	var zip := ZIPReader.new()
	if zip.open(apk) != OK:
		_notice(_tr("Export a debug APK to build/quest.apk.", "build/quest.apk 디버그 빌드가 필요합니다."), true)
		return
	var matches := zip.read_file("assets/quest_live.key") == exporter.key and zip.read_file("assets/quest_live.client") == FileAccess.get_file_as_bytes(exporter.CLIENT)
	zip.close()
	if not matches:
		_notice(_tr("Key or client changed. Rebuild the APK.", "키 또는 수신기 변경 · APK를 다시 빌드하세요."), true)
		return
	_device(true, false, apk)

func _confirm_wifi() -> void:
	wifi_prompt.popup_centered()

func _reconnect() -> void:
	if wifi.is_empty():
		_device(false, true)
	else:
		_wireless("reconnect")

func _wireless(action: String) -> void:
	if worker.is_started():
		return
	wifi_wait = -1
	_notice(_tr("Switching ADB connection…", "ADB 연결 전환 중…"))
	var job := ADB.wireless.bind(path.text, serial.text, action, wifi.duplicate())
	if worker.start(job) != OK:
		_notice(_tr("Could not start ADB.", "ADB 작업 시작 실패"), true)
		return
	for button in device_actions:
		button.disabled = true

func _connection_result(result: Dictionary) -> void:
	wifi = result.link
	serial.editable = wifi.is_empty()
	bridge.peer = null
	bridge.confirmed = ""
	bridge.last_served = 0
	wifi_wait = -1
	if wifi.is_empty():
		wifi_status.text = _tr("USB only", "USB 전용")
	else:
		wifi_wait = bridge.connections
		wifi_status.text = _tr("Wi-Fi ready · waiting for app sync. Keep USB connected.", "Wi-Fi 연결됨 · 앱 동기화 대기 중입니다. USB를 유지하세요.")

func _rebuild() -> void:
	if worker.is_started():
		return
	_notice(_tr("Building saved project…", "저장한 프로젝트 빌드 중…"))
	var job := ADB.rebuild.bind(path.text, wifi.get("endpoint", serial.text), package_id.text.strip_edges(), exporter.key, wifi.get("identity", ""))
	if worker.start(job) != OK:
		_notice(_tr("Could not start build.", "빌드 시작 실패"), true)
	else:
		for button in device_actions:
			button.disabled = true

func _device(launch: bool, reconnect: bool = false, apk: String = "") -> void:
	dock.make_visible()
	if worker.is_started():
		return
	_notice(_tr("Checking ADB…", "ADB 확인 중…"))
	if worker.start(ADB.run.bind(path.text, wifi.get("endpoint", serial.text), package_id.text, launch, reconnect, apk, wifi.get("identity", ""))) != OK:
		_notice(_tr("Could not start ADB.", "ADB 작업 시작 실패"), true)
	else:
		for button in device_actions:
			button.disabled = true

func _toggle_reload(enabled: bool) -> void:
	settings.set_project_metadata("quest_live", "auto_reload", enabled)
	if not enabled:
		reload_due = 0

func _saved(path_name: String) -> void:
	var root := EditorInterface.get_edited_scene_root()
	if auto_reload.button_pressed and root and (root.scene_file_path == path_name or (root.scene_file_path == bridge.scene_path and bridge.dependencies.has(path_name))):
		reload_path = root.scene_file_path
		reload_due = Time.get_ticks_msec() + 350

func _resource_saved(resource: Resource) -> void:
	_saved(resource.resource_path)

func _reimported(files: PackedStringArray) -> void:
	for file in files:
		_saved(file)

func _reload_saved() -> void:
	reload_due = 0
	var root := EditorInterface.get_edited_scene_root()
	if not root or root.scene_file_path.is_empty() or not bridge.server.is_listening():
		_notice(_tr("Save a scene and check port 6088.", "씬 저장 여부와 6088 포트를 확인하세요."), true)
		return
	bridge.send_scene(root.scene_file_path)

func _cancel_reload() -> void:
	reload_due = 0
	bridge.cancel_reload()

func _reload_feedback(root: Node) -> void:
	if not bridge.bundle.is_empty() and (not root or root.scene_file_path != bridge.scene_path):
		bridge.cancel_reload()
	if reload_due and Time.get_ticks_msec() >= reload_due:
		reload_due = 0
		if root and root.scene_file_path == reload_path:
			_reload_saved()
	var active := not bridge.bundle.is_empty()
	transfer_bar.visible = active
	cancel_button.visible = active
	if active:
		transfer_bar.max_value = bridge.bundle.size()
		transfer_bar.value = bridge.offset
		cancel_button.disabled = not bridge.inflight.is_empty() and bridge.offset + bridge.CHUNK >= bridge.bundle.size()
	match bridge.reload_status:
		"":
			return
		"upgrade":
			reload_info.text = _tr("Install the 1.0 debug build.", "1.0 디버그 APK를 설치하세요.")
		"queued":
			reload_info.text = _tr("Waiting for Quest", "Quest 연결 대기")
		"cancelled":
			reload_info.text = _tr("Transfer cancelled", "전송 취소됨")
		"applied":
			reload_info.text = _tr("Reloaded in %d ms", "리로드 완료 · %d ms") % bridge.reload_ms
		"rejected":
			match bridge.rejection:
				"P":
					reload_info.text = _tr("Open the running main scene and retry.", "기기에서 실행 중인 메인 씬을 열고 다시 시도하세요.")
				"K":
					reload_info.text = _tr("Check scripts and preload paths. Tool scripts are unsupported.", "스크립트와 preload 경로를 확인하세요. 도구 스크립트는 지원하지 않습니다.")
				"X":
					reload_info.text = _tr("Keep an XRCamera3D in the scene.", "씬에 XRCamera3D가 필요합니다.")
				_:
					reload_info.text = _tr("Reload failed. Check assets and device storage.", "리로드 실패 · 리소스와 기기 여유 공간을 확인하세요.")
		_:
			if active:
				var phase := _tr("Sending", "전송 중")
				if not bridge.peer:
					phase = _tr("Waiting for ADB", "ADB 연결 대기")
				elif cancel_button.disabled:
					phase = _tr("Applying", "적용 중")
				elif bridge.resumed_at > 0:
					phase = _tr("Resumed", "이어서 전송")
				reload_info.text = "%s · %s · %.2f MiB" % [phase, bridge.reload_status, bridge.bundle.size() / 1048576.0]
			else:
				reload_info.text = bridge.reload_status

func _process(delta: float) -> void:
	if not is_instance_valid(details):
		return
	if worker.is_started() and not worker.is_alive():
		var result: Dictionary = worker.wait_to_finish()
		for button in device_actions:
			button.disabled = false
		if result.has("link"):
			_connection_result(result)
		_notice(wifi_status.text if result.has("link") and result.ok else result.message, not result.ok)
	var root := EditorInterface.get_edited_scene_root()
	bridge.sample_motion(root)
	bridge.poll()
	elapsed += delta
	if elapsed < 0.15:
		return
	elapsed = 0.0
	_refresh_selection()
	if not bridge.server.is_listening():
		return
	_reload_feedback(root)
	bridge.snapshot(root)
	var recent := bridge.last_served > 0 and Time.get_ticks_msec() - bridge.last_served < 2000
	var scripts: int = bridge.state[2].size() if bridge.state.size() == 3 else 0
	var info := _tr("Nodes  %d    Scripts  %d", "노드 %d개 · 스크립트 %d개") % [bridge.tracked.size(), scripts]
	var color := Color("ffc28e")
	details.text = info
	if bridge.problem:
		live.text = _tr("Sync paused", "동기화 일시 중지")
		details.text = bridge.problem
		color = Color("ffc285")
	elif bridge.body.is_empty():
		live.text = _tr("No targets", "동기화 대상 없음")
		details.text = _tr("Open a saved scene and add nodes.", "저장한 씬을 열고 노드를 추가하세요.")
	elif not recent:
		if not wifi.is_empty() and wifi_wait < 0:
			wifi_wait = bridge.connections - 1
			wifi_status.text = _tr("Wi-Fi interrupted · press Reconnect", "Wi-Fi 연결 끊김 · 재연결을 누르세요")
			_notice(wifi_status.text, true)
		live.text = _tr("Waiting for app", "앱 연결 대기")
	elif bridge.failed == bridge.body.sha256_text():
		live.text = _tr("Edit rejected", "변경 거부됨")
		details.text = _tr("Check scene paths and script signatures.", "씬 경로와 스크립트 함수를 확인하세요.")
		color = Color("ffc285")
	elif bridge.confirmed == bridge.body.sha256_text():
		live.text = _tr("Live · ADB", "ADB 연결됨") if wifi.is_empty() else _tr("Live · Wi-Fi", "Wi-Fi 연결됨")
		if wifi_wait >= 0 and bridge.connections > wifi_wait:
			wifi_wait = -1
			wifi_status.text = _tr("Wi-Fi sync confirmed. You can unplug USB.", "무선 동기화 확인 완료 · USB를 빼도 됩니다.")
			_notice(wifi_status.text)
		color = Color("92f5db")
		if bridge.applied_ms >= 0:
			details.text += "  ·  %d ms" % bridge.applied_ms
	else:
		live.text = _tr("Syncing…", "적용 중…")
	if live.get_theme_color("font_color") != color:
		live.add_theme_color_override("font_color", color)
		emblem.queue_redraw()

func _exit_tree() -> void:
	if worker.is_started():
		worker.wait_to_finish()
	_base().remove_meta(&"_quest_live_bridge_v2")
	bridge.server.stop()
	remove_export_plugin(exporter)
	remove_control_from_container(CONTAINER_TOOLBAR, bar)
	bar.queue_free()
	remove_dock(dock)
	dock.queue_free()
