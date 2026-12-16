class_name DevResetPanel
extends CanvasLayer
## 개발자 전용 초기화 (사용자 요청): 타이틀 왼쪽 아래의 작은 "개발자" 단추 → 비밀번호 → 맞으면
## 모든 저장(수동·자동)과 설정(주인공 이름·소리·키·조작 방식)을 지우고 처음 켠 상태(이름 입력)로 돌아간다.
## 비밀번호는 글로 두지 않고 SHA-256 값만 data/story.tres 의 dev_reset_hash 에 둔다.
## Enter 확인 · Esc 닫기 · 틀리면 안내

signal reset_done()

const COLOR_SELECTED := Color(0.97, 0.78, 0.35)

var is_open: bool = false
var _root: Control
var _edit: LineEdit
var _message: Label


func is_showing() -> bool:
	return is_open


func _ready() -> void:
	layer = 101
	add_to_group(Crosshair.POINTER_GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.04, 0.92)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var title := UiText.make_label(DB.story.text_dev_title)
	title.position = Vector2(0, 50)
	title.size = Vector2(320, 12)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override(&"font_color", Color(0.95, 0.5, 0.45))
	_root.add_child(title)
	var hint := UiText.make_label(DB.story.text_dev_hint)
	hint.position = Vector2(0, 64)
	hint.size = Vector2(320, 12)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.modulate.a = 0.7
	_root.add_child(hint)
	_edit = LineEdit.new()
	_edit.position = Vector2(120, 82)
	_edit.size = Vector2(80, 18)
	_edit.max_length = 16
	_edit.secret = true
	_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit.add_theme_font_size_override(&"font_size", UiText.SIZE_SMALL)
	_edit.add_theme_stylebox_override(&"normal", _box(Color(0.12, 0.11, 0.16), Color(0.45, 0.42, 0.5)))
	_edit.add_theme_stylebox_override(&"focus", _box(Color(0.12, 0.11, 0.16), COLOR_SELECTED))
	_edit.text_submitted.connect(func(t: String) -> void: submit(t))
	_root.add_child(_edit)
	_message = UiText.make_label()
	_message.position = Vector2(0, 106)
	_message.size = Vector2(320, 12)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_color_override(&"font_color", Color(0.95, 0.5, 0.45))
	_root.add_child(_message)
	var help := UiText.make_label(DB.story.text_dev_help)
	help.position = Vector2(0, 124)
	help.size = Vector2(320, 12)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.modulate.a = 0.6
	_root.add_child(help)
	_root.visible = false


static func _box(bg: Color, rim: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = rim
	s.set_border_width_all(1)
	s.set_content_margin_all(2)
	return s


func open() -> void:
	is_open = true
	_root.visible = true
	_edit.text = ""
	_message.text = ""
	_edit.grab_focus()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_edit.release_focus()
	_root.visible = false


## 비밀번호가 맞는지 (SHA-256 비교)
static func check_password(text: String) -> bool:
	return not DB.story.dev_reset_hash.is_empty() and text.strip_edges().sha256_text() == DB.story.dev_reset_hash


## 확인: 맞으면 전부 지우고 처음 상태로 (true), 틀리면 안내 (false)
func submit(text: String) -> bool:
	if not check_password(text):
		_message.text = DB.story.text_dev_wrong
		_edit.text = ""
		Audio.play("ui_move")
		return false
	reset_all()
	close()
	reset_done.emit()
	return true


## 모든 저장과 설정을 지운다 (주인공 이름 포함 → 다음은 이름 입력부터)
static func reset_all() -> void:
	StorySave.clear_all()
	Story.reset()
	Settings.factory_reset()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed(&"pause"):
		close()
	get_viewport().set_input_as_handled()
