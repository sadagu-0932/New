extends TestBase
## S2: 저장 시스템 — 칸 6개(수동 1 + 자동 5), 자동저장(시작·주기·변화 검사), 수동 저장, 전투 중 금지, 불러오기, 부활.

var main: Node


func run_all() -> void:
	print("\n[S2] 저장 시스템")
	StorySave.clear_all()
	test_slots()
	test_legacy_chest_flags()
	await test_legacy_hp()
	await test_new_game_autosave()
	await test_timer_autosave()
	await test_no_save_in_combat()
	await test_manual_save_and_load()
	await test_respawn_at_last_save()
	await test_menus()
	StorySave.clear_all()


## 예전 저장: 연구소 상자 둘이 연구소 안으로 옮겨지며 바깥 상자 번호가 당겨졌다 → 불러올 때 깃발을 지금 번호로
func test_legacy_chest_flags() -> void:
	var old := {"flags": {"prologue_done": true, "pickup:world:3": true, "pickup:world:24": true, "pickup:world:26": true, "pickup:world:30": true}}
	Story.from_dict(old)
	check(Story.has_flag("pickup:world:3") and Story.has_flag("pickup:lab:0") and Story.has_flag("pickup:lab:1")
		and Story.has_flag("pickup:world:28") and not Story.has_flag("pickup:world:30") and not Story.has_flag("pickup:world:24"),
		"예전 저장의 열린 상자 깃발이 지금 번호로 옮겨짐 %s" % [Story.flags.keys()])
	# 한 번 옮긴 저장, 지금 번호로 된 저장(연구소 안에 와 본 적 있음)은 그대로
	Story.from_dict({"flags": Story.flags.duplicate()})
	check(Story.has_flag("pickup:world:28") and not Story.has_flag("pickup:world:26"), "한 번 옮긴 저장은 다시 옮기지 않음")
	Story.from_dict({"flags": {"visited:lab": true, "pickup:world:30": true}})
	check(Story.has_flag("pickup:world:30"), "지금 번호로 된 저장은 그대로")
	Story.reset()


## 예전(하트 칸) 저장을 불러오면 체력이 막대 단위로 (3칸 → 60)
func test_legacy_hp() -> void:
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	await step(2)
	main.start_new_game()
	_use_scripted_input()
	await step(3)
	var state: Dictionary = StorySave.latest()["state"].duplicate(true)
	(state["story"]["flags"] as Dictionary).erase(DB.story.hp_bar_flag)
	state["hp"] = 3
	main.load_save({"state": state})
	_use_scripted_input()
	await step(3)
	check(main.run.level.player.health.current == 3 * Player.hp_unit() and Story.has_flag(DB.story.hp_bar_flag),
		"예전 저장의 체력 3칸 → %d" % main.run.level.player.health.current)
	state["story"]["flags"][DB.story.hp_bar_flag] = true
	state["hp"] = 55
	main.load_save({"state": state})
	_use_scripted_input()
	await step(3)
	check(main.run.level.player.health.current == 55, "지금 저장의 체력은 그대로 (55)")
	main.queue_free()
	PlayerInput.source = ScriptedInputSource.new()
	await step(2)
	StorySave.clear_all()


