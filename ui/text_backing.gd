class_name TextBacking
extends Control
## 글자 뒤의 어두운 네모 바탕 (배경이 복잡해도 글이 잘 읽히게).
## 글(Label)의 자식으로 붙고 부모 뒤에 그려진다(show_behind_parent). 글의 실제 글자 덩어리 크기에 맞춰
## 매 프레임 크기를 다시 잡는다 (줄 수·정렬이 바뀌어도 따라간다). 글이 비면 그리지 않는다.
## 색·여백은 data/feel.tres 의 text_box_*

var _label: Label
var _rect: Rect2 = Rect2()


## label 뒤에 바탕을 붙인다
static func attach(label: Label) -> TextBacking:
	var backing := TextBacking.new()
	backing._label = label
	label.add_child(backing)
	return backing


func _ready() -> void:
	show_behind_parent = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	var r := text_rect(_label)
	if r != _rect:
		_rect = r
		queue_redraw()


## 글자 덩어리를 감싸는 네모 (label 안 좌표, 여백 포함). 글이 없으면 빈 네모
static func text_rect(label: Label) -> Rect2:
	if label == null or label.text.strip_edges().is_empty() or not label.is_visible_in_tree():
		return Rect2()
	var font := label.get_theme_font(&"font")
	var font_size := label.get_theme_font_size(&"font_size")
	var wrap := label.autowrap_mode != TextServer.AUTOWRAP_OFF
	var width_limit := label.size.x if wrap else -1.0
	var size := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, width_limit, font_size)
	var lines := maxi(label.get_line_count(), 1)
	# 줄 높이(글꼴) × 줄 수 + 줄 사이 간격 × (줄 수 - 1)
	var h := float(lines) * label.get_line_height() + float(lines - 1) * float(label.get_theme_constant(&"line_spacing"))
	var w := minf(size.x, label.size.x)
	var x := 0.0
	match label.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			x = (label.size.x - w) * 0.5
		HORIZONTAL_ALIGNMENT_RIGHT:
			x = label.size.x - w
	var y := 0.0
	match label.vertical_alignment:
		VERTICAL_ALIGNMENT_CENTER:
			y = (label.size.y - h) * 0.5
		VERTICAL_ALIGNMENT_BOTTOM:
			y = label.size.y - h
	var pad: Vector2 = DB.feel.text_box_padding
	return Rect2(Vector2(x, y) - pad, Vector2(w, h) + pad * 2.0 + Vector2(1, 1)).abs()


func _draw() -> void:
	if _rect.size == Vector2.ZERO:
		return
	var r := Rect2(_rect.position.round(), _rect.size.round())
	draw_rect(r, DB.feel.text_box_color)
	# 1px 테두리 (게임 픽셀 한 칸 두께 — 선 그리기는 창 해상도라 가늘어지므로 채운 네모로)
	var b := DB.feel.text_box_border
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), b)
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), b)
	draw_rect(Rect2(r.position + Vector2(0, 1), Vector2(1, r.size.y - 2)), b)
	draw_rect(Rect2(r.position + Vector2(r.size.x - 1, 1), Vector2(1, r.size.y - 2)), b)
