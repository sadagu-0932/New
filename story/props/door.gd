class_name Door
extends Node2D
## 건물 문 (맵 글자 'd', 문 바로 앞 바닥 칸). 문 앞에서 위로 밀거나(문으로 걸어 들어가듯) E 를 누르면
## 그 건물 안 지역으로 넘어간다 (동물의 숲처럼 안과 밖이 따로 떨어진 공간, 화면이 어두워졌다가 밝아진다).
## 무엇으로 가는지는 지역 데이터의 doors (AreaExitData) 와 맵에서 읽는 순서대로 짝지어진다. 그림은 건물에 그려져 있다.

var data: AreaExitData
var _prompt: Label
## 위로 밀고 있는 틱 (잠깐 밀어야 들어간다: 옆으로 지나가다 들어가지 않게)
var _push: int = 0


func _ready() -> void:
	_prompt = UiText.make_label()
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.position = Vector2(-40, -36)
	_prompt.size = Vector2(80, 12)
	_prompt.z_index = 50
	_prompt.visible = false
	add_child(_prompt)
	TextBacking.attach(_prompt)


func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(Player.GROUP) as Player
	if data == null or player == null or player.is_dead() or player.cutscene_lock:
		_prompt.visible = false
		return
	var d := player.global_position - global_position
	var near := absf(d.x) <= DB.story.door_reach_px and d.y >= -DB.story.door_reach_px and d.y <= DB.story.door_reach_px
	if near != _prompt.visible:
		var key: String = str(DB.touch.text_map.get("E", "[사용]")) if TouchControls.is_enabled() else Settings.key_name(&"interact")
		_prompt.text = DB.story.text_enter_door % key
		_prompt.visible = near
	if not near:
		_push = 0
		return
	var input := PlayerInput.current
	_push = _push + 1 if input.move.y < -0.5 else 0
	if input.is_pressed(InputFrame.INTERACT) or _push >= DB.story.door_push_ticks:
		_push = 0
		_prompt.visible = false
		Events.area_exit_entered.emit(data)
