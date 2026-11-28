class_name ItemPickup
extends Node2D
## 땅에 떨어진 획득물 (골렘이 떨어뜨린 자료, 쓰러진 적이 떨어뜨린 수집품). 닿으면 인벤토리에 들어간다.
## 맵에 놓아 둔 획득물('$')은 상자(Chest)로 바뀌었다.
## 한 번 주운 것은 다시 나오지 않는다 (taken_flag 를 스토리 진행도에 기록. 적의 수집품은 기록하지 않음).
## loot(적이 떨어뜨린 것)은 아이템 그림이 통통 튀어나오고, 가까이 가면 플레이어 쪽으로 끌려온다.

var item_id: String = ""
var count: int = 1
var taken_flag: String = ""
## 적이 떨어뜨린 수집품 (아이템 그림으로 보이고 끌려온다)
var loot: bool = false
var _sprite: AnimatedSprite2D
var _icon: Sprite2D
## 튀어나온 뒤 지난 시간 (초, 화면 표시용)
var _age: float = 0.0


func _ready() -> void:
	if not taken_flag.is_empty() and Story.has_flag(taken_flag):
		queue_free()
		return
	var item := DB.item(item_id)
	if loot and item != null:
		# 아이템 그림 그대로 (무엇을 떨어뜨렸는지 보이게)
		var sheet := DB.theme.load_sheet("items")
		if sheet.has_animation(item.icon):
			_icon = Sprite2D.new()
			_icon.texture = sheet.get_frame_texture(item.icon, 0)
			add_child(_icon)
			GroundShadow.attach(self, null)
			return
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = DB.theme.load_sheet("story_props")
	_sprite.play(&"pickup_doc" if item != null and item.category == ItemData.Category.DOCUMENT else &"pickup")
	add_child(_sprite)


func _process(delta: float) -> void:
	if _icon == null:
		return
	# 튀어나와 통통 뛰다가 가만히 떠 있다 (화면 표시 전용)
	_age += delta
	var hop := maxf(0.0, 1.0 - _age * 2.0)
	_icon.position.y = roundf(-absf(sin(_age * 9.0)) * 6.0 * hop - 1.0 - sin(_age * 3.0) * 1.0 * (1.0 - hop))


func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(Player.GROUP) as Player
	if player == null or player.is_dead() or is_queued_for_deletion():
		return
	var dist := player.global_position.distance_to(global_position)
	if loot and dist <= DB.story.loot_magnet_px:
		# 끌려온다
		global_position = global_position.move_toward(player.global_position,
			DB.story.loot_magnet_speed / float(Game.config.tick_rate))
		dist = player.global_position.distance_to(global_position)
	if dist > DB.story.pickup_radius:
		return
	if not taken_flag.is_empty():
		Story.set_flag(taken_flag)
	Story.inventory.add(item_id, count)
	Events.item_picked.emit(item_id)
	Events.item_gained.emit(item_id, count)
	queue_free()
