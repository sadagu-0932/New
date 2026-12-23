extends Node
## 스토리판 진입점·화면 흐름.
## 타이틀(새 게임 / 이어하기 / 설정 / 종료) → 프롤로그(연구소 지하) → 골렘에게 쓰러짐 → 암전 → 같은 자리에서 깨어남
## → 골렘 방의 사다리를 오름 → 어두워졌다가 바깥 세상 연구소에서 밝아짐
## 바깥 세상은 한 장으로 이어진 맵(world)이라 연구소·광산촌·숲·골렘 터를 걸어서 오간다 (화면 전환 없음).
## 웨이스톤 순간이동, 저장·불러오기·부활, 웨이스톤 활성화, 획득물·자료 읽기를 여기서 잇는다.
## 스피드런 기능(타이머·스플릿·리더보드·기록 화면·어트랙트 모드·관리자 창)은 만들지 않는다.
## (스피드런판 진입점은 core/main.gd 로 main 브랜치에서 쓴다)

var run: RunController
var title: StoryTitleScreen
## 이름 정하기 (게임을 처음 켤 때 한 번, 타이틀 전에)
var name_panel: NameEntryPanel
var inventory_panel: InventoryPanel
var map_panel: MapPanel
## 상점 (상인에게 말을 걸면)
var shop_panel: ShopPanel
var saves: StorySaveManager
var pause_menu: StoryPauseMenu
var save_list: SaveListPanel
var dialogue_box: DialogueBox

var _notice_layer: CanvasLayer
var _notice: Label
var _notice_left: float = 0.0
## 자료를 주운 뒤 바로 펼쳐 보여줄 것 (다음 틱에 연다)
var _pending_document: String = ""
## 끝 글(TO BE CONTINUED)까지 남은 시간 (초, 0 = 기다리는 중 아님)
var _ending_left: float = 0.0
## 챕터 제목 카드까지 남은 시간 (초, 0 = 기다리는 중 아님)
var _chapter_left: float = 0.0
## 챕터 제목 카드
var chapter_card: ChapterCard
## 화면 전체를 어둡게 덮는 막 (사다리를 오를 때 어두워졌다가 밝아진다, 글자 없음)
var _fade_layer: CanvasLayer
var _fade: ColorRect
## 막의 진하기가 바뀌는 속도 (초당, + 어두워짐 / - 밝아짐). 0 = 그대로
var _fade_speed: float = 0.0
## 어두워지는 목표 (1 = 완전히 검게)
var _fade_target: float = 1.0
## 다 어두워졌을 때 부를 것
var _on_faded: Callable = Callable()
## 순간이동 연출 중 (두 번 겹치지 않게)
var _teleporting: bool = false
## 건물 문으로 넘어가는 중 (두 번 겹치지 않게)
var _changing_area: bool = false
## 머리 위 획득 알림이 한꺼번에 여러 개일 때 쌓는 칸 수 · 마지막 알림 시각 (ms)
var _popup_stack: int = 0
var _popup_msec: int = -100000
## 프롤로그 체크포인트: 들어와 본 가장 뒤 구역 번호 (쓰러지면 처음이 아니라 그 구역 입구에서 다시. 0 = 없음)
var _checkpoint_section: int = 0


