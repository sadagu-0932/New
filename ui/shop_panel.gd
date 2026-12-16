class_name ShopPanel
extends CanvasLayer
## 상점 화면 (스토리판, 사용자 요청): 상인(NpcData.shop)에게 말을 걸면 열린다. 열려 있는 동안 게임이 멈춘다.
##  - 왼쪽 "사기": 상점 목록(data/shop.tres 의 stock)을 은화로 산다
##  - 오른쪽 "팔기": 가진 것 중 팔 수 있는 것(ItemData.sell_price > 0 — 몬스터 수집품·나무토막·고철·마석 조각·소모품)을 은화로 판다
##  - ↑↓ 고르기 · ←→ 사기/팔기 · Enter·E·클릭 한 개 · Esc·Tab 닫기. 마우스를 올리면 고른다
## 돈은 은화 아이템(ShopData.currency)이라 저장 파일 구조는 그대로다.

const COL_X: Array[float] = [10.0, 164.0]
const COL_W := 146.0
const TOP_Y := 46.0
const ROW_H := 17.0
const COLOR_SELECTED := Color(0.97, 0.78, 0.35)
const COLOR_DIM := Color(1, 1, 1, 0.45)
const NOTICE_SECONDS := 1.6

## 지금 진행 중인 런 (StoryMain 이 넣어 준다)
var run: RunController
var is_open: bool = false
## 0 = 사기, 1 = 팔기
var column: int = 0
## 칸마다 고른 줄
var index: Array[int] = [0, 0]
var _scroll: Array[int] = [0, 0]
var _speaker: NpcData

var _root: Control
var _canvas: Control
var _title: Label
var _greeting: Label
var _money: Label
var _notice: Label
var _notice_left: float = 0.0
var _was_paused: bool = false
var _icons: SpriteFrames
var _font: Font


func is_showing() -> bool:
	return is_open


func _ready() -> void:
	layer = 94
	add_to_group(Crosshair.POINTER_GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_icons = DB.theme.load_sheet("items")
	_font = UiText.make_label().get_theme_font(&"font")
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.07, 0.97)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_title = UiText.make_label()
	_title.position = Vector2(10, 5)
	_title.size = Vector2(200, 12)
	_title.add_theme_color_override(&"font_color", COLOR_SELECTED)
	_root.add_child(_title)
	_money = UiText.make_label()
	# 가진 은화: 팔기 칸 제목 줄 오른쪽 (오른쪽 위 구석은 장소 이름 알림 자리)
	_money.position = Vector2(COL_X[1], TOP_Y - 14)
	_money.size = Vector2(COL_W, 12)
	_money.add_theme_color_override(&"font_color", COLOR_SELECTED)
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(_money)
	_greeting = UiText.make_label()
	_greeting.position = Vector2(10, 18)
	_greeting.size = Vector2(300, 12)
	_greeting.modulate.a = 0.75
	_root.add_child(_greeting)
	for i in 2:
		var cap := UiText.make_label(DB.story.shop.text_buy if i == 0 else DB.story.shop.text_sell)
		cap.position = Vector2(COL_X[i], TOP_Y - 14)
		cap.size = Vector2(COL_W, 12)
		cap.modulate.a = 0.6
		_root.add_child(cap)
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_rows)
	_root.add_child(_canvas)
	_notice = UiText.make_label()
	_notice.position = Vector2(0, 151)
	_notice.size = Vector2(320, 12)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.visible = false
	_root.add_child(_notice)
	var help := UiText.make_label(DB.story.shop.text_help)
	help.position = Vector2(0, 165)
	help.size = Vector2(320, 12)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.modulate.a = 0.7
	_root.add_child(help)
	_root.visible = false
	Events.shop_requested.connect(func(data: Resource) -> void: open(data as NpcData))
	Events.inventory_changed.connect(func() -> void:
		if is_open:
			_refresh())


func _player() -> Player:
	return run.level.player if run != null and run.level != null else null


func can_open() -> bool:
	var p := _player()
	return p != null and not run.paused and not p.is_dead() and not p.cutscene_lock and DB.story.shop != null


