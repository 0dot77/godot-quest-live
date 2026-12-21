@tool
extends EditorPlugin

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
	dock.layout_key = "QuestLive"
	dock.default_slot = EditorDock.DOCK_SLOT_RIGHT_BL
	box = VBoxContainer.new()
	dock.add_child(box)
	add_dock(dock)
	bar = HBoxContainer.new()
	add_control_to_container(CONTAINER_TOOLBAR, bar)
	_button(bar, "VR Preview", _preview)
	_button(bar, "MR Device", _device.bind(true))
	_label("USB Direct · OpenXR")
	_label(VR.status().message)
	box.add_child(HSeparator.new())
	path = _field("adb", "ADB 실행 파일 · 비우면 자동 탐색", "")
	serial = _field("serial", "Quest 시리얼 · 여러 기기 연결 시", "")
	package_id = _field("package", "Android 패키지 ID", "org.godotengine.questlive")
	_button(box, "최초 APK 설치 및 실행", _install)
	_button(box, "앱 유지 · USB 재연결", _device.bind(false, true))
	_button(box, "ADB 연결 확인", _device.bind(false))
	status = _label("MR Device는 설치된 앱을 재시작합니다.")
	live = _label("")
	_label("네이티브 플러그인·권한 변경 시 APK 재빌드 필요")
	if bridge.start(exporter.key) != OK:
		live.text = "6088 포트 사용 중 · 동기화 중지"

func _button(parent: Control, title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)

func _label(value: String) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = value
	box.add_child(label)
	return label

func _field(id: String, title: String, initial: String) -> LineEdit:
	_label(title)
	var field := LineEdit.new()
	field.text = settings.get_project_metadata("quest_live", id, initial)
	field.text_changed.connect(func(value): settings.set_project_metadata("quest_live", id, value))
	box.add_child(field)
	return field

func _preview() -> void:
	var result := VR.status()
	if result.ok:
		EditorInterface.play_main_scene()
	else:
		dock.make_visible()
		status.text = result.message

func _install() -> void:
	if package_id.text.strip_edges() != "org.godotengine.questlive":
		status.text = "샘플 APK 패키지 ID를 확인하세요."
		return
	var apk := ProjectSettings.globalize_path("res://build/quest.apk")
	var zip := ZIPReader.new()
	if zip.open(apk) != OK:
		status.text = "build/quest.apk 디버그 빌드가 필요합니다."
		return
	var matches := zip.read_file("assets/quest_live.key") == exporter.key and zip.read_file("assets/quest_live.client") == FileAccess.get_file_as_bytes(exporter.CLIENT)
	zip.close()
	if not matches:
		status.text = "키 또는 수신기가 변경되었습니다. APK를 다시 빌드하세요."
		return
	_device(true, false, apk)

func _device(launch: bool, reconnect: bool = false, apk: String = "") -> void:
	dock.make_visible()
	if worker.is_started():
		return
	status.text = "ADB 확인 중…"
	if worker.start(ADB.run.bind(path.text, serial.text, package_id.text, launch, reconnect, apk)) != OK:
		status.text = "ADB 작업 시작 실패"

func _process(delta: float) -> void:
	if worker.is_started() and not worker.is_alive():
		var result: Dictionary = worker.wait_to_finish()
		status.text = result.message
	bridge.poll()
	elapsed += delta
	if elapsed >= 0.15 and bridge.server.is_listening():
		elapsed = 0.0
		bridge.snapshot(EditorInterface.get_edited_scene_root())
		if bridge.last_served and Time.get_ticks_msec() - bridge.last_served < 2000:
			if bridge.confirmed == bridge.body.sha256_text():
				live.text = "USB · 적용 확인"
			elif bridge.failed == bridge.body.sha256_text():
				live.text = "코드 적용 실패 · 기존 동작 유지"
			else:
				live.text = "USB · 적용 대기"
		else:
			live.text = "샘플 열기 필요" if bridge.body.is_empty() else "USB · 앱 연결 대기"

func _exit_tree() -> void:
	if worker.is_started():
		worker.wait_to_finish()
	bridge.server.stop()
	remove_export_plugin(exporter)
	remove_control_from_container(CONTAINER_TOOLBAR, bar)
	bar.queue_free()
	remove_dock(dock)
	dock.queue_free()
