class_name Hud
extends CanvasLayer
## 화면 HUD: 왼쪽 위 체력 하트(스토리판은 체력 막대 + 숫자, 맞으면 줄어든 만큼 밝게 잠깐 남았다가 따라 준다), 왼쪽 아래 탄약 칸, 오른쪽 아래 스킬(쿨타임). (TODO(M7): 타이머·스플릿)
## 숫자 없이 아이콘만. 숨은 테크 관련 표시는 절대 넣지 않는다.

const MARGIN := Vector2(4, 4)
const PIP_SPACING := 5
const HEART_SPACING := 9

var _ammo_current: int = 0
var _ammo_max: int = 0
var _hp_current: int = 0
var _hp_max: int = 0
## 체력 막대 (스토리판): 줄어든 만큼 남는 밝은 막대의 체력 · 기다리는 시간 · 숫자 · 깜빡임 시각
var _trail_hp: float = 0.0
var _trail_wait: float = 0.0
var _hp_label: Label
var _time: float = 0.0
var _canvas: Control
var _ammo_full: Texture2D
var _ammo_empty: Texture2D
var _heart_full: Texture2D
var _heart_empty: Texture2D
var _skill_icons: SpriteFrames
var _player: Player
var _q_label: Label
## 스킬2(F) 키 이름 (스토리판에서 칸이 열린 뒤에만 보인다)
var _f_label: Label
## 스킬 아이콘 사이 간격 (키 이름 글자 자리 포함, px)
const SKILL_GAP := 12


func _ready() -> void:
	layer = 80
	var icons := DB.theme.load_sheet("ui_icons")
	_ammo_full = icons.get_frame_texture(&"ammo_full", 0)
	_ammo_empty = icons.get_frame_texture(&"ammo_empty", 0)
	_heart_full = icons.get_frame_texture(&"heart_full", 0)
	_heart_empty = icons.get_frame_texture(&"heart_empty", 0)
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_hud)
	add_child(_canvas)
	_skill_icons = DB.theme.load_sheet("skill_icons")
	_hp_label = UiText.make_label()
	_hp_label.visible = false
	add_child(_hp_label)
	# 터치 기기에서는 키 이름(Q)을 보여주지 않는다
	_q_label = UiText.make_label("" if TouchControls.is_enabled() else Settings.key_name(&"skill"))
	# 키 설정을 바꾸면 스킬 키 이름도 따라 바뀐다
	_f_label = UiText.make_label("" if TouchControls.is_enabled() else Settings.key_name(&"skill2"))
	add_child(_f_label)
	Settings.changed.connect(func() -> void:
		var touch := TouchControls.is_enabled()
		_q_label.text = "" if touch else Settings.key_name(&"skill")
		_f_label.text = "" if touch else Settings.key_name(&"skill2"))
	_q_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_q_label.position = Vector2(320 - MARGIN.x - 16 - 8, 180 - MARGIN.y - 12)
	add_child(_q_label)
	Events.ammo_changed.connect(_on_ammo_changed)
	Events.player_hp_changed.connect(_on_hp_changed)
	Events.player_spawned.connect(_read_player)
	_read_player(get_tree().get_first_node_in_group(Player.GROUP))


func _read_player(node: Node) -> void:
	var player := node as Player
	if player == null or player.ammo == null:
		return
	_player = player
	_on_ammo_changed(player.ammo.current, player.ammo.maximum)
	_on_hp_changed(player.health.current, player.health.maximum)


func _on_ammo_changed(current: int, maximum: int) -> void:
	_ammo_current = current
	_ammo_max = maximum
	_canvas.queue_redraw()


func _on_hp_changed(current: int, maximum: int) -> void:
	if current < _hp_current:
		_trail_wait = DB.feel.boss_bar_trail_delay
	else:
		_trail_hp = current
	_trail_hp = maxf(_trail_hp, current)
	_hp_current = current
	_hp_max = maximum
	_canvas.queue_redraw()


