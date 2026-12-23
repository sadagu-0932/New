class_name ChapterCard
extends CanvasLayer
## 챕터 제목 카드 (스토리판): 화면 가운데 어두운 띠에 "프롤로그 끝" 같은 작은 줄 + 큰 챕터 제목.
## 서서히 나타났다가(fade) 잠깐 머물고 사라진다. 게임은 멈추지 않는다.
## 길이는 data/story.tres 의 chapter_card_seconds

const FADE := 0.6

var _band: ColorRect
var _top: Label
var _title: Label
var _left: float = 0.0
var _total: float = 0.0


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_band = ColorRect.new()
	_band.color = Color(0.02, 0.01, 0.04, 0.82)
	_band.position = Vector2(0, 62)
	_band.size = Vector2(320, 52)
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_band)
	_top = UiText.make_label()
	_top.position = Vector2(0, 68)
	_top.size = Vector2(320, 12)
	_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_top.modulate = Color(1, 1, 1, 0.7)
	add_child(_top)
	_title = UiText.make_label("", UiText.SIZE_LARGE)
	_title.position = Vector2(0, 82)
	_title.size = Vector2(320, 24)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override(&"font_color", Color(0.97, 0.78, 0.35))
	add_child(_title)
	_set_alpha(0.0)
	visible = false


func show_card(top: String, title: String, seconds: float) -> void:
	_top.text = top
	_title.text = title
	_total = maxf(seconds, FADE * 2.0)
	_left = _total
	visible = true
	_set_alpha(0.0)


func is_showing() -> bool:
	return _left > 0.0


func current_title() -> String:
	return _title.text if is_showing() else ""


func _process(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	var shown := _total - _left
	_set_alpha(clampf(minf(shown, _left) / FADE, 0.0, 1.0))
	if _left <= 0.0:
		visible = false


func _set_alpha(a: float) -> void:
	_band.modulate.a = a
	_top.modulate.a = a * 0.7
	_title.modulate.a = a