func open(speaker: NpcData = null) -> bool:
	if is_open or not can_open():
		return false
	is_open = true
	_speaker = speaker
	column = 0
	index = [0, 0]
	_scroll = [0, 0]
	_was_paused = get_tree().paused
	get_tree().paused = true
	_notice.visible = false
	_notice_left = 0.0
	_title.text = speaker.display_name if speaker != null and not speaker.display_name.is_empty() else DB.story.shop.text_title
	_greeting.text = speaker.lines[0] if speaker != null and not speaker.lines.is_empty() else ""
	_refresh()
	_root.visible = true
	Audio.play("ui_confirm")
	return true


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	get_tree().paused = _was_paused


## 가진 은화
static func money() -> int:
	return Story.inventory.count(DB.story.shop.currency)


## 사는 쪽 줄 (아이템 id)
static func buy_list() -> Array[String]:
	var out: Array[String] = []
	for id in DB.story.shop.stock:
		var item := DB.item(id)
		if item != null and item.buy_price > 0:
			out.append(id)
	return out


## 파는 쪽 줄: 가진 것 중 값이 있는 것 (장착한 것·은화 제외), 아이템 순서대로
static func sell_list() -> Array[String]:
	var out: Array[String] = []
	for id: String in Story.inventory.items:
		var item := DB.item(id)
		if item != null and item.sell_price > 0 and id != DB.story.shop.currency and Story.inventory.count(id) > 0:
			out.append(id)
	out.sort_custom(func(a: String, b: String) -> bool:
		var ia := DB.item(a)
		var ib := DB.item(b)
		return ia.category < ib.category if ia.category != ib.category else ia.order < ib.order)
	return out


func _list(col: int) -> Array[String]:
	return buy_list() if col == 0 else sell_list()


## 지금 고른 줄의 아이템 id ("" = 없음)
func selected_id() -> String:
	var list := _list(column)
	return list[index[column]] if index[column] < list.size() else ""


## 하나 사기. 샀으면 true
func buy(id: String) -> bool:
	var item := DB.item(id)
	if item == null or not buy_list().has(id):
		return false
	if money() < item.buy_price:
		_show_notice(DB.story.shop.text_no_money)
		Audio.play("ui_move")
		return false
	Story.inventory.remove(DB.story.shop.currency, item.buy_price)
	Story.inventory.add(id, 1)
	_show_notice(DB.story.shop.text_bought % item.display_name, true)
	Audio.play("chest_open")
	return true


## 하나 팔기. 팔았으면 true
func sell(id: String) -> bool:
	var item := DB.item(id)
	if item == null or item.sell_price <= 0 or not Story.inventory.has(id) or id == DB.story.shop.currency:
		_show_notice(DB.story.shop.text_nothing_to_sell)
		return false
	Story.inventory.remove(id, 1)
	Story.inventory.add(DB.story.shop.currency, item.sell_price)
	_show_notice(DB.story.shop.text_sold % item.display_name, true)
	Audio.play("ui_confirm")
	return true


## 고른 줄에 확정 (사기 칸이면 사고, 팔기 칸이면 판다)
func activate() -> void:
	var id := selected_id()
	if id.is_empty():
		if column == 1:
			_show_notice(DB.story.shop.text_nothing_to_sell)
		return
	if column == 0:
		buy(id)
	else:
		sell(id)


func _refresh() -> void:
	_money.text = DB.story.shop.text_money % money()
	for col in 2:
		var n := _list(col).size()
		index[col] = clampi(index[col], 0, maxi(n - 1, 0))
		var rows := maxi(DB.story.shop.rows, 1)
		if index[col] < _scroll[col]:
			_scroll[col] = index[col]
		elif index[col] >= _scroll[col] + rows:
			_scroll[col] = index[col] - rows + 1
		_scroll[col] = clampi(_scroll[col], 0, maxi(n - rows, 0))
	_canvas.queue_redraw()


func _row_rect(col: int, row: int) -> Rect2:
	return Rect2(COL_X[col], TOP_Y + row * ROW_H, COL_W, ROW_H - 1)


