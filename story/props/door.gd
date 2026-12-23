class_name Door
extends Node2D
## 건물 문 (맵 글자 'd', 문 바로 앞 바닥 칸). 문 앞에서 E(상호작용 키)를 눌러야
## 그 건물 안 지역으로 넘어간다 (동물의 숲처럼 안과 밖이 따로 떨어진 공간, 화면이 어두워졌다가 밝아진다).
## 무엇으로 가는지는 지역 데이터의 doors (AreaExitData) 와 맵에서 읽는 순서대로 짝지어진다. 그림은 건물에 그려져 있다.

var data: AreaExitData
var _prompt: Label


func _ready() -> void:
	_prompt = UiText.make_label()
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.position = Vector2(-40, -36)
	_prompt.size = Vector2(80, 12)
	_prompt.z_index = 50
	_prompt.visible = false
	add_child(_prompt)
	TextBacking.attach(_prompt)


## 잠겨 있는지 (문 데이터의 required_flag 진행도가 아직 없으면 잠김 — 예: 제2연구소는 출입 카드)
func is_locked() -> bool:
	return data != null and not data.required_flag.is_empty() and not Story.has_flag(data.required_flag)


func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(Player.GROUP) as Player
	if data == null or player == null or player.is_dead() or player.cutscene_lock:
		_prompt.visible = false
		return
	var d := player.global_position - global_position
	var near := absf(d.x) <= DB.story.door_reach_px and d.y >= -DB.story.door_reach_px and d.y <= DB.story.door_reach_px
	if near:
		var key: String = str(DB.touch.text_map.get("E", "[사용]")) if TouchControls.is_enabled() else "[%s]" % Settings.key_name(&"interact")
		# 잠긴 문 (required_flag 가 아직 없음): 들어가기 대신 잠긴 까닭
		_prompt.text = data.locked_text if is_locked() else DB.story.text_enter_door % key
	_prompt.visible = near
	if not near or is_locked():
		return
	var input := PlayerInput.current
	# 상호작용 키를 눌러야만 들어간다 (걸어 들어가기만으로는 넘어가지 않는다)
	if input.is_pressed(InputFrame.INTERACT):
		_prompt.visible = false
		Events.area_exit_entered.emit(data)
