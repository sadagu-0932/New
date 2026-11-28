class_name Chest
extends StaticBody2D
## 상자 (맵 글자 '$'): 가까이서 E 를 누르면 열려 안에 든 것이 인벤토리에 들어간다.
## 무엇이 들었는지는 열기 전에는 보이지 않는다 (사용자 결정). 연 상자는 열린 채로 남고 다시 열 수 없다
## (opened_flag 를 스토리 진행도에 기록 → 저장·불러오기 뒤에도 열린 채).
## 든 것은 지역 데이터 pickups 의 글: "아이템 id" 또는 "id*개수" 를 쉼표로 (예: "bp_rapid_gun,heal_vial*2")

var contents: String = ""
var opened_flag: String = ""
var _sprite: AnimatedSprite2D
var _prompt: Label
var _opened: bool = false


func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(12, 8)
	shape.shape = rect
	shape.position = Vector2(0, 2)
	add_child(shape)
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = DB.theme.load_sheet("story_props")
	add_child(_sprite)
	GroundShadow.attach(self, _sprite)
	_prompt = UiText.make_label()
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.position = Vector2(-40, -22)
	_prompt.size = Vector2(80, 12)
	_prompt.z_index = 50
	_prompt.visible = false
	add_child(_prompt)
	TextBacking.attach(_prompt)
	_opened = not opened_flag.is_empty() and Story.has_flag(opened_flag)
	_sprite.play(&"chest_open" if _opened else &"chest")


## 든 것: [[아이템 id, 개수], …]
static func parse(text: String) -> Array:
	var out: Array = []
	for part in text.split(",", false):
		var p := part.strip_edges()
		if p.is_empty():
			continue
		var n := 1
		if p.contains("*"):
			n = maxi(int(p.get_slice("*", 1)), 1)
			p = p.get_slice("*", 0).strip_edges()
		if DB.item(p) != null:
			out.append([p, n])
		else:
			push_warning("상자에 모르는 아이템: %s" % p)
	return out


func is_opened() -> bool:
	return _opened


func _physics_process(_delta: float) -> void:
	if _opened:
		return
	var player := get_tree().get_first_node_in_group(Player.GROUP) as Player
	var near := player != null and not player.is_dead() and not player.cutscene_lock \
		and player.global_position.distance_to(global_position) <= DB.story.talk_radius
	if near != _prompt.visible:
		var key: String = str(DB.touch.text_map.get("E", "[사용]")) if TouchControls.is_enabled() else Settings.key_name(&"interact")
		_prompt.text = DB.story.text_open_chest % key
		_prompt.visible = near
	if near and PlayerInput.current.is_pressed(InputFrame.INTERACT):
		open()


## 연다: 든 것을 인벤토리에 넣고 열린 그림으로 (다시 열 수 없다)
func open() -> void:
	if _opened:
		return
	_opened = true
	_prompt.visible = false
	_sprite.play(&"chest_open")
	if not opened_flag.is_empty():
		Story.set_flag(opened_flag)
	Effect.spawn(&"perfect", global_position + Vector2(0, -4), 0.0, 1.2)
	Audio.play("chest_open")
	for entry: Array in parse(contents):
		Story.inventory.add(String(entry[0]), int(entry[1]))
		Events.item_picked.emit(String(entry[0]))
		Events.item_gained.emit(String(entry[0]), int(entry[1]))
