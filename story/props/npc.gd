class_name Npc
extends StaticBody2D
## NPC (맵 글자 'N'). 가까이 가면 위에 "E 대화" 가 뜨고, 상호작용 키로 말을 건다 → Events.dialogue_requested.

var data: NpcData
var _sprite: AnimatedSprite2D
var _prompt: Label
var _cooldown: int = 0


func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 5.0
	shape.shape = circle
	add_child(shape)
	_sprite = AnimatedSprite2D.new()
	# 주민 그림은 주인공과 같은 키(16×24, villagers). 없는 이름이면 예전 16×16 그림(story_props)
	var tall := DB.theme.load_sheet("villagers")
	if data != null and tall.has_animation(data.sprite):
		_sprite.sprite_frames = tall
		_sprite.play(data.sprite)
		# 아래 칸이 이 칸에 오도록 (발이 주인공 발과 같은 높이)
		_sprite.position = Vector2(0, -4)
	else:
		_sprite.sprite_frames = DB.theme.load_sheet("story_props")
		_sprite.play(data.sprite if data != null and _sprite.sprite_frames.has_animation(data.sprite) else &"npc_a")
	add_child(_sprite)
	GroundShadow.attach(self, _sprite)
	_prompt = UiText.make_label()
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.position = Vector2(-40, -28)
	_prompt.size = Vector2(80, 12)
	_prompt.z_index = 50
	_prompt.visible = false
	add_child(_prompt)
	TextBacking.attach(_prompt)
	Events.dialogue_finished.connect(func() -> void: _cooldown = DB.story.talk_cooldown_ticks)


## 지금 대사를 고른 진행도 깃발 ("" = 기본·alt 대사)
func current_stage() -> String:
	if data == null:
		return ""
	var stage := ""
	for flag: Variant in data.flag_lines:
		if Story.has_flag(str(flag)):
			stage = str(flag)
	return stage


## 지금 할 말
func current_lines() -> Array[String]:
	if data == null:
		return []
	var stage := current_stage()
	if not stage.is_empty():
		var out: Array[String] = []
		for line: Variant in data.flag_lines[stage]:
			out.append(str(line))
		return out
	if not data.alt_flag.is_empty() and Story.has_flag(data.alt_flag) and not data.alt_lines.is_empty():
		return data.alt_lines
	return data.lines


func _physics_process(_delta: float) -> void:
	if _cooldown > 0:
		_cooldown -= 1
	var player := get_tree().get_first_node_in_group(Player.GROUP) as Player
	var near := player != null and not player.is_dead() and not player.cutscene_lock \
		and player.global_position.distance_to(global_position) <= DB.story.talk_radius
	if near != _prompt.visible:
		var key: String = str(DB.touch.text_map.get("E", "[사용]")) if TouchControls.is_enabled() else "[%s]" % Settings.key_name(&"interact")
		_prompt.text = "%s %s" % [key, "상점" if data != null and data.shop else "대화"]
		_prompt.visible = near
	if near:
		_sprite.flip_h = player.global_position.x < global_position.x
		if _cooldown <= 0 and PlayerInput.current.is_pressed(InputFrame.INTERACT) and not player.is_stealthed():
			if data.shop:
				Events.shop_requested.emit(data)
			else:
				Events.dialogue_requested.emit(data.display_name, current_lines())
				Events.npc_talked.emit(data, current_stage())
