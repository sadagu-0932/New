class_name NameEntryPanel
extends CanvasLayer
## 이름 정하기: 게임을 처음 켤 때(이름이 아직 없으면) 타이틀 전에 뜬다. 지금은 고정하지 않고, 게임을 클리어하면 지워져 다시 정한다 (Settings.player_name, 사용자 요청).
## 글자를 치고 Enter(또는 [정하기 전 확인] 줄 클릭) → "「이름」(으)로 정할까요?" → 정하기 / 다시 쓰기.
## 쓸 수 있는 글자·길이·글은 data/story.tres 의 name_* · text_name_*.
## TODO(나중, 사용자 요청): 구글 계정 연동 때 이 이름을 계정에 묶는다

signal done()

const COLOR_SELECTED := Color(0.97, 0.78, 0.35)
const COLOR_ERROR := Color(1.0, 0.45, 0.45)

var is_open: bool = false
## 확인 질문 중인지 · 고른 답 (0 = 정하기, 1 = 다시 쓰기)
var confirming: bool = false
var choice: int = 0

var _root: Control
var _edit: LineEdit
var _error: Label
var _question: Label
var _answers: Array[Label] = []
var _pending: String = ""


func _ready() -> void:
	layer = 100
	add_to_group(Crosshair.POINTER_GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.03, 0.07, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	var title := UiText.make_label(DB.story.name_title, UiText.SIZE_LARGE)
	title.position = Vector2(0, 40)
	title.size = Vector2(320, 20)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(title)
	var hint := UiText.make_label(DB.story.name_hint)
	hint.position = Vector2(0, 64)
	hint.size = Vector2(320, 12)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.modulate.a = 0.7
	_root.add_child(hint)
	_edit = LineEdit.new()
	_edit.position = Vector2(100, 84)
	_edit.size = Vector2(120, 18)
	_edit.max_length = DB.story.name_max_chars
	_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit.add_theme_font_size_override(&"font_size", UiText.SIZE_SMALL)
	_edit.add_theme_stylebox_override(&"normal", _box(Color(0.12, 0.11, 0.16), Color(0.45, 0.42, 0.5)))
	_edit.add_theme_stylebox_override(&"focus", _box(Color(0.12, 0.11, 0.16), COLOR_SELECTED))
	_edit.text_submitted.connect(func(_t: String) -> void: submit())
	_root.add_child(_edit)
	_error = UiText.make_label()
	_error.position = Vector2(0, 106)
	_error.size = Vector2(320, 12)
	_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error.add_theme_color_override(&"font_color", COLOR_ERROR)
	_root.add_child(_error)
	_question = UiText.make_label()
	_question.position = Vector2(0, 80)
	_question.size = Vector2(320, 28)
	_question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_question)
	for i in 2:
		var a := UiText.make_label()
		a.position = Vector2(125.0 + (i * 2 - 1) * 40.0, 116)
		a.size = Vector2(70, 14)
		a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		a.mouse_filter = Control.MOUSE_FILTER_STOP
		a.gui_input.connect(_on_answer_input.bind(i))
		a.mouse_entered.connect(func() -> void:
			if confirming:
				choice = i
				_refresh())
		_root.add_child(a)
		_answers.append(a)
	_root.visible = false


static func _box(fill: Color, rim: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = rim
	b.set_border_width_all(1)
	b.content_margin_left = 3
	b.content_margin_right = 3
	return b


## 메뉴 화면으로 보이는지 (터치 조작이 게임 버튼 대신 메뉴 버튼을 띄우게)
func is_showing() -> bool:
	return is_open


func open() -> void:
	is_open = true
	confirming = false
	_root.visible = true
	_edit.text = ""
	_error.text = ""
	_refresh()
	_edit.grab_focus()


func close() -> void:
	is_open = false
	_root.visible = false
	_edit.release_focus()


## 쓸 수 있는 이름인지 (길이 · 글자)
static func is_valid(text: String) -> bool:
	var t := text.strip_edges()
	if t.is_empty() or t.length() > DB.story.name_max_chars:
		return false
	var re := RegEx.create_from_string("^[%s]+$" % DB.story.name_allowed)
	return re.search(t) != null


## 입력 칸의 글로 확인 질문을 띄운다 (못 쓰는 이름이면 안내만)
func submit() -> void:
	if not is_open or confirming:
		return
	var t := _edit.text.strip_edges()
	if not is_valid(t):
		_error.text = DB.story.text_name_invalid
		Audio.play("ui_move")
		return
	_pending = t
	confirming = true
	choice = 0
	_edit.release_focus()
	Audio.play("ui_confirm")
	_refresh()


## 확인 질문에 답한다 (0 = 정하기, 1 = 다시 쓰기)
func answer(i: int) -> void:
	if not confirming:
		return
	Audio.play("ui_confirm")
	if i == 0 and Settings.set_player_name(_pending):
		close()
		done.emit()
		return
	confirming = false
	_refresh()
	_edit.grab_focus()
	_edit.caret_column = _edit.text.length()


func _refresh() -> void:
	_edit.visible = not confirming
	_error.visible = not confirming
	_question.visible = confirming
	_question.text = DB.story.text_name_confirm % _pending if confirming else ""
	var texts := [DB.story.text_name_yes, DB.story.text_name_no]
	for i in _answers.size():
		_answers[i].visible = confirming
		_answers[i].text = ("> %s <" % texts[i]) if i == choice else texts[i]
		_answers[i].add_theme_color_override(&"font_color", COLOR_SELECTED if i == choice else Color.WHITE)


func _input(event: InputEvent) -> void:
	if not is_open or not confirming or event.is_echo() or event is InputEventMouse:
		return
	var handled := true
	if event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"move_left") \
			or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"move_right"):
		choice = 1 - choice
		Audio.play("ui_move")
		_refresh()
	elif event.is_action_pressed(&"menu_confirm") or event.is_action_pressed(&"ui_accept"):
		answer(choice)
	elif event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		answer(1)
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _on_answer_input(event: InputEvent, i: int) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
		answer(i)