func _ready() -> void:
	# 맵 밖(건물 안 방 둘레 등)은 아주 어두운 색 (화면 표시 전용)
	RenderingServer.set_default_clear_color(Color(0.055, 0.043, 0.078))
	add_child(Hud.new())
	add_child(ObjectiveTracker.new())
	add_child(HintDisplay.new())
	add_child(BossBar.new())
	add_child(DialoguePlayer.new())
	dialogue_box = DialogueBox.new()
	add_child(dialogue_box)
	add_child(Crosshair.new())
	_sync_touch_controls()
	# 일시정지 메뉴의 "조작" 으로 바꾸면 터치 버튼을 바로 붙이거나 뗀다
	Settings.changed.connect(_sync_touch_controls)
	pause_menu = StoryPauseMenu.new()
	pause_menu.resume_requested.connect(func() -> void:
		if run != null:
			run.set_paused(false))
	pause_menu.save_requested.connect(func() -> void: saves.save_manual())
	pause_menu.load_requested.connect(func() -> void: save_list.open())
	pause_menu.title_requested.connect(go_title)
	add_child(pause_menu)
	add_child(Toast.new())
	saves = StorySaveManager.new()
	add_child(saves)
	add_child(ScreenFx.new())
	# 스킬 지정·장착·아이템은 인벤토리 화면에서 (스피드런판의 Tab 스킬 창 자리)
	inventory_panel = InventoryPanel.new()
	add_child(inventory_panel)
	shop_panel = ShopPanel.new()
	add_child(shop_panel)
	map_panel = MapPanel.new()
	map_panel.teleport_requested.connect(teleport)
	add_child(map_panel)
	_build_notice()
	chapter_card = ChapterCard.new()
	add_child(chapter_card)
	_build_fade()
	title = StoryTitleScreen.new()
	title.new_game_requested.connect(start_new_game)
	title.continue_requested.connect(continue_game)
	add_child(title)
	name_panel = NameEntryPanel.new()
	name_panel.done.connect(go_title)
	add_child(name_panel)
	# 저장 목록은 타이틀·일시정지 메뉴보다 나중에 넣는다 (열려 있을 때 입력을 먼저 받게)
	save_list = SaveListPanel.new()
	save_list.save_chosen.connect(load_save)
	add_child(save_list)
	if Debug.enabled:
		add_child(DebugOverlay.new())
	Events.return_to_title.connect(go_title)
	Events.prologue_finished.connect(_on_prologue_finished)
	Events.prologue_awakened.connect(_on_prologue_awakened)
	Events.ladder_climbed.connect(_on_ladder_climbed)
	Events.story_respawn_requested.connect(respawn)
	Events.loadout_changed.connect(_apply_loadout)
	Events.area_exit_entered.connect(_on_area_exit)
	Events.waystone_touched.connect(_on_waystone_touched)
	Events.item_picked.connect(_on_item_picked)
	Events.item_gained.connect(_on_item_gained)
	Events.document_read.connect(_on_document_read)
	Events.npc_talked.connect(_on_npc_talked)
	Events.section_entered.connect(_on_section_entered)
	if DB.game_config.start_fullscreen:
		set_fullscreen(true)
	go_title()
	if OS.get_cmdline_user_args().has("--selfcheck"):
		_selfcheck()


## 내보낸 실행 파일 점검용: `demo-story.exe --headless -- --selfcheck`
## 모든 지역을 한 번씩 띄워 보고 결과를 출력한 뒤 끝낸다 (data 폴더 읽기·맵·소품이 빌드 안에서도 되는지 확인).
## 실제 저장 파일은 건드리지 않는다.
func _selfcheck() -> void:
	StorySave.dir_override = "user://selfcheck_saves"
	StorySave.clear_all()
	var problems: Array[String] = []
	start_new_game()
	await get_tree().physics_frame
	if _player() == null or run.level.tutorial == null:
		problems.append("프롤로그를 띄우지 못함")
	Events.prologue_finished.emit()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var woke := DB.area(DB.story.after_prologue_area)
	if woke == null or _player() == null or run.level.area != woke:
		problems.append("깨어나는 지역(%s)을 띄우지 못함" % DB.story.after_prologue_area)
	# 지역마다 한 번씩 띄워 본다 (건물 안 지역 포함, 바깥 세상은 마지막)
	var ids: Array = DB.areas.keys()
	ids.sort()
	ids.erase("world")
	ids.append("world")
	for area_id: String in ids:
		var a := DB.area(area_id)
		if a == null or a.map_file.is_empty():
			continue
		for door in a.doors:
			if DB.area(door.target_area) == null:
				problems.append("문이 가리키는 지역이 없음: %s → %s" % [area_id, door.target_area])
		for exit in a.exits:
			var to := DB.area(exit.target_area)
			if not exit.target_area.is_empty() and (to == null or (exit.target_cell.x >= 0 and not to.level_map().is_floor(exit.target_cell))):
				problems.append("나가는 곳이 막힘: %s → %s" % [area_id, exit.target_area])
		Story.area = area_id
		_start_run()
		await get_tree().physics_frame
		await get_tree().physics_frame
		if _player() == null or run.level.area != a:
			problems.append("지역을 띄우지 못함: %s" % area_id)
		elif run.level.props.get_child_count() < a.level_map().props.size():
			problems.append("소품이 모자람: %s" % area_id)
	var world := DB.area("world")
	if world != null and _player() != null and run.level.area == world:
		# 이름 붙은 지점마다 한 번씩 서 본다 (타일 그림·지역 판정)
		for mark: String in ["lab_gate", "village_gate", "lair_gate"]:
			var cell := world.landmark(mark)
			_player().teleport(LevelMap.cell_center(cell))
			await get_tree().physics_frame
			await get_tree().physics_frame
			var z := world.zone_at(cell)
			if cell.x < 0 or z == null or run.level.area_director.zone_id != z.id:
				problems.append("지역 판정 실패: %s" % mark)
	StorySave.clear_all()
	print("SELFCHECK %s · 아이템 %d · 지역 %d · 적 수치 %d %s" % ["OK" if problems.is_empty() else "FAIL",
		DB.items.size(), DB.areas.size(), DB.enemies.size(), problems])
	get_tree().quit(0 if problems.is_empty() else 1)


