class_name ObjectiveTracker
extends CanvasLayer
## 지금 해야 할 일 (스토리판): 화면 왼쪽 위(체력 아래)에 목표 한 줄 + 그 자리를 가리키는 표시.
##  - 목표 자리가 화면 밖이면 화면 가장자리에 그쪽을 가리키는 화살표
##  - 화면 안이면 그 위에서 통통 튀는 아래 화살표 (사다리·골렘·떨어진 자료 등)
## 목표 목록·글은 data/story.tres 의 objectives (ObjectiveData). 목록 순서대로 진행하고, 뒤쪽 목표가 이미 끝났으면
## 앞쪽도 끝난 것으로 본다 (나무를 베며 길을 건너뛰어도 목표가 뒤처지지 않게).
## 끝 조건이 깃발이 아닌 목표는 그 자리에 닿으면 끝 ("obj:<id>" 깃발을 남겨 저장된다).
## 건물 안(바깥과 따로 떨어진 공간)에서 목표가 바깥에 있으면 그 건물에서 나가는 곳(지역의 "exit" 지점)을 가리킨다.

const COLOR := Color(0.97, 0.78, 0.35)
const MARGIN := Vector2(4, 15)

var _label: Label
var _canvas: Control
var _time: float = 0.0
## 지금 보이는 목표 (없으면 null)
var _current: ObjectiveData
## 지금 목표 자리 (세상 좌표, 없으면 null)
var _target: Variant = null
static var _arrow: Texture2D
static var _marker: Texture2D


func _ready() -> void:
	layer = 81
	_label = UiText.make_label()
	_label.position = MARGIN
	_label.size = Vector2(220, 12)
	add_child(_label)
	TextBacking.attach(_label)
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_markers)
	add_child(_canvas)
	if _arrow == null:
		_arrow = _make_arrow()
		_marker = _make_marker()


## 지금 목표 글 (없으면 "")
func current_text() -> String:
	return _label.text


## 지금 목표 (없으면 null)
func current() -> ObjectiveData:
	return _current


static func is_done(o: ObjectiveData) -> bool:
	if not o.done_flag.is_empty():
		return Story.has_flag(o.done_flag)
	return Story.has_flag("obj:%s" % o.id)


## 목록에서 지금 할 일: 마지막으로 끝난 목표 뒤에서, 조건이 맞는 첫 목표
static func pick(list: Array[ObjectiveData]) -> ObjectiveData:
	var last_done := -1
	for i in list.size():
		if is_done(list[i]):
			last_done = i
	for i in range(last_done + 1, list.size()):
		var o := list[i]
		if o.requires_flag.is_empty() or Story.has_flag(o.requires_flag):
			return o
	return null


func _level() -> Level:
	var player := get_tree().get_first_node_in_group(Player.GROUP) as Player
	if player == null or not player.is_inside_tree():
		return null
	return player.get_parent() as Level


## 목표 자리 (세상 좌표). 지금 맵에 없으면 null
static func target_position(level: Level, target: String) -> Variant:
	if level == null or target.is_empty():
		return null
	var kind := target.get_slice(":", 0)
	var arg := target.get_slice(":", 1)
	match kind:
		"landmark":
			if level.area == null:
				return null
			var cell := level.area.landmark(arg)
			return LevelMap.cell_center(cell) if cell.x >= 0 else null
		"prop":
			for node in level.props.get_children():
				if arg == "ladder" and node is Ladder and (node as Ladder).usable:
					return (node as Node2D).global_position
				if arg == "golem" and node is Golem and not (node as Golem).dead:
					return (node as Node2D).global_position
				if arg == "mutant" and node is Mutant and not (node as Mutant).dead:
					return (node as Node2D).global_position
		"npc":
			for node in level.props.get_children():
				if node is Npc and (node as Npc).data != null and (node as Npc).data.id == arg:
					return (node as Node2D).global_position
		"item":
			for node in level.props.get_children():
				if node is ItemPickup and (node as ItemPickup).item_id == arg and not node.is_queued_for_deletion():
					return (node as Node2D).global_position
			for node in level.effects.get_children():
				if node is ItemPickup and (node as ItemPickup).item_id == arg and not node.is_queued_for_deletion():
					return (node as Node2D).global_position
	return null