func _process(_delta: float) -> void:
	_time += _delta
	if _trail_wait > 0.0:
		_trail_wait -= _delta
	elif _trail_hp > _hp_current:
		_trail_hp = maxf(_hp_current, _trail_hp - DB.feel.boss_bar_trail_speed * _hp_max * _delta)
	# 스킬 쿨타임은 매 프레임 바뀌므로 다시 그린다
	_canvas.queue_redraw()


func _draw_hud() -> void:
	if Game.is_story_mode():
		_draw_hp_bar()
	else:
		_hp_label.visible = false
		for i in _hp_max:
			var heart := _heart_full if i < _hp_current else _heart_empty
			_canvas.draw_texture(heart, MARGIN + Vector2(i * HEART_SPACING, 0))
	var size := _canvas.get_viewport_rect().size
	var y := size.y - MARGIN.y - float(_ammo_full.get_height())
	for i in _ammo_max:
		var tex := _ammo_full if i < _ammo_current else _ammo_empty
		_canvas.draw_texture(tex, Vector2(MARGIN.x + i * PIP_SPACING, y))
	_draw_skill(size)


## 왼쪽 위 체력 막대 (스토리판): 하트 아이콘 + 막대(최대 체력만큼 길다) + "지금/최대" 숫자
func _draw_hp_bar() -> void:
	var s := DB.story
	if _hp_max <= 0:
		_hp_label.visible = false
		return
	_canvas.draw_texture(_heart_full, MARGIN)
	var origin := MARGIN + Vector2(float(_heart_full.get_width()) + 2.0, 1.0)
	var w := roundf(_hp_max * s.hp_bar_px_per_hp)
	var h := float(s.hp_bar_height)
	_canvas.draw_rect(Rect2(origin - Vector2.ONE, Vector2(w + 2, h + 2)), s.hp_bar_rim)
	_canvas.draw_rect(Rect2(origin, Vector2(w, h)), s.hp_bar_back)
	var ratio := float(_hp_current) / float(_hp_max)
	var trail := roundf(w * clampf(_trail_hp / float(_hp_max), 0.0, 1.0))
	var fill := roundf(w * ratio)
	if trail > fill:
		_canvas.draw_rect(Rect2(origin + Vector2(fill, 0), Vector2(trail - fill, h)), s.hp_bar_trail)
	var col := s.hp_bar_fill
	# 위험: 깜빡인다
	if ratio <= s.hp_bar_low_ratio and _hp_current > 0 and fmod(_time, 0.6) < 0.3:
		col = s.hp_bar_low
	if fill > 0.0:
		_canvas.draw_rect(Rect2(origin, Vector2(fill, h)), col)
		# 윗줄은 밝게 (입체감)
		_canvas.draw_rect(Rect2(origin, Vector2(fill, 1)), col.lightened(0.35))
	_hp_label.visible = true
	_hp_label.text = "%d/%d" % [_hp_current, _hp_max]
	_hp_label.position = origin + Vector2(w + 4, -3)


## 오른쪽 아래 스킬 아이콘. 쿨타임 중엔 위에서부터 어둡게 덮는다. 스킬2 는 그 왼쪽
func _draw_skill(size: Vector2) -> void:
	_q_label.visible = false
	_f_label.visible = false
	if not is_instance_valid(_player):
		return
	var pos := size - MARGIN - Vector2(16, 16)
	if _player.skill != null:
		_draw_skill_icon(_player.skill, pos, _q_label)
	if _player.skill2 != null:
		_draw_skill_icon(_player.skill2, pos - Vector2(16 + SKILL_GAP, 0), _f_label)


func _draw_skill_icon(skill: Skill, pos: Vector2, key_label: Label) -> void:
	_canvas.draw_texture(_skill_icons.get_frame_texture(skill.data.icon, 0), pos)
	var ratio := skill.ready_ratio()
	if ratio < 1.0:
		var h := roundf(16.0 * (1.0 - ratio))
		_canvas.draw_rect(Rect2(pos, Vector2(16, h)), Color(0, 0, 0, 0.65))
	key_label.visible = true
	key_label.position = pos + Vector2(-8, 4)
