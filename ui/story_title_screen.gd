class_name StoryTitleScreen
extends CanvasLayer
## 스토리판 타이틀: 새 게임 / 이어하기 / 설정 / 종료.
## ↑↓(또는 W·S)로 고르고 Enter·Space·클릭으로 확정. 스피드런 기능(순위·어트랙트 모드)은 없다.

signal new_game_requested()
signal continue_requested()

enum Item { NEW_GAME, CONTINUE, SETTINGS, QUIT }

const ITEMS: Array[String] = ["새 게임", "이어하기", "설정", "종료"]
const ROW_HEIGHT := 16.0
const TOP := 76.0
const COLOR_SELECTED := Color(0.97, 0.78, 0.35)
const COLOR_DISABLED := Color(1, 1, 1, 0.3)

var selected: int = 0
## 이어할 저장이 있는지 (없으면 이어하기를 고를 수 없다). StoryMain 이 타이틀을 띄울 때 채운다
var can_continue: bool = false
## 설정 창 (소리 크기 다이얼 + 키 설정)
var settings_panel: SettingsPanel

var _root: Control
var _labels: Array[Label] = []
var _name: Label
## 새 버전 확인 (Windows exe 만) · 그 한 줄 · 지금 버전
var updater: UpdateChecker
## 개발자 전용 초기화 (왼쪽 아래 작은 단추 → 비밀번호)
var dev_panel: DevResetPanel
var _dev_button: Label
var _update_label: Label
var _version: Label


func _ready() -> void:
	layer = 99
	add_to_group(Crosshair.POINTER_GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.03, 0.07, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	var title := UiText.make_label(ProjectSettings.get_setting("application/config/name", ""), UiText.SIZE_LARGE)
	title.position = Vector2(0, 24)
	title.size = Vector2(320, 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(title)
	var sub := UiText.make_label(DB.story.title_subtitle)
	sub.position = Vector2(0, 50)
	sub.size = Vector2(320, 12)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.modulate.a = 0.7
	_root.add_child(sub)
	# 정한 주인공 이름 (아래쪽)
	_name = UiText.make_label()
	_name.position = Vector2(0, 150)
	_name.size = Vector2(320, 12)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.modulate = Color(0.97, 0.78, 0.35, 0.85)
	_root.add_child(_name)
	for i in ITEMS.size():
		var label := UiText.make_label(ITEMS[i])
		label.position = Vector2(110, TOP + i * ROW_HEIGHT)
		label.size = Vector2(100, ROW_HEIGHT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		label.gui_input.connect(_on_item_input.bind(i))
		label.mouse_entered.connect(_select.bind(i))
		_root.add_child(label)
		_labels.append(label)
	# 업데이트 한 줄 (새 버전이 있을 때만 보인다, 누르면 받는다) + 오른쪽 아래 지금 버전
	_update_label = UiText.make_label()
	_update_label.position = Vector2(0, 138)
	_update_label.size = Vector2(320, 12)
	_update_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_update_label.add_theme_color_override(&"font_color", Color(0.55, 0.9, 0.5))
	_update_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_update_label.gui_input.connect(_on_update_input)
	_update_label.visible = false
	_root.add_child(_update_label)
	_version = UiText.make_label(DB.story.text_version % UpdateChecker.current_version())
	_version.position = Vector2(220, 166)
	_version.size = Vector2(96, 12)
	_version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_version.modulate.a = 0.5
	_root.add_child(_version)
	_dev_button = UiText.make_label(DB.story.text_dev_button)
	_dev_button.position = Vector2(4, 166)
	_dev_button.size = Vector2(40, 12)
	_dev_button.modulate.a = 0.3
	_dev_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_dev_button.gui_input.connect(func(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and not settings_panel.is_open:
			dev_panel.open())
	_root.add_child(_dev_button)
	dev_panel = DevResetPanel.new()
	dev_panel.reset_done.connect(func() -> void:
		Events.toast.emit(DB.story.text_dev_done)
		Events.return_to_title.emit())
	add_child(dev_panel)
	updater = UpdateChecker.new()
	updater.changed.connect(_refresh_update)
	add_child(updater)
	# 타이틀(99) 위에 뜬다
	settings_panel = SettingsPanel.new(layer)
	add_child(settings_panel)
	_refresh()


func set_visible_screen(value: bool) -> void:
	_root.visible = value
	if value:
		_name.text = DB.story.title_name_text % Settings.player_name if not Settings.player_name.is_empty() else ""
		selected = Item.CONTINUE if can_continue else Item.NEW_GAME
		_refresh()
	else:
		settings_panel.close()
		dev_panel.close()


func _refresh_update() -> void:
	var text := updater.status_text()
	_update_label.text = text
	_update_label.visible = not text.is_empty()


func _on_update_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and not settings_panel.is_open:
		_start_update()


func _start_update() -> void:
	if updater.state == UpdateChecker.State.AVAILABLE:
		Audio.play("ui_confirm")
		updater.download()


func is_showing() -> bool:
	return _root.visible


func _is_enabled(i: int) -> bool:
	return i != Item.CONTINUE or can_continue


func _select(i: int) -> void:
	if not _root.visible or settings_panel.is_open or dev_panel.is_open or not _is_enabled(i) or i == selected:
		return
	selected = i
	Audio.play("ui_move")
	_refresh()


## 고를 수 없는 항목은 건너뛰며 위아래로 옮긴다
func _move(step: int) -> void:
	var i := selected
	for _n in ITEMS.size():
		i = posmod(i + step, ITEMS.size())
		if _is_enabled(i):
			break
	_select(i)


func _refresh() -> void:
	for i in _labels.size():
		var color := Color.WHITE
		if not _is_enabled(i):
			color = COLOR_DISABLED
		elif i == selected:
			color = COLOR_SELECTED
		_labels[i].add_theme_color_override(&"font_color", color)
		_labels[i].text = ("> %s <" % ITEMS[i]) if i == selected else ITEMS[i]


func activate(i: int) -> void:
	if not _is_enabled(i):
		return
	Audio.play("ui_confirm")
	match i:
		Item.NEW_GAME:
			new_game_requested.emit()
		Item.CONTINUE:
			continue_requested.emit()
		Item.SETTINGS:
			settings_panel.open()
		Item.QUIT:
			get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if not _root.visible or settings_panel.is_open or dev_panel.is_open or event.is_echo():
		return
	var handled := true
	if event.is_action_pressed(&"move_up") or event.is_action_pressed(&"ui_up"):
		_move(-1)
	elif event.is_action_pressed(&"move_down") or event.is_action_pressed(&"ui_down"):
		_move(1)
	elif event.is_action_pressed(&"update_game"):
		_start_update()
	elif event.is_action_released(&"menu_confirm") or event.is_action_released(&"dodge"):
		# 뗄 때 확정 → 확정 키가 곧바로 게임 입력(회피)으로 이어지지 않게
		activate(selected)
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _on_item_input(event: InputEvent, i: int) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or settings_panel.is_open:
		return
	# 누를 때 고르고, 뗄 때 확정 (누른 채로 시작해 사격으로 이어지지 않게)
	if mb.pressed:
		_select(i)
	else:
		activate(i)
