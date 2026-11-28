class_name FloatText
extends Node2D
## 머리 위에 떠오르는 글 (획득한 아이템 등): 위로 천천히 오르며 사라진다 (화면 표시 전용, 게임을 멈추지 않음).
## 여러 개가 한꺼번에 뜨면 위로 쌓인다. 시간·거리는 data/feel.tres 의 float_text_*

var _label: Label
var _age: float = 0.0
var _start_y: float = 0.0


## 세상 좌표 at 위에 글을 띄운다 (부모 = 레벨의 이펙트 층)
static func spawn(parent: Node, at: Vector2, text: String, color: Color = Color.WHITE) -> FloatText:
	var ft := FloatText.new()
	ft.position = at.round()
	ft._start_y = at.y
	parent.add_child(ft)
	ft._label.text = text
	ft._label.add_theme_color_override(&"font_color", color)
	return ft


func _init() -> void:
	z_index = 50
	_label = UiText.make_label()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-80, -6)
	_label.size = Vector2(160, 12)
	add_child(_label)
	TextBacking.attach(_label)


func _process(delta: float) -> void:
	_age += delta
	var life := DB.feel.float_text_seconds
	position.y = roundf(_start_y - minf(_age / maxf(life, 0.01), 1.0) * DB.feel.float_text_rise)
	# 마지막 1/3 동안 흐려진다
	modulate.a = clampf((life - _age) / (life / 3.0), 0.0, 1.0)
	if _age >= life:
		queue_free()