func set_fullscreen(value: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value else DisplayServer.WINDOW_MODE_WINDOWED)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fullscreen"):
		set_fullscreen(DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN)
		get_viewport().set_input_as_handled()


## 화면 가운데 글 (검은 바탕): 이번 범위의 끝
func _build_notice() -> void:
	_notice_layer = CanvasLayer.new()
	_notice_layer.layer = 98
	add_child(_notice_layer)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_notice_layer.add_child(bg)
	_notice = UiText.make_label()
	_notice.set_anchors_preset(Control.PRESET_FULL_RECT)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_notice_layer.add_child(_notice)
	_notice_layer.visible = false


## 터치 조작 버튼을 지금 조작 방식에 맞춘다
func _sync_touch_controls() -> void:
	var want := TouchControls.is_enabled()
	if want and TouchControls.instance == null:
		add_child(TouchControls.new())
	elif not want and TouchControls.instance != null:
		TouchControls.instance.queue_free()
		TouchControls.instance = null


func _player() -> Player:
	return run.level.player if run != null and run.level != null else null


func _free_run() -> void:
	_teleporting = false
	_changing_area = false
	if run != null:
		# 일시정지 메뉴에서 나갈 때 메뉴도 닫히게
		run.set_paused(false)
		remove_child(run)
		run.queue_free()
		run = null
	inventory_panel.close()
	inventory_panel.run = null
	shop_panel.close()
	shop_panel.run = null
	map_panel.close()
	map_panel.run = null
	saves.run = null
	_pending_document = ""


## 지금 지역(Story.area)의 런을 띄운다.
## state: 불러온 저장의 "pos"·"hp"·"ammo", 또는 지역 이동의 "spawn"(도착 지점 번호)·"hp"·"ammo"
func _start_run(state: Dictionary = {}) -> void:
	_free_run()
	title.set_visible_screen(false)
	save_list.close()
	_notice_layer.visible = false
	_notice_left = 0.0
	get_tree().paused = false
	PlayerInput.use_live_input()
	var setup := RunSetup.from_config(DB.game_config)
	var area := DB.area(Story.area)
	if area != null and not area.map_file.is_empty():
		# 스토리 지역: 지역 맵을 쓴다 (프롤로그는 튜토리얼 맵 그대로)
		setup.tutorial = null
		setup.area = area
	elif DB.story.prologue != null:
		# 프롤로그: 연구소 지하 (스피드런판 튜토리얼과 따로 짠 맵)
		setup.tutorial = DB.story.prologue
	setup.skill = Story.inventory.skill_data(Inventory.SLOT_Q)
	run = RunController.new(setup)
	run.pending_state = state
	add_child(run)
	# 입력 처리 순서: UI(인벤토리·지도·메뉴)가 런보다 먼저 받도록 맨 앞에 둔다
	move_child(run, 0)
	inventory_panel.run = run
	shop_panel.run = run
	map_panel.run = run
	saves.run = run
	_apply_loadout()
	# 챕터가 생기기 전의 저장: 골렘의 자료를 이미 읽었으면 챕터 1 이 열린 것으로 (카드 없이)
	if not DB.story.chapter_flag.is_empty() and Story.has_flag("read:%s" % DB.story.chapter_start_document) \
			and not Story.has_flag(DB.story.chapter_flag):
		Story.set_flag(DB.story.chapter_flag)


## 인벤토리의 장착·스킬 지정을 지금 플레이어에게 반영한다 (런 시작 때와 바뀔 때마다)
func _apply_loadout() -> void:
	var p := _player()
	if p == null:
		return
	var inv := Story.inventory
	var q := inv.skill_data(Inventory.SLOT_Q)
	if q != null and (p.skill == null or p.skill.data != q):
		p.set_skill(q)
		run.setup.skill = q
	var f := inv.skill_data(Inventory.SLOT_F)
	if (p.skill2.data if p.skill2 != null else null) != f:
		p.set_skill2(f)
	p.apply_loadout()


