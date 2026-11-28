class_name MeleeRing
extends Node2D
## 근접(패링) 판정 범위 표시 (화면 표시 전용): 휘두르는 동안 실제 판정 원의 테두리를 도트 고리로 그린다
## → 어디까지 닿는지(탄을 튕겨낼 수 있는지) 눈으로 보인다. 휘두르기가 끝나 가면 흐려진다.
## 색은 data/feel.tres 의 melee_ring_*

var melee: MeleeAttack
## 반지름(px) → 도트 고리 그림
static var _cache: Dictionary = {}


func _init(owner_melee: MeleeAttack) -> void:
	melee = owner_melee
	name = "MeleeRing"
	z_index = 3


## 반지름 r 의 1px 도트 고리 그림 (창 해상도로 그려도 계단 모양 도트가 유지되게 그림으로 만든다)
static func ring_texture(r: int) -> Texture2D:
	if _cache.has(r):
		return _cache[r]
	var size := r * 2 + 3
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := float(size) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - c, y + 0.5 - c).length()
			if absf(d - float(r)) < 0.55:
				image.set_pixel(x, y, Color.WHITE)
	var tex := ImageTexture.create_from_image(image)
	_cache[r] = tex
	return tex


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if melee == null or not melee.is_active() or melee.data == null:
		return
	var r := roundi(melee.data.radius)
	var tex := ring_texture(r)
	var t := float(melee.elapsed_ticks()) / float(maxi(melee.data.active_ticks, 1))
	var color: Color = DB.feel.melee_ring_color
	color.a *= clampf(1.0 - t * 0.6, 0.0, 1.0)
	var half := Vector2(tex.get_width(), tex.get_height()) * 0.5
	draw_texture(tex, (-half).round(), color)