func test_slots() -> void:
	check(DB.save.auto_slots + 1 == 6, "저장 칸 총 6개 (수동 1 + 자동 %d)" % DB.save.auto_slots)
	check(is_equal_approx(DB.save.autosave_interval_seconds, 300.0), "자동저장 검사 주기 5분")
	for i in 5:
		StorySave.write_auto({"hp": i, "story": {"area": "prologue"}})
	StorySave.write_manual({"hp": 100, "story": {"area": "prologue"}})
	var all := StorySave.list()
	check(all.size() == 6, "6칸 모두 참")
	check(int(all[0]["state"]["hp"]) == 100 and int(all[5]["state"]["hp"]) == 0, "목록: 최신이 맨 위, 가장 오래된 것이 맨 아래")
	var ordered := true
	for i in all.size() - 1:
		if int(all[i]["seq"]) <= int(all[i + 1]["seq"]):
			ordered = false
	check(ordered, "저장 순서대로 정렬")
	# 자동저장을 더 하면 가장 오래된 자동 칸부터 사라진다. 수동 칸은 그대로
	StorySave.write_auto({"hp": 5, "story": {"area": "prologue"}})
	StorySave.write_auto({"hp": 6, "story": {"area": "prologue"}})
	all = StorySave.list()
	var hps: Array = []
	for d in all:
		hps.append(int(d["state"]["hp"]))
	check(all.size() == 6 and hps == [6, 5, 100, 4, 3, 2], "오래된 자동저장(0·1)부터 사라지고 수동은 남음 %s" % [hps])
	check(String(all[0]["saved_at"]).length() == 16, "날짜·시간 기록: %s" % all[0]["saved_at"])
	check(SaveListPanel.row_text(all[2]).begins_with("[수동]") and SaveListPanel.row_text(all[0]).contains("프롤로그"),
		"목록 글: %s" % SaveListPanel.row_text(all[2]))
	StorySave.clear_all()
	check(not StorySave.has_any() and StorySave.latest().is_empty(), "전부 지우면 저장 없음")


func _boot() -> void:
	if level != null:
		level.queue_free()
		level = null
	main = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	await step(2)


func _use_scripted_input() -> void:
	input = ScriptedInputSource.new()
	PlayerInput.source = input


func _player() -> Player:
	return main.run.level.player


func test_new_game_autosave() -> void:
	await _boot()
	check(not main.title.can_continue, "저장이 없으면 이어하기 불가")
	main.start_new_game()
	_use_scripted_input()
	await step(2)
	var all := StorySave.list()
	check(all.size() == 1 and all[0]["kind"] == "auto", "새 게임을 시작하자마자 입구에서 자동저장")
	var pos: Array = all[0]["state"]["pos"]
	check(Vector2(pos[0], pos[1]).distance_to(_player().global_position) < 1.0, "저장 위치 = 시작 위치")
	check(int(all[0]["state"]["hp"]) == DB.player.max_hp * Player.hp_unit() and String(all[0]["state"]["story"]["area"]) == "prologue", "체력·지역 저장")


func test_timer_autosave() -> void:
	var mgr: StorySaveManager = main.saves
	var interval := mgr.interval_ticks()
	check(interval == 300 * 60, "5분 = %d틱" % interval)
	# 제자리에 있으면 검사만 하고 건너뜀
	mgr._ticks = interval - 2
	await step(4)
	check(StorySave.list().size() == 1 and mgr._ticks < 10, "좌표·인벤토리가 그대로면 자동저장 건너뜀")
	# 움직였으면 저장
	_player().teleport(_player().global_position + Vector2(40, 0))
	check(mgr.has_changed(), "움직이면 변화 감지")
	mgr._ticks = interval - 2
	await step(4)
	check(StorySave.list().size() == 2, "좌표가 변했으면 자동저장")
	# 인벤토리만 변해도 저장
	Story.inventory.add("mana_shard")
	check(mgr.has_changed(), "인벤토리 변화 감지")
	mgr._ticks = interval - 2
	await step(4)
	check(StorySave.list().size() == 3 and StorySave.latest()["state"]["story"]["inventory"]["items"].has("mana_shard"), "인벤토리가 변했으면 자동저장")
	Story.inventory.remove("mana_shard")


func test_no_save_in_combat() -> void:
	var mgr: StorySaveManager = main.saves
	var p := _player()
	level = main.run.level
	var e := spawn_enemy("charger_weak", p.global_position + Vector2(40, 0))
	level = null
	Debug.god_mode = true
	await wait_until(func() -> bool: return e.has_target, 30)
	var before := StorySave.list().size()
	check(not mgr.can_save() and not mgr.save_manual(), "전투 중에는 수동 저장 불가")
	check(not mgr.save_auto("waystone"), "전투 중에는 자동저장도 불가")
	p.teleport(p.global_position + Vector2(0, 30))
	mgr._ticks = mgr.interval_ticks() - 1
	await step(5)
	check(StorySave.list().size() == before, "전투 중이면 주기가 돼도 저장하지 않음")
	e.dead = true
	e.queue_free()
	await step(3)
	check(StorySave.list().size() == before + 1, "전투가 끝나면 미뤄 둔 자동저장")
	Debug.god_mode = false


