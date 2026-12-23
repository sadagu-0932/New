class_name EliteMark
extends Node2D
## 정예(강해진) 적 표시 (스토리판 챕터 1, 사용자 요청: 기존 적이 강해졌다는 것을 약간의 변화로).
## 머리 위에 작은 붉은 마석 조각이 둥둥 떠서 숨쉬듯 빛나고, 몸 그림은 붉은 기가 살짝 돈다 (Enemy 가 modulate).
## 색·크기는 data/feel.tres 의 elite_*

var _time: float = 0.0
var _height: float = 0.0


func _init(height: float) -> void:
	_height = height
	z_index = 5
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func _process(delta: float) -> void:
	_time += delta
	position = Vector2(0, -_height + roundf(sin(_time * TAU / maxf(DB.feel.elite_mark_period, 0.1)) * 1.0))
	queue_redraw()


func _draw() -> void:
	var c := DB.feel.elite_mark_color
	var pulse := 0.6 + 0.4 * (0.5 + 0.5 * sin(_time * TAU / maxf(DB.feel.elite_mark_period, 0.1) * 2.0))
	# 마름모 마석 (도트: 가운데 세로 3칸 + 옆 1칸씩)
	var glow := c
	glow.a = 0.25 * pulse
	draw_rect(Rect2(-2, -3, 4, 6), glow)
	var core := c
	core.a = pulse
	draw_rect(Rect2(-0.5, -2.5, 1, 5), core)
	draw_rect(Rect2(-1.5, -0.5, 3, 1), core)
	draw_rect(Rect2(-0.5, -1.5, 1, 1), Color(1, 0.95, 0.9, pulse))
