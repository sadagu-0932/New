class_name DodgeMeter
extends Node2D
## 회피 쿨타임 막대 (화면 표시 전용): 회피한 뒤 다시 쓸 수 있을 때까지 발밑에 작은 막대가 차오르고,
## 다 차면 잠깐 반짝이고 사라진다 (감에만 맡기지 않고 다시 피할 수 있는 때를 보여 준다).
## 크기·색은 data/feel.tres 의 dodge_meter_*

var player: Player
var _was_ready: bool = true
## 다 찼을 때 반짝이는 남은 시간 (초)
var _flash_left: float = 0.0


func _init(owner_player: Player) -> void:
	player = owner_player
	name = "DodgeMeter"
	z_index = 3


func _process(delta: float) -> void:
	if player == null or player.dodge == null:
		return
	var ready := player.dodge.ready_ratio() >= 1.0
	if ready and not _was_ready:
		_flash_left = DB.feel.dodge_meter_flash_seconds
	_was_ready = ready
	if _flash_left > 0.0:
		_flash_left -= delta
	position = DB.feel.dodge_meter_offset
	queue_redraw()


func _draw() -> void:
	var ratio := player.dodge.ready_ratio() if player != null and player.dodge != null else 1.0
	if ratio >= 1.0 and _flash_left <= 0.0:
		return
	var size: Vector2 = DB.feel.dodge_meter_size
	var origin := Vector2(-roundf(size.x * 0.5), 0)
	draw_rect(Rect2(origin - Vector2.ONE, size + Vector2(2, 2)), DB.feel.dodge_meter_back)
	if _flash_left > 0.0 and ratio >= 1.0:
		draw_rect(Rect2(origin, size), DB.feel.dodge_meter_flash)
		return
	var fill := roundf(size.x * ratio)
	if fill > 0.0:
		draw_rect(Rect2(origin, Vector2(fill, size.y)), DB.feel.dodge_meter_fill)
