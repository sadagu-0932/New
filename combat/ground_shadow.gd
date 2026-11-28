class_name GroundShadow
extends Node2D
## 캐릭터 발밑의 반투명 그림자 (화면 표시 전용). 배경이 복잡해도 주인공·적·주민이 땅에서 떠 보이게 한다.
## 캐릭터 노드의 맨 앞 자식으로 붙어 그림(스프라이트)보다 먼저 그려진다. 진하기는 data/feel.tres 의 char_shadow_alpha

## 그림자 그림 (nature 시트의 이름)
var shadow_name: String = "shadow_char"

static var _texture: Texture2D
static var _sprites: Dictionary = {}


## owner 의 발밑(sprite 그림의 아래 끝)에 그림자를 붙인다. big = 큰 몸(골렘). sprite 가 없으면 16px 그림 기준
static func attach(owner: Node2D, sprite: AnimatedSprite2D, big: bool = false) -> GroundShadow:
	var shadow := GroundShadow.new()
	shadow.name = "GroundShadow"
	shadow.shadow_name = "shadow_big" if big else "shadow_char"
	var height := 16.0
	var offset_y := 0.0
	if sprite != null and sprite.sprite_frames != null:
		var tex := sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
		if tex != null:
			height = float(tex.get_height())
		offset_y = sprite.offset.y + sprite.position.y
	# 그림이 없으면 16px 그림이 가운데에 있다고 본다
	shadow.position = Vector2(0, roundf(height * 0.5 + offset_y - 1.0))
	owner.add_child(shadow)
	owner.move_child(shadow, 0)
	return shadow


func _ready() -> void:
	if _texture == null:
		_texture = DB.theme.load_texture("nature")
		var meta := DB.theme.load_json("nature")
		_sprites = meta.get("sprites", {})


func _draw() -> void:
	var s: Array = _sprites.get(shadow_name, [])
	if _texture == null or s.is_empty():
		return
	var src := Rect2(s[0], s[1], s[2], s[3])
	var anchor := Vector2(s[4], s[5])
	draw_texture_rect_region(_texture, Rect2(-anchor, src.size), src, Color(1, 1, 1, DB.feel.char_shadow_alpha))