## 새 게임: 프롤로그(기존 튜토리얼)부터. 시작하자마자 입구에서 자동저장
func start_new_game() -> void:
	Story.reset()
	Story.set_flag(DB.story.hp_bar_flag)
	_checkpoint_section = 0
	_start_run()
	saves.save_auto("start")


## 이어하기: 저장 목록을 연다 (최신이 맨 위에 골라져 있다)
func continue_game() -> void:
	save_list.open()


## 저장 하나를 불러온다
func load_save(save: Dictionary) -> void:
	var state: Dictionary = save.get("state", {})
	if state.is_empty():
		return
	Story.from_dict(state.get("story", {}))
	# 예전(하트 칸) 저장: 체력을 막대 단위로
	if not Story.has_flag(DB.story.hp_bar_flag):
		Story.set_flag(DB.story.hp_bar_flag)
		if state.has("hp"):
			state = state.duplicate()
			state["hp"] = int(state["hp"]) * Player.hp_unit()
	_checkpoint_section = 0
	_start_run(state)
	saves.mark_loaded(state)


## 죽은 뒤: 마지막 저장 지점에서 부활 (저장이 하나도 없으면 새 게임)
## 프롤로그(연구소 지하)에서는 처음으로 돌아가지 않고 들어와 있던 구역 입구에서 다시 (체크포인트)
func respawn() -> void:
	if _in_prologue() and _checkpoint_section >= 2:
		var sections := DB.story.prologue.sections
		var sd := sections[_checkpoint_section - 1] if _checkpoint_section <= sections.size() else null
		# 탄약: 탄약을 비우는 구역(근접)은 0, 아니면 가득 (앞 구역을 지나며 비워진 것을 되돌린다)
		_start_run({"spawn": _checkpoint_section, "ammo": 0 if sd != null and sd.drain_ammo else 999})
		Events.toast.emit(DB.story.text_checkpoint)
		return
	var save := StorySave.latest()
	if save.is_empty():
		start_new_game()
	else:
		load_save(save)


## 지금 프롤로그(연구소 지하)를 하는 중인지
func _in_prologue() -> bool:
	return run != null and run.level != null and run.level.tutorial != null and run.level.area == null


## 프롤로그 구역에 들어섬 → 체크포인트 (골렘에게 쓰러져 깨어난 뒤에는 바꾸지 않는다)
func _on_section_entered(index: int) -> void:
	if _in_prologue() and not Story.has_flag("prologue_awake"):
		_checkpoint_section = maxi(_checkpoint_section, index)


## 다른 지역으로 넘어간다 (화면이 바뀐다). 체력·탄약은 그대로 들고 간다
## 바깥 세상은 한 장이라 걸어 다닐 때는 쓰이지 않는다 — 프롤로그 ↔ 세계 같은 맵 전환용
func travel(area_id: String, spawn_index: int) -> void:
	if DB.area(area_id) == null:
		push_warning("없는 지역: %s" % area_id)
		return
	var state := _carry_state()
	state["spawn"] = spawn_index
	Story.area = area_id
	_start_run(state)
	Events.toast.emit(DB.area(area_id).display_name)


## 웨이스톤 id → 그 탑이 있는 지역
static func area_of_waystone(waystone_id: String) -> AreaData:
	for a: AreaData in DB.areas.values():
		if a.waystone_index(waystone_id) >= 0:
			return a
	return null


## 활성화한 웨이스톤으로 순간이동 (지도 화면에서 고름). 전투 중·보스방에서는 불가
func teleport(waystone_id: String) -> bool:
	var area := area_of_waystone(waystone_id)
	var p := _player()
	if area == null or not Story.waystones.has(waystone_id) or p == null or CombatState.is_restricted(get_tree()):
		return false
	if _teleporting:
		return false
	var pos := area.waystone_arrival(waystone_id)
	# 연출: 발밑 마법진 → 원통 → 빛줄기로 사라짐 → (도착) 마법진 → 빛줄기 → 원통 → 가루로 흩어짐 (TeleportFx)
	_teleporting = true
	p.set_cutscene_lock(true)
	var out := TeleportFx.depart(p)
	out.position = p.global_position + Vector2(0, DB.story.teleport_ground_offset)
	run.level.effects.add_child(out)
	# 빛줄기로 사라진 뒤 화면이 살짝 어두워졌다가, 도착 자리에서 다시 밝아진다
	out.finished.connect(func() -> void:
		fade_out(DB.story.teleport_dim_seconds, _teleport_arrive.bind(area, pos), DB.story.teleport_dim_alpha))
	return true


