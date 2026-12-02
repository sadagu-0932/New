class_name AreaExit
extends Node2D
## 지역 출입구 (맵 글자 'E'). 플레이어가 밟으면 Events.area_exit_entered. 그림은 없다 (맵의 길이 곧 출입구).
## 잠긴 출입구(required_flag)는 밟고 있는 동안 하단에 글을 보여준다.
## 건물 안(동물의 숲처럼 따로 떨어진 공간)의 출입구는 건물 문과 똑같이: 출입구 칸에 서면 "E 나가기"가 뜨고,
## E 를 누르거나 바깥 쪽으로 잠깐(door_push_ticks) 밀면 나간다. 바깥 쪽 가장자리는 막혀 있다 (검은 빈 곳으로 걸어 나가지 않게).
## 출입구로 바깥 빛이 방 안쪽으로 스며든다 (data/story.tres 의 exit_light_*).
## 바깥 쪽 = 이웃 칸 중 빈 곳(맵 밖·검은 빈 곳). 집은 아래, 연구소의 부서진 벽은 옆.

var data: AreaExitData
var _inside: bool = false
## 건물 안 출입구면 바깥 쪽 방향 (아니면 0 → 밟기만 해도 넘어가는 출입구)
var _out: Vector2i = Vector2i.ZERO
var _prompt: Label
## 바깥 쪽으로 밀고 있는 틱
var _push: int = 0


func _ready() -> void:
	var level := get_parent().get_parent() as Level if get_parent() != null else null
	if level == null or level.area == null or not level.area.interior:
		return
	var cell := Vector2i((position / LevelMap.TILE_SIZE).floor())
	for d: Vector2i in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]:
		if level.map.char_at(cell + d) == " ":
			_out = d
			_add_door_parts(d)
			var light := Node2D.new()
			light.name = "Light"
			var mat := CanvasItemMaterial.new()
			mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			light.material = mat
			# 그림은 바깥이 아래인 모양으로 그리고 돌린다 (90도 단위라 픽셀이 어긋나지 않는다)
			light.rotation = Vector2.DOWN.angle_to(Vector2(d))
			light.draw.connect(_draw_light.bind(light))
			add_child(light)
			break


## 출입구(바깥 쪽 가장자리)에서 방 안쪽으로 점점 옅어지며 조금씩 퍼지는 빛 (2px 띠마다 계단)
func _draw_light(light: Node2D) -> void:
	var col := DB.story.exit_light_color
	var length := DB.story.exit_light_length_px
	var half := LevelMap.TILE_SIZE * 0.5
	var k := 0.0
	while k < length:
		var t := k / length
		var w := roundf((LevelMap.TILE_SIZE - 2.0 + DB.story.exit_light_spread_px * t) * 0.5) * 2.0
		var c := col
		c.a = col.a * pow(1.0 - t, 1.6)
		light.draw_rect(Rect2(-w * 0.5, half - k - 2.0, w, 2.0), c)
		k += 2.0


## 건물 안 출입구: 바깥 쪽 가장자리를 막는 벽 + "E 나가기" 글
func _add_door_parts(d: Vector2i) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(LevelMap.TILE_SIZE, 4) if d.y != 0 else Vector2(4, LevelMap.TILE_SIZE)
	shape.shape = rect
	shape.position = Vector2(d) * (LevelMap.TILE_SIZE * 0.5 + 2.0)
	body.add_child(shape)
	add_child(body)
	_prompt = UiText.make_label()
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.position = Vector2(-40, -36)
	_prompt.size = Vector2(80, 12)
	_prompt.z_index = 50
	_prompt.visible = false
	add_child(_prompt)
	TextBacking.attach(_prompt)


func is_locked() -> bool:
	return data != null and not data.required_flag.is_empty() and not Story.has_flag(data.required_flag)


func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(Player.GROUP) as Player
	if data == null or player == null or player.is_dead() or player.cutscene_lock:
		if _prompt != null:
			_prompt.visible = false
		return
	var now := player.global_position.distance_to(global_position) <= LevelMap.TILE_SIZE * 0.75
	if _out != Vector2i.ZERO:
		_door_process(now)
		return
	if now == _inside:
		return
	_inside = now
	if not now:
		if is_locked():
			Events.hint_changed.emit("")
		return
	if is_locked():
		Events.hint_changed.emit(data.locked_text)
	else:
		Events.area_exit_entered.emit(data)


## 건물 안 출입구: 서 있으면 글, E 또는 바깥 쪽으로 밀기 → 나간다
func _door_process(near: bool) -> void:
	if near != _prompt.visible:
		var key: String = str(DB.touch.text_map.get("E", "[사용]")) if TouchControls.is_enabled() else Settings.key_name(&"interact")
		_prompt.text = DB.story.text_exit_door % key
		_prompt.visible = near
	if not near:
		_push = 0
		return
	var input := PlayerInput.current
	_push = _push + 1 if input.move.dot(Vector2(_out)) > 0.5 else 0
	if input.is_pressed(InputFrame.INTERACT) or _push >= DB.story.door_push_ticks:
		_push = 0
		_prompt.visible = false
		Events.area_exit_entered.emit(data)