func _draw_rows() -> void:
	var rows := maxi(DB.story.shop.rows, 1)
	for col in 2:
		var list := _list(col)
		for r in rows:
			var i := _scroll[col] + r
			if i >= list.size():
				break
			var id := list[i]
			var item := DB.item(id)
			var rect := _row_rect(col, r)
			var on := col == column and i == index[col]
			_canvas.draw_rect(rect, Color(0.13, 0.11, 0.17))
			_canvas.draw_rect(rect, COLOR_SELECTED if on else Color(0.36, 0.32, 0.42), false, 1.0)
			if _icons.has_animation(item.icon):
				_canvas.draw_texture(_icons.get_frame_texture(item.icon, 0), rect.position + Vector2(0, 0))
			var name := item.display_name if col == 0 else "%s ×%d" % [item.display_name, Story.inventory.count(id)]
			var price := item.buy_price if col == 0 else item.sell_price
			var afford := col == 1 or money() >= price
			var color := Color.WHITE if afford else COLOR_DIM
			_canvas.draw_string(_font, rect.position + Vector2(19, 12), name, HORIZONTAL_ALIGNMENT_LEFT, COL_W - 50, UiText.SIZE_SMALL, color)
			_canvas.draw_string(_font, rect.position + Vector2(COL_W - 34, 12), "%d" % price, HORIZONTAL_ALIGNMENT_RIGHT, 30, UiText.SIZE_SMALL,
				COLOR_SELECTED if afford else COLOR_DIM)
		if list.is_empty() and col == 1:
			_canvas.draw_string(_font, Vector2(COL_X[col] + 2, TOP_Y + 12), DB.story.shop.text_nothing_to_sell, HORIZONTAL_ALIGNMENT_LEFT, COL_W, UiText.SIZE_SMALL, COLOR_DIM)
		# 더 있으면 아래 화살표
		if list.size() > _scroll[col] + rows:
			var at := Vector2(COL_X[col] + COL_W * 0.5, TOP_Y + rows * ROW_H + 1)
			_canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(-3, 0), at + Vector2(3, 0), at + Vector2(0, 3)]), COLOR_DIM)


func _process(delta: float) -> void:
	if _notice_left > 0.0:
		_notice_left -= delta
		_notice.visible = _notice_left > 0.0


func _show_notice(text: String, good: bool = false) -> void:
	_notice.add_theme_color_override(&"font_color", Color(0.55, 0.9, 0.5) if good else Color(0.95, 0.5, 0.45))
	_notice.text = text
	_notice.visible = true
	_notice_left = NOTICE_SECONDS


func current_notice() -> String:
	return _notice.text if _notice.visible else ""


func _move(dy: int, dx: int) -> void:
	if dx != 0:
		column = clampi(column + dx, 0, 1)
	if dy != 0:
		var n := _list(column).size()
		if n > 0:
			index[column] = clampi(index[column] + dy, 0, n - 1)
	Audio.play("ui_move")
	_refresh()


func _row_at(pos: Vector2) -> Vector2i:
	var rows := maxi(DB.story.shop.rows, 1)
	for col in 2:
		var n := _list(col).size()
		for r in rows:
			if _scroll[col] + r < n and _row_rect(col, r).has_point(pos):
				return Vector2i(col, _scroll[col] + r)
	return Vector2i(-1, -1)


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	var motion := event as InputEventMouseMotion
	var button := event as InputEventMouseButton
	if motion != null:
		var at := _row_at(_root.get_local_mouse_position())
		if at.x >= 0 and (at.x != column or at.y != index[at.x]):
			column = at.x
			index[column] = at.y
			_refresh()
	elif button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		var at := _row_at(_root.get_local_mouse_position())
		if at.x >= 0:
			column = at.x
			index[column] = at.y
			activate()
			_refresh()
		get_viewport().set_input_as_handled()
	elif button != null and button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
		_move(-1, 0)
	elif button != null and button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_move(1, 0)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open or event.is_echo():
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"skill_menu"):
		close()
	elif event.is_action_pressed(&"move_up") or event.is_action_pressed(&"ui_up"):
		_move(-1, 0)
	elif event.is_action_pressed(&"move_down") or event.is_action_pressed(&"ui_down"):
		_move(1, 0)
	elif event.is_action_pressed(&"move_left") or event.is_action_pressed(&"ui_left"):
		_move(0, -1)
	elif event.is_action_pressed(&"move_right") or event.is_action_pressed(&"ui_right"):
		_move(0, 1)
	elif event.is_action_pressed(&"menu_confirm") or event.is_action_pressed(&"interact"):
		activate()
	get_viewport().set_input_as_handled()