## 순간이동 도착: 그 자리로 옮기고 도착 연출. 연출이 끝나면 다시 움직일 수 있다
func _teleport_arrive(area: AreaData, pos: Vector2) -> void:
	if run == null or _player() == null:
		_teleporting = false
		return
	if area.id == Story.area:
		# 같은 세계 안: 화면을 바꾸지 않고 그 자리로 옮긴다
		_player().teleport(pos)
	else:
		var state := _carry_state()
		state["pos"] = [pos.x, pos.y]
		Story.area = area.id
		_start_run(state)
	var p := _player()
	p.set_cutscene_lock(true)
	fade_in(DB.story.teleport_brighten_seconds, DB.story.teleport_dim_alpha)
	var fx := TeleportFx.arrive(p)
	fx.position = pos + Vector2(0, DB.story.teleport_ground_offset)
	run.level.effects.add_child(fx)
	fx.finished.connect(func() -> void:
		_teleporting = false
		if is_instance_valid(p):
			p.modulate = Color.WHITE
			p.set_cutscene_lock(false))
	Events.toast.emit(area.place_name(pos))


## 순간이동 연출 중인지
func is_teleporting() -> bool:
	return _teleporting


func _carry_state() -> Dictionary:
	var p := _player()
	if p == null:
		return {}
	return {"hp": p.health.current, "ammo": p.ammo.current}


func _on_area_exit(exit: Resource) -> void:
	var data := exit as AreaExitData
	if data == null or run == null:
		return
	if data.target_area.is_empty():
		_show_ending(data.end_text)
	else:
		enter_area(data)


## 건물 문·출입구로 다른 지역에 들어간다 (동물의 숲처럼): 화면이 어두워졌다가 그 지역에서 밝아진다.
## 도착은 target_cell(있으면) 또는 target_spawn. 체력·탄약은 그대로 들고 간다
func enter_area(data: AreaExitData) -> void:
	if _changing_area or DB.area(data.target_area) == null:
		return
	_changing_area = true
	var p := _player()
	if p != null:
		p.set_cutscene_lock(true)
	Audio.play("door")
	fade_out(DB.story.door_fade_out_seconds, func() -> void:
		var state := _carry_state()
		if data.target_cell.x >= 0:
			var at := LevelMap.cell_center(data.target_cell)
			state["pos"] = [at.x, at.y]
		else:
			state["spawn"] = data.target_spawn
		Story.area = data.target_area
		_start_run(state)
		_changing_area = false
		fade_in(DB.story.door_fade_in_seconds)
		var a := DB.area(data.target_area)
		if a != null and _player() != null:
			Events.toast.emit(a.place_name(_player().global_position)))


## 처음 웨이스톤을 켰을 때 흘려 보내는 순간이동 안내 (data/story.tres 의 lines 의 같은 id, 진행도 깃발 이름도 같다)
const TELEPORT_TIP_FLAG := "tip_teleport"


## 웨이스톤 활성화: 지도에 주변이 밝혀지고, 체력·탄약 가득 + 자동저장
func _on_waystone_touched(node: Node2D) -> void:
	var waystone := node as Waystone
	var p := _player()
	if waystone == null or waystone.data == null or p == null or Story.waystones.has(waystone.data.id):
		return
	Story.waystones.append(waystone.data.id)
	waystone.refresh()
	p.health.current = p.health.maximum
	Events.player_hp_changed.emit(p.health.current, p.health.maximum)
	p.ammo.set_current(p.ammo.maximum)
	Effect.spawn(&"perfect", waystone.global_position, 0.0, 3.0)
	Audio.play("ui_confirm")
	# 전투 중에 닿았으면 저장은 건너뛴다 (활성화·회복은 된다)
	# 처음 켠 웨이스톤: 순간이동 안내를 한 번만 (깃발은 저장된다 → 불러와도 다시 뜨지 않는다)
	if not Story.has_flag(TELEPORT_TIP_FLAG):
		Story.set_flag(TELEPORT_TIP_FLAG)
		Events.story_triggered.emit(TELEPORT_TIP_FLAG)
	saves.save_auto("waystone")
	Events.toast.emit(DB.story.text_waystone_activated % Settings.key_name(&"map"))