func _process(delta: float) -> void:
	_time += delta
	var level := _level()
	var list := DB.story.objectives
	# 닿으면 끝나는 목표: 지금 목표가 아니어도 그 자리에 가면 끝 (건너뛰기)
	if level != null:
		var player := level.player
		for o in list:
			if not o.done_flag.is_empty() or is_done(o) or not (o.requires_flag.is_empty() or Story.has_flag(o.requires_flag)):
				continue
			var at: Variant = target_position(level, o.target)
			if at != null and player.global_position.distance_to(at as Vector2) <= DB.story.objective_reach_px:
				Story.set_flag("obj:%s" % o.id)
	_current = pick(list) if level != null else null
	_target = target_position(level, _current.target) if _current != null else null
	# 건물 안인데 목표가 바깥에 있으면 나가는 곳을 가리킨다 (안과 밖은 따로 떨어진 공간)
	if _current != null and _target == null and not _current.target.is_empty() and level.area != null and level.area.interior:
		_target = target_position(level, "landmark:exit")
	var text := ""
	if _current != null:
		text = DB.story.objective_prefix + UiText.for_device(_current.text)
	elif level != null and level.director != null and level.tutorial != null and level.tutorial.pass_in_corner:
		# 프롤로그: 목표가 없는 동안은 지금 구역의 통과 조건 (하단 안내 대신 여기에)
		var cond := level.director.pass_text(level.director.section)
		if not cond.is_empty():
			text = DB.story.objective_prefix + UiText.for_device(cond)
	if _label.text != text:
		_label.text = text
	# 보스 체력 바가 떠 있는 동안은 목표 줄을 숨긴다 (겹치고, 그때 할 일은 보스가 분명하다)
	_label.visible = not text.is_empty() and not _boss_bar_showing()
	_canvas.queue_redraw()


func _boss_bar_showing() -> bool:
	for node in get_parent().get_children():
		if node is BossBar and (node as BossBar).is_showing():
			return true
	return false


func _draw_markers() -> void:
	if _target == null:
		return
	var vp := get_viewport()
	var screen_pos: Vector2 = vp.get_canvas_transform() * (_target as Vector2)
	var view := Rect2(Vector2.ZERO, _canvas.size)
	var margin := DB.story.objective_edge_margin
	var inner := view.grow(-margin)
	if inner.has_point(screen_pos):
		# 화면 안: 목표 위에서 통통 튀는 아래 화살표
		var period := maxf(DB.story.objective_marker_period, 0.05)
		var bob := roundf(sin(_time * TAU / period) * DB.story.objective_marker_bob)
		var at := screen_pos + Vector2(0, -DB.story.objective_marker_height + bob)
		var k := float(maxi(DB.story.objective_arrow_scale, 1))
		var half := Vector2(_marker.get_width(), _marker.get_height()) * 0.5
		var flip := 1.0
		if at.y - half.y * k < margin:
			# 목표가 화면 위쪽 끝에 붙어 있으면 표시가 화면 밖으로 나가므로, 목표 아래에서 위를 가리킨다
			at = screen_pos + Vector2(0, DB.story.objective_marker_height * 0.6 - bob)
			flip = -1.0
		# 정수 배율로 키운다 (도트 그대로 또렷하게)
		_canvas.draw_set_transform(at.round(), 0.0, Vector2(k, k * flip))
		_canvas.draw_texture(_marker, -half, COLOR)
		_canvas.draw_set_transform(Vector2.ZERO)
		return
	# 화면 밖: 화면 가운데에서 목표 쪽으로 그은 선이 가장자리(여백 안쪽)와 만나는 곳에 화살표
	var center := view.get_center()
	var dir := (screen_pos - center).normalized()
	if dir == Vector2.ZERO:
		return
	var tx := INF if is_zero_approx(dir.x) else ((inner.end.x - center.x) if dir.x > 0.0 else (inner.position.x - center.x)) / dir.x
	var ty := INF if is_zero_approx(dir.y) else ((inner.end.y - center.y) if dir.y > 0.0 else (inner.position.y - center.y)) / dir.y
	var edge := center + dir * minf(tx, ty)
	var half := Vector2(_arrow.get_width(), _arrow.get_height()) * 0.5
	var k := float(maxi(DB.story.objective_arrow_scale, 1))
	_canvas.draw_set_transform(edge.round(), dir.angle(), Vector2(k, k))
	_canvas.draw_texture(_arrow, -half, COLOR)
	_canvas.draw_set_transform(Vector2.ZERO)


## 오른쪽을 가리키는 도트 화살표 (흰색 + 어두운 테두리, 색은 그릴 때 입힌다)
static func _make_arrow() -> Texture2D:
	var rows := [
		"....o....",
		"....oo...",
		"ooooxxo..",
		"oxxxxxxo.",
		"oxxxxxxxo",
		"oxxxxxxo.",
		"ooooxxo..",
		"....oo...",
		"....o....",
	]
	return _texture_from_rows(rows)


## 아래를 가리키는 도트 화살표
static func _make_marker() -> Texture2D:
	var rows := [
		"ooooooo",
		"oxxxxxo",
		".oxxxo.",
		"..oxo..",
		"...o...",
	]
	return _texture_from_rows(rows)


static func _texture_from_rows(rows: Array) -> Texture2D:
	var h := rows.size()
	var w := String(rows[0]).length()
	var image := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var row := String(rows[y])
		for x in w:
			match row[x]:
				"x":
					image.set_pixel(x, y, Color.WHITE)
				"o":
					# 테두리: 입히는 색과 곱해져도 어둡게 남도록 아주 어두운 색
					image.set_pixel(x, y, Color(0.08, 0.06, 0.1, 1))
	return ImageTexture.create_from_image(image)
