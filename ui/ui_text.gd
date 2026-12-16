class_name UiText
extends RefCounted
## 화면 글자 공통 스타일 (Galmuri 픽셀 폰트, 10px 배수에서 또렷하다)

const SIZE_SMALL := 10
const SIZE_LARGE := 20


static func make_label(text: String = "", size: int = SIZE_SMALL) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", Color.WHITE)
	label.add_theme_color_override(&"font_shadow_color", Color(0.05, 0.04, 0.08, 1.0))
	label.add_theme_constant_override(&"shadow_offset_x", 1)
	label.add_theme_constant_override(&"shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## 안내 글 속 키 이름 → 그 키가 맡은 액션 (키 설정을 바꾸면 글도 따라 바뀐다). "" 는 이동 키 네 개 묶음
const KEY_WORDS: Array = [["WASD", ""], ["Space", "dodge"], ["좌클릭", "shoot"], ["우클릭", "melee"],
	["Q 스킬", "skill"], ["Tab", "skill_menu"], ["R 길게", "restart"], ["E 건너뛰기", "interact"]]


## 안내 글을 지금 기기·키 설정에 맞게 바꾼다.
## - 터치 기기(APK·폰 브라우저): 키보드·마우스 말을 터치 버튼 이름으로 (목록은 data/touch.tres 의 text_map)
## - PC: 글 속 기본 키 이름을 지금 설정된 키 이름으로
## 글 속 {name} → 주인공 이름 (대사·제어 기록 글에 쓴다)
## 한국어 조사: 마지막 글자에 받침이 있으면 with_final, 없으면 without ("약병" → "을", "탄창" → "을", "포션" → "을")
static func josa(word: String, with_final: String, without: String) -> String:
	if word.is_empty():
		return without
	var code := word.unicode_at(word.length() - 1)
	if code < 0xAC00 or code > 0xD7A3:
		return without
	return with_final if (code - 0xAC00) % 28 != 0 else without


static func fill_name(text: String) -> String:
	return text.replace("{name}", Settings.player_name) if text.contains("{name}") else text


static func for_device(text: String) -> String:
	text = fill_name(text)
	# {map} → 지도 키 (터치는 지도 버튼 이름)
	if text.contains("{map}"):
		text = text.replace("{map}", str(DB.touch.text_map.get("{map}", "[지도]")) if TouchControls.is_enabled() else "[%s]" % Settings.key_name(&"map"))
	if TouchControls.is_enabled():
		var map := DB.touch.text_map
		for from: String in map:
			text = text.replace(from, map[from])
		return text
	# 두 번에 나눠 바꾼다 (바꾼 키 이름이 다른 낱말과 겹쳐 또 바뀌지 않게)
	for i in KEY_WORDS.size():
		text = text.replace(KEY_WORDS[i][0], "\u0001%d\u0002" % i)
	for i in KEY_WORDS.size():
		var word: String = KEY_WORDS[i][0]
		var action: String = KEY_WORDS[i][1]
		var key := Settings.move_keys_name() if action.is_empty() else Settings.key_name(StringName(action))
		# "Q 스킬"·"R 길게" 처럼 뒤에 붙은 말은 그대로 둔다
		var tail := word.substr(word.find(" ")) if word.contains(" ") else ""
		text = text.replace("\u0001%d\u0002" % i, key + tail)
	return text