func _on_item_picked(item_id: String) -> void:
	var item := DB.item(item_id)
	if item == null:
		return
	# 목표("…을 줍기")가 알 수 있게 주운 적이 있다는 진행도를 남긴다
	Story.set_flag("got:%s" % item_id)
	Audio.play("ui_confirm")
	# 자료는 줍자마자 펼쳐 보여준다 (자료 발견 연출)
	if item.category == ItemData.Category.DOCUMENT:
		_pending_document = item_id


## 아이템이 들어옴 → 플레이어 머리 위에 "+ 이름" (여러 개가 한꺼번에 들어오면 위로 쌓인다)
func _on_item_gained(item_id: String, count: int) -> void:
	var item := DB.item(item_id)
	var p := _player()
	if item == null or p == null or run == null or run.level == null:
		return
	var now := Time.get_ticks_msec()
	_popup_stack = _popup_stack + 1 if now - _popup_msec < 250 else 0
	_popup_msec = now
	var text := DB.story.text_gained % item.display_name if count <= 1 \
		else DB.story.text_gained_many % [item.display_name, count]
	var at := p.global_position + Vector2(0, -DB.feel.float_text_height - _popup_stack * DB.feel.float_text_stack)
	FloatText.spawn(run.level.effects, at, text, Color(0.97, 0.88, 0.55))


## 자료를 읽은 뒤: 그 자료에 딸린 글이 있으면 흘려 보낸다 (data/story.tres 의 "read:<id>")
func _on_document_read(item_id: String) -> void:
	var key := "read:%s" % item_id
	var seen := "seen:%s" % key
	if DB.story.lines.has(key) and not Story.has_flag(seen):
		Story.set_flag(seen)
		Events.story_triggered.emit(key)
	# 골렘의 자료(프롤로그 끝)를 읽으면: 글이 흘러간 뒤 챕터 제목 카드 → 챕터 1 이 이어진다
	if item_id == DB.story.chapter_start_document and not Story.has_flag(DB.story.chapter_flag) and _chapter_left <= 0.0:
		_chapter_left = DB.story.chapter_start_delay_seconds
	# 챕터 마지막 기록을 읽으면: 글이 흘러간 뒤 TO BE CONTINUED → 타이틀 (이번 작업 범위의 끝)
	if item_id == DB.story.ending_document and _ending_left <= 0.0:
		_ending_left = DB.story.ending_delay_seconds


## 챕터 시작: 제목 카드 + 진행도 + 흘러가는 글 (게임은 멈추지 않는다)
func start_chapter() -> void:
	_chapter_left = 0.0
	if Story.has_flag(DB.story.chapter_flag):
		return
	Story.set_flag(DB.story.chapter_flag)
	chapter_card.show_card(DB.story.chapter_card_top, DB.story.chapter_card_title, DB.story.chapter_card_seconds)
	Audio.play("ui_confirm")
	if not DB.story.chapter_start_story.is_empty():
		Events.story_triggered.emit(DB.story.chapter_start_story)


## 주민에게 말을 걸었을 때: 말을 건 기록(목표가 본다) + 건네주는 물건
func _on_npc_talked(data: Resource, stage: String) -> void:
	var npc := data as NpcData
	if npc == null:
		return
	Story.set_flag("talked:%s" % npc.id)
	if not stage.is_empty():
		Story.set_flag("talked:%s:%s" % [npc.id, stage])
	if not npc.give_item.is_empty() and (npc.give_flag.is_empty() or Story.has_flag(npc.give_flag)) \
			and not Story.has_flag("got:%s" % npc.give_item) and DB.item(npc.give_item) != null:
		Story.inventory.add(npc.give_item, 1)
		Story.set_flag("got:%s" % npc.give_item)
		Events.item_gained.emit(npc.give_item, 1)


## 골렘에게 쓰러졌다가 같은 자리에서 깨어남 (골렘 컷씬이 알린다) → 골렘 방의 사다리를 오를 수 있다
func _on_prologue_awakened() -> void:
	Story.set_flag("prologue_awake")
	# 시험 명령 문구는 거둔다 (깨어난 뒤에는 글자 안내 없이)
	Events.hint_changed.emit("")
	if run != null and run.level != null:
		for node in run.level.props.get_children():
			if node is Ladder:
				(node as Ladder).usable = true


