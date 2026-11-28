class_name Furniture
extends StaticBody2D
## 집 안 가구 (맵 글자 → data/furniture.tres). 그림은 furniture 시트, 막는 네모는 data 의 block (크기 0 이면 지나갈 수 있다).
## 그림 놓는 자리는 시트의 기준점 (= 그 칸 왼쪽 위에서 그림 왼쪽 위까지의 반대), tools/building_art.py 가 정한다.

static var _texture: Texture2D
static var _sprites: Dictionary = {}

var kind: String = ""


func setup_from_map(ch: String, _cell: Vector2i) -> void:
	kind = ch


func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	if _texture == null:
		_texture = DB.theme.load_texture("furniture")
		_sprites = DB.theme.load_json("furniture").get("sprites", {})
	var def: Dictionary = DB.furniture.kinds.get(kind, {})
	var s: Array = _sprites.get(String(def.get("sprite", "")), [])
	var cell_tl := -Vector2.ONE * LevelMap.TILE_SIZE * 0.5
	if not s.is_empty():
		var atlas := AtlasTexture.new()
		atlas.atlas = _texture
		atlas.region = Rect2(s[0], s[1], s[2], s[3])
		var sprite := Sprite2D.new()
		sprite.texture = atlas
		sprite.centered = false
		sprite.position = cell_tl - Vector2(s[4], s[5])
		add_child(sprite)
	var block: Rect2 = def.get("block", Rect2())
	if block.size.x > 0.0 and block.size.y > 0.0:
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = block.size
		shape.shape = rect
		shape.position = cell_tl + block.position + block.size * 0.5
		add_child(shape)


## 지나갈 수 없는 가구인지 (깔개·의자처럼 막는 네모가 없으면 밟고 지나간다)
func blocks() -> bool:
	var block: Rect2 = DB.furniture.kinds.get(kind, {}).get("block", Rect2())
	return block.size.x > 0.0 and block.size.y > 0.0