func test_manual_save_and_load() -> void:
	var mgr: StorySaveManager = main.saves
	var p := _player()
	p.teleport(LevelMap.cell_center(main.run.level.map.section_cells[2] + Vector2i(1, 0)))
	await step(3)
	p.health.current = 3
	p.ammo.set_current(7)
	Story.inventory.add("skill_blink")
	Story.inventory.set_skill(Inventory.SLOT_Q, "blink")
	Story.set_flag("test_flag")
	var where := p.global_position
	check(mgr.save_manual(), "수동 저장")
	var manual: Dictionary = {}
	for d in StorySave.list():
		if d["kind"] == "manual":
			manual = d
	check(not manual.is_empty() and StorySave.latest()["slot"] == "manual", "수동 칸에 저장, 최신 저장이 됨")
	# 상태를 바꾼 뒤 불러오기
	p.teleport(where + Vector2(100, 0))
	p.health.current = 1
	Story.flags.clear()
	main.load_save(manual)
	_use_scripted_input()
	await step(4)
	p = _player()
	check(p.global_position.distance_to(where) < 2.0, "불러오기: 위치 복원")
	check(p.health.current == 3 and p.ammo.current == 7, "불러오기: 체력·탄약 복원 (%d, %d)" % [p.health.current, p.ammo.current])
	check(p.skill.data.id == "blink" and Story.has_flag("test_flag"), "불러오기: 스킬·스토리 진행도 복원")
	check(not main.saves.has_changed(), "불러온 직후엔 변화 없음으로 봄")
	# 근접 구간(3구간, 입장 시 탄약 0) 안에서 저장한 탄약도 그대로 돌아오는지
	p.teleport(LevelMap.cell_center(main.run.level.map.section_cells[3] + Vector2i(1, 0)))
	await step(3)
	Debug.god_mode = true
	for n in get_tree().get_nodes_in_group(Enemy.GROUP):
		if not (n is Golem):
			(n as Enemy).dead = true
			n.queue_free()
	await step(2)
	p.ammo.set_current(5)
	check(mgr.save_manual(), "3구간 안에서 저장")
	main.load_save(StorySave.latest())
	_use_scripted_input()
	await step(4)
	check(_player().ammo.current == 5, "3구간에서 불러와도 탄약이 저장한 값 (%d)" % _player().ammo.current)
	Debug.god_mode = false


func test_respawn_at_last_save() -> void:
	# 프롤로그(연구소 지하)에서는 처음으로 돌아가지 않고 들어와 있던 구역 입구에서 다시 (체크포인트)
	var p := _player()
	var section: int = main.run.level.director.section
	p.teleport(p.global_position + Vector2(30, 0))
	await step(2)
	p.health.current = 1
	Projectile.spawn(main.run.level.projectiles, Team.ENEMY, p.global_position + Vector2(12, 0), Vector2.LEFT, DB.test_turret.projectile)
	await wait_until(func() -> bool: return p.is_dead(), 20)
	check(p.is_dead(), "사망")
	var old_id: int = main.run.get_instance_id()
	await wait_until(func() -> bool: return main.run != null and main.run.get_instance_id() != old_id, DB.game_config.death_restart_delay_ticks + 10)
	_use_scripted_input()
	await step(4)
	p = _player()
	var entrance := LevelMap.cell_center(main.run.level.map.section_cells[section])
	check(main.run.get_instance_id() != old_id and section >= 2 and p.global_position.distance_to(entrance) < 2.0,
		"프롤로그에서 죽으면 들어와 있던 %d구역 입구에서 다시 (체크포인트)" % section)
	var drains: bool = DB.story.prologue.sections[section - 1].drain_ammo
	check(not p.is_dead() and p.health.current == p.health.maximum and (p.ammo.current == 0) == drains,
		"체크포인트: 체력 가득, 탄약은 그 구역 규칙대로 (%d)" % p.ammo.current)
	check(main.run.level.director.section == section, "체크포인트: 그 구역 안내가 다시 나옴")