## 사다리를 오름: 화면이 어두워진 뒤 연구소 안(건물 안 지역, 승강구 자리)에서 밝아진다
func _on_ladder_climbed() -> void:
	fade_out(DB.story.ladder_fade_out_seconds, func() -> void:
		Events.prologue_finished.emit()
		fade_in(DB.story.ladder_fade_in_seconds))


## 프롤로그 끝 → 연구소 안(after_prologue_area)에서 깨어난다. 스킬 칸이 하나 더 열린다
func _on_prologue_finished() -> void:
	Story.set_flag("prologue_done")
	_checkpoint_section = 0
	Story.area = DB.story.after_prologue_area
	_start_run()
	saves.save_auto("start")


func _build_fade() -> void:
	_fade_layer = CanvasLayer.new()
	# 게임 화면·HUD 위, 메뉴(일시정지 95 등) 아래
	_fade_layer.layer = 89
	add_child(_fade_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade)


## 화면을 seconds 동안 어둡게 한 뒤 done 을 부른다 (target = 얼마나 어둡게, 1 = 완전히 검게)
func fade_out(seconds: float, done: Callable = Callable(), target: float = 1.0) -> void:
	_on_faded = done
	_fade_target = clampf(target, 0.0, 1.0)
	_fade_speed = _fade_target / maxf(seconds, 0.01)


## 어두운 화면을 seconds 동안 밝힌다 (from = 시작 어둡기)
func fade_in(seconds: float, from: float = 1.0) -> void:
	_fade.color.a = from
	_on_faded = Callable()
	_fade_speed = -from / maxf(seconds, 0.01)


func is_fading() -> bool:
	return _fade_speed != 0.0 or _fade.color.a > 0.0


func _tick_fade(delta: float) -> void:
	if _fade_speed == 0.0:
		return
	_fade.color.a = clampf(_fade.color.a + _fade_speed * delta, 0.0, _fade_target if _fade_speed > 0.0 else 1.0)
	if _fade_speed > 0.0 and _fade.color.a >= _fade_target:
		_fade_speed = 0.0
		var done := _on_faded
		_on_faded = Callable()
		if done.is_valid():
			done.call()
	elif _fade_speed < 0.0 and _fade.color.a <= 0.0:
		_fade_speed = 0.0


## 이번 작업 범위의 끝: 글을 보여주고 타이틀로
func _show_ending(text: String) -> void:
	_free_run()
	_notice.text = text
	# 한 줄짜리 끝 글(TO BE CONTINUED)은 크게
	_notice.add_theme_font_size_override(&"font_size", UiText.SIZE_LARGE if not text.contains("\n") else UiText.SIZE_SMALL)
	_notice_layer.visible = true
	_notice_left = DB.story.end_seconds


func _process(delta: float) -> void:
	_tick_fade(delta)
	if _chapter_left > 0.0 and run != null and not get_tree().paused:
		_chapter_left -= delta
		if _chapter_left <= 0.0:
			start_chapter()
	if _ending_left > 0.0 and run != null and not get_tree().paused:
		_ending_left -= delta
		if _ending_left <= 0.0:
			_show_ending(DB.story.ending_text)
			# 클리어: 주인공 이름을 지운다 → 타이틀로 돌아가면 이름 입력부터 (사용자 요청)
			if DB.story.name_reset_on_clear:
				Settings.clear_player_name()
	if _notice_left > 0.0:
		_notice_left -= delta
		if _notice_left <= 0.0:
			go_title()
	if not _pending_document.is_empty() and inventory_panel.can_open() and not inventory_panel.is_open:
		var id := _pending_document
		_pending_document = ""
		inventory_panel.read_document(id)


func go_title() -> void:
	_free_run()
	PlayerInput.stop_recording()
	PlayerInput.use_live_input()
	get_tree().paused = false
	_notice_layer.visible = false
	_notice_left = 0.0
	_ending_left = 0.0
	_chapter_left = 0.0
	_fade_speed = 0.0
	_on_faded = Callable()
	_fade.color.a = 0.0
	_teleporting = false
	save_list.close()
	title.can_continue = StorySave.has_any()
	# 이름을 아직 안 정했으면 이름부터 (정하면 다시 여기로)
	if Settings.player_name.is_empty():
		title.set_visible_screen(false)
		name_panel.open()
		return
	title.set_visible_screen(true)