func test_menus() -> void:
	# 일시정지 메뉴
	check(StoryPauseMenu.ITEMS.has("저장") and StoryPauseMenu.ITEMS.has("불러오기") and StoryPauseMenu.ITEMS.has("타이틀로"), "일시정지 메뉴에 저장·불러오기·타이틀로")
	main.run.set_paused(true)
	await get_tree().process_frame
	check(main.pause_menu.is_showing(), "일시정지 → 메뉴")
	var before := int(StorySave.latest()["seq"])
	main.pause_menu.activate(StoryPauseMenu.Item.SAVE)
	check(int(StorySave.latest()["seq"]) == before + 1 and StorySave.latest()["kind"] == "manual", "메뉴의 저장 → 수동 저장")
	main.pause_menu.activate(StoryPauseMenu.Item.LOAD)
	check(main.save_list.is_open and main.save_list.saves.size() == StorySave.list().size(), "메뉴의 불러오기 → 저장 목록")
	check(int(main.save_list.saves[0]["seq"]) == int(StorySave.latest()["seq"]), "목록 맨 위가 최신")
	main.save_list.close()
	main.pause_menu.activate(StoryPauseMenu.Item.RESUME)
	check(not get_tree().paused and not main.pause_menu.is_showing(), "계속하기")
	main.run.set_paused(true)
	# 설정 창의 조작 방식: 누를 때마다 자동 → 터치 → 키보드 (터치 버튼이 바로 붙고 떨어진다)
	var mode_before := Settings.touch_mode
	Settings.set_touch_mode("auto")
	main.pause_menu.activate(StoryPauseMenu.Item.SETTINGS)
	var panel: SettingsPanel = main.pause_menu.settings_panel
	panel.activate(panel.row_controls())
	await get_tree().process_frame
	var has_mouse_shoot := InputMap.action_get_events(&"shoot").any(func(e: InputEvent) -> bool: return e is InputEventMouseButton)
	check(Settings.touch_mode == "touch" and TouchControls.instance != null and not has_mouse_shoot
		and panel.row_text(panel.row_controls()).contains("터치"), "설정의 조작 → 터치: 터치 버튼이 나옴")
	panel.activate(panel.row_controls())
	await get_tree().process_frame
	has_mouse_shoot = InputMap.action_get_events(&"shoot").any(func(e: InputEvent) -> bool: return e is InputEventMouseButton)
	check(Settings.touch_mode == "keyboard" and TouchControls.instance == null and has_mouse_shoot, "조작 → 키보드: 터치 버튼이 사라지고 마우스 사격이 돌아옴")
	panel.activate(panel.row_controls())
	check(Settings.touch_mode == "auto" and panel.row_text(panel.row_controls()).contains("자동 (키보드)"), "조작 → 자동 (PC 는 키보드)")
	panel.close()
	Settings.set_touch_mode(mode_before)
	main.pause_menu.activate(StoryPauseMenu.Item.TITLE)
	await get_tree().process_frame
	check(main.title.is_showing() and main.run == null and not main.pause_menu.is_showing() and not get_tree().paused, "타이틀로")
	# 타이틀의 이어하기
	check(main.title.can_continue and main.title.selected == StoryTitleScreen.Item.CONTINUE, "저장이 있으면 이어하기 가능")
	main.title.activate(StoryTitleScreen.Item.CONTINUE)
	check(main.save_list.is_open and main.save_list.selected == 0, "이어하기 → 저장 목록 (최신이 골라져 있음)")
	main.save_list.confirm()
	_use_scripted_input()
	await step(4)
	check(main.run != null and not main.title.is_showing() and not main.save_list.is_open, "목록에서 고르면 그 저장으로 시작")
	main.queue_free()
	PlayerInput.source = ScriptedInputSource.new()
	await step(2)
