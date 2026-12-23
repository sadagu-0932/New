extends TestBase
## S1: 스토리판 분리 — 타이틀, 프롤로그(튜토리얼) 스토리화, 스피드런 기능 제거.
## 이 묶음은 story_mode 가 켜진 채로 돈다 (test_runner 가 묶음마다 맞춰 준다).

var _prologue_finished: int = 0
var _demo_finished: int = 0
var _stories: Array[String] = []


func run_all() -> void:
	print("\n[S1] 스토리판 분리·프롤로그")
	Events.prologue_finished.connect(func() -> void: _prologue_finished += 1)
	Events.demo_finished.connect(func() -> void: _demo_finished += 1)
	Events.story_triggered.connect(func(id: String) -> void: _stories.append(id))
	test_config()
	test_texts()
	await test_title()
	test_updater()
	test_dev_reset()
	await test_name_entry()
	await test_story_triggers_and_log()
	await test_pass_conditions()
	await test_prologue_reload()
	await test_no_instant_restart()
	await test_skill_change_outside_combat()
	await test_prologue_ending()
	await test_main_flow()


func test_config() -> void:
	check(DB.game_config.story_mode and Game.is_story_mode(), "스토리판 플래그 켜짐 (data/game_config.tres)")
	var app_name := String(ProjectSettings.get_setting("application/config/name", ""))
	check(app_name == "각인", "게임 이름 '각인' (스피드런판 demo 와 다름): %s" % app_name)
	check(OS.get_user_data_dir().get_file() == "demo-story", "저장 폴더는 예전 이름 그대로 (이름을 바꿔도 저장이 이어짐): %s" % OS.get_user_data_dir())
	var names: Array = []
	for entry: Array in Settings.REBINDABLE:
		names.append(entry[0])
	check(not names.has(&"restart"), "키 설정 목록에 재시작 없음")


func test_texts() -> void:
	var forbidden := ["처형", "은신", "돌진 베기", "재패링", "콤보", "연속"]
	var texts: Array[String] = [DB.story.text_climb, DB.story.skill_locked_notice, DB.story.prologue.pre_start_hint]
	for sd: TutorialSectionData in DB.story.prologue.sections:
		texts.append(sd.hint)
		texts.append(sd.sign_text)
		check(DB.story.lines.has(sd.story_id), "구간 트리거 %s 에 제어 기록 글 있음" % sd.story_id)
		check(sd.hint.begins_with("[명령]"), "안내 문구가 제어 명령 말투: %s" % sd.hint)
	for id: String in DB.story.lines:
		for line: String in DB.story.lines[id]:
			texts.append(line)
	var bad: Array[String] = []
	for t in texts:
		for w: String in forbidden:
			if t.contains(w):
				bad.append("%s ← %s" % [t, w])
	check(bad.is_empty(), "스토리판 글에도 숨은 테크 단어 없음 %s" % [bad])
	# 글이 화면 폭(320px)을 넘지 않는지
	var label := UiText.make_label()
	var font := label.get_theme_font(&"font")
	var too_wide: Array[String] = []
	for t in texts:
		for row in t.split("\n"):
			if font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.SIZE_SMALL).x > 316.0:
				too_wide.append(row)
	label.free()
	check(too_wide.is_empty(), "글이 화면 폭 안에 들어감 %s" % [too_wide])


func test_title() -> void:
	var title := StoryTitleScreen.new()
	add_child(title)
	await get_tree().process_frame
	var counts := {"new": 0, "cont": 0}
	title.new_game_requested.connect(func() -> void: counts["new"] += 1)
	title.continue_requested.connect(func() -> void: counts["cont"] += 1)
	check(StoryTitleScreen.ITEMS == (["새 게임", "이어하기", "설정", "종료"] as Array[String]), "타이틀 항목: 새 게임 / 이어하기 / 설정 / 종료")
	title.set_visible_screen(true)
	check(title.selected == StoryTitleScreen.Item.NEW_GAME, "저장이 없으면 새 게임에서 시작")
	title._move(1)
	check(title.selected == StoryTitleScreen.Item.SETTINGS, "저장이 없으면 이어하기는 건너뜀")
	title.activate(StoryTitleScreen.Item.CONTINUE)
	check(counts["cont"] == 0, "저장이 없으면 이어하기를 고를 수 없음")
	title.activate(StoryTitleScreen.Item.SETTINGS)
	check(title.settings_panel.is_open, "설정 → 설정 창")
	var panel := title.settings_panel
	check(panel.sliders.row_count() == DB.audio.categories.size() + 1, "설정 창: 마스터 + 소리 종류별 슬라이더")
	var vol_before := Audio.volume()
	var skill_before := Audio.category_volume("skill")
	var left := InputEventAction.new()
	left.action = &"ui_left"
	left.pressed = true
	var down := InputEventAction.new()
	down.action = &"ui_down"
	down.pressed = true
	Audio.set_volume(0.5)
	panel._input(left)
	check(is_equal_approx(Audio.volume(), 0.5 - DB.audio.volume_step), "설정 창 마스터 줄에서 ← → 소리 줄어듦")
	var skill_row := panel.sliders.categories.find("skill")
	for i in skill_row:
		panel._input(down)
	Audio.set_category_volume("skill", 0.5)
	panel._input(left)
	check(is_equal_approx(Audio.category_volume("skill"), 0.5 - DB.audio.volume_step) and is_equal_approx(Audio.volume(), 0.5 - DB.audio.volume_step), "↓ 로 스킬 줄 → ← 는 스킬 소리만 줄임")
	Audio.set_volume(vol_before)
	Audio.set_category_volume("skill", skill_before)
	title.settings_panel.activate(title.settings_panel.row_keys())
	check(title.settings_panel.key_panel.is_open, "설정 창 → 키 설정 창")
	title.settings_panel.key_panel.close()
	title.settings_panel.activate(title.settings_panel.row_back())
	check(not title.settings_panel.is_open, "돌아가기 → 설정 창 닫힘")
	title.activate(StoryTitleScreen.Item.NEW_GAME)
	check(counts["new"] == 1, "새 게임 요청")
	title.can_continue = true
	title.set_visible_screen(true)
	check(title.selected == StoryTitleScreen.Item.CONTINUE, "저장이 있으면 이어하기에서 시작")
	title.activate(StoryTitleScreen.Item.CONTINUE)
	check(counts["cont"] == 1, "이어하기 요청")
	title.queue_free()
	await get_tree().process_frame


## 처음 켤 때 이름 정하기 (타이틀 전, 한 번 정하면 바꿀 수 없음)
## Windows exe 업데이트: 버전 비교와 릴리스 고르기 (네트워크 없이 확인)
func test_updater() -> void:
	check(UpdateChecker.compare("0.10.0", "0.9.1") == 1 and UpdateChecker.compare("0.2.0", "0.2") == 0 and UpdateChecker.compare("0.2.0", "1.0.0") == -1, "버전 비교 (숫자로)")
	check(not UpdateChecker.current_version().is_empty() and UpdateChecker.current_version() != "0.0.0", "지금 버전이 있음 (%s)" % UpdateChecker.current_version())
	check(not UpdateChecker.supported(), "에디터·테스트에서는 업데이트 확인을 하지 않음")
	var asset := {"name": DB.story.update_asset, "browser_download_url": "https://example.invalid/new.exe"}
	var releases := [
		{"tag_name": "latest", "assets": [asset], "html_url": "a"},
		{"tag_name": DB.story.update_tag_prefix + "0.9.0", "assets": [asset], "html_url": "b"},
		{"tag_name": DB.story.update_tag_prefix + "0.10.0", "assets": [asset], "html_url": "c"},
		{"tag_name": DB.story.update_tag_prefix + "0.11.0", "assets": [], "html_url": "d"},
		{"tag_name": DB.story.update_tag_prefix + "0.12.0", "assets": [asset], "html_url": "e", "draft": true},
	]
	var best := UpdateChecker.pick_latest(releases)
	check(best.get("version", "") == "0.10.0" and best.get("page", "") == "c", "스토리판 태그 중 exe 가 붙은 가장 새 릴리스 (스피드런판 latest·초안 제외): %s" % [best])
	check(InputMap.has_action(&"update_game"), "업데이트 키 동작이 있음")


## 개발자 초기화: 비밀번호가 틀리면 아무것도 지우지 않고, 맞으면(여기서는 reset_all 을 바로) 저장·이름·설정을 모두 지운다
func test_dev_reset() -> void:
	var backup := FileAccess.get_file_as_string(Settings.PATH) if FileAccess.file_exists(Settings.PATH) else ""
	var name_before := Settings.player_name
	check(DB.story.dev_reset_hash.length() == 64 and not DB.story.dev_reset_hash.contains("0472"), "비밀번호는 글이 아니라 해시로만 저장")
	var panel := DevResetPanel.new()
	add_child(panel)
	panel.open()
	StorySave.write_manual({})
	check(not panel.submit("1234") and panel.is_open and StorySave.has_any() and Settings.player_name == name_before, "틀린 비밀번호 → 아무것도 안 지움")
	DevResetPanel.reset_all()
	check(not StorySave.has_any() and Settings.player_name.is_empty() and not FileAccess.file_exists(Settings.PATH), "초기화 → 저장·이름·설정 모두 지움")
	panel.queue_free()
	# 테스트 전 설정으로 되돌린다
	if not backup.is_empty():
		var f := FileAccess.open(Settings.PATH, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	Settings.load_settings()
	Settings.player_name = name_before


func test_name_entry() -> void:
	var keep := Settings.player_name
	Settings.player_name = ""
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	await step(2)
	var panel: NameEntryPanel = main.name_panel
	check(panel.is_open and not main.title.is_showing(), "이름이 없으면 타이틀 전에 이름 입력 창")
	check(NameEntryPanel.is_valid("모험가1") and NameEntryPanel.is_valid("Hero") and not NameEntryPanel.is_valid("")
		and not NameEntryPanel.is_valid("가나다라마바사아자") and not NameEntryPanel.is_valid("ㄱㄴ") and not NameEntryPanel.is_valid("a b!"),
		"한글·영문·숫자 1~8글자만")
	panel._edit.text = "a!"
	panel.submit()
	check(not panel.confirming and not panel._error.text.is_empty(), "못 쓰는 이름이면 안내만")
	panel._edit.text = "모험가1"
	panel.submit()
	check(panel.confirming and panel._question.text.contains("모험가1"), "확인 질문: %s" % panel._question.text)
	panel.answer(1)
	check(not panel.confirming and Settings.player_name.is_empty() and panel.is_open, "다시 쓰기 → 입력으로 돌아감")
	panel.submit()
	panel.answer(0)
	await get_tree().process_frame
	check(Settings.player_name == "모험가1" and not panel.is_open and main.title.is_showing() and main.title._name.text.contains("모험가1"),
		"정하면 타이틀로, 타이틀 아래에 이름")
	check(Settings.set_player_name("다른이름") and Settings.player_name == "다른이름", "이름은 고정하지 않음 (다시 정할 수 있음)")
	check(not Settings.set_player_name("  ") and Settings.player_name == "다른이름", "빈 이름은 안 됨")
	check(UiText.fill_name("{name}, 들리나?") == "다른이름, 들리나?", "글 속 {name} 은 이름으로")
	main.queue_free()
	await step(2)
	Settings.player_name = keep
	Settings.save_settings()


func test_story_triggers_and_log() -> void:
	var log_view := DialoguePlayer.new()
	add_child(log_view)
	_stories.clear()
	await new_tutorial_level(DB.story.prologue)
	await step(3)
	check(_stories == (["tutorial_section_1"] as Array[String]), "시작하자마자 1구간 스토리 트리거 발동 %s" % [_stories])
	var first: String = DB.story.lines["tutorial_section_1"][0]
	check(log_view.current_text() == first, "제어 기록 첫 줄 표시: %s" % log_view.current_text())
	var tick := Game.tick
	await step(DB.story.line_ticks + 40)
	check(Game.tick > tick, "글이 떠 있어도 게임은 멈추지 않음")
	check(log_view.current_text() == DB.story.lines["tutorial_section_1"][1], "다음 줄로 넘어감: %s" % log_view.current_text())
	Debug.god_mode = true
	level.player.teleport(LevelMap.cell_center(level.map.section_cells[3]))
	await step(3)
	check(_stories.has("tutorial_section_3"), "구간 입구에 가면 그 구간 트리거 발동")
	Debug.god_mode = false
	log_view.queue_free()


func _start_run() -> RunController:
	if level != null:
		level.queue_free()
		level = null
		await step(1)
	input = ScriptedInputSource.new()
	PlayerInput.source = input
	var setup := RunSetup.from_config(DB.game_config)
	setup.tutorial = DB.story.prologue
	var run := RunController.new(setup)
	add_child(run)
	await step(1)
	return run


## 하단 안내는 명령 문구만, 통과 조건 줄(남은 수)은 왼쪽 위 목표 자리에 (하단이 화면을 덜 가리게).
## 긴 문구는 줄을 바꿔 화면 안에 들어온다
func test_pass_conditions() -> void:
	var hints := HintDisplay.new()
	add_child(hints)
	var corner := ObjectiveTracker.new()
	add_child(corner)
	var log_view := DialoguePlayer.new()
	add_child(log_view)
	for sd: TutorialSectionData in DB.story.prologue.sections:
		check(not sd.pass_condition.is_empty(), "%s 구간에 통과 조건이 있음" % sd.title)
	await new_tutorial_level(DB.story.prologue)
	await step(2)
	var d := level.director
	await get_tree().process_frame
	check(corner.current_text().contains(DB.story.prologue.sections[0].pass_condition) and not hints.current_text().contains(DB.story.prologue.sections[0].pass_condition)
		and hints._label.get_line_count() == 1, "1구간: 통과 조건은 왼쪽 위 (%s), 하단은 명령 한 줄 (%s)" % [corner.current_text(), hints.current_text()])
	level.player.teleport(LevelMap.cell_center(level.map.section_cells[2] + Vector2i(1, 0)))
	await step(3)
	await get_tree().process_frame
	var total := d.remaining_enemies(2)
	check(total > 0 and corner.current_text().contains("남은 %d" % total), "2구간: 남은 대상 수 표시 (%d): %s" % [total, corner.current_text()])
	var first: Enemy = d.contents(2)["enemies"][0]
	first.dead = true
	Events.enemy_died.emit(first)
	await step(1)
	await get_tree().process_frame
	check(corner.current_text().contains("남은 %d" % (total - 1)), "대상을 쓰러뜨리면 남은 수가 줄어듦: %s" % corner.current_text())
	for e: Variant in d.contents(2)["enemies"]:
		if is_instance_valid(e):
			(e as Enemy).dead = true
	Events.enemy_died.emit(first)
	await step(1)
	await get_tree().process_frame
	check(corner.current_text().contains(DB.story.prologue.pass_done_text), "문이 열리면 통과 줄이 '다음 구역으로'로 바뀜: %s" % corner.current_text())
	# 프롤로그 문구는 모두 한 줄에 들어간다 (단어 하나만 다음 줄로 넘어가 잘려 보이지 않게)
	var too_long: Array[String] = []
	for sd: TutorialSectionData in DB.story.prologue.sections:
		for t: String in [sd.hint, sd.pass_condition.replace("%d", "9"), DB.story.prologue.pass_done_text]:
			Events.hint_changed.emit(t)
			await step(1)
			if hints._label.get_line_count() > 1:
				too_long.append(t)
	check(too_long.is_empty(), "안내·통과 문구가 모두 한 줄에 들어감 %s" % [too_long])
	# 줄바꿈: 화면(320) 안에 들어오고, 제어 기록 글은 안내 문구 위로 비킨다
	Events.hint_changed.emit("[명령] 아주 긴 안내 문구가 한 줄에 다 들어가지 않을 때에도 화면 밖으로 잘리지 않고 다음 줄로 넘어가야 한다\n통과 조건: 시험")
	Events.story_triggered.emit("tutorial_section_2")
	await step(30)
	var rect := hints._label.get_global_rect()
	check(rect.position.x >= 0.0 and rect.end.x <= 320.0 and hints._label.get_line_count() >= 3, "긴 문구는 줄을 바꿔 화면 안에 (%d줄)" % hints._label.get_line_count())
	check(log_view._label.position.y + log_view._label.size.y <= HintDisplay.top_y, "제어 기록 글은 안내 문구 위로 비킴")
	hints.queue_free()
	corner.queue_free()
	log_view.queue_free()
	level.queue_free()
	level = null
	await step(1)


## 프롤로그도 전투 밖에서 탄을 다 쓰면 재장전된다. 근접 구간(탄약 0 으로 시작)에서만 꺼져 있고, 지나면 다시 켜진다
func test_prologue_reload() -> void:
	await new_tutorial_level(DB.story.prologue)
	await step(2)
	var d := level.director
	var p := level.player
	var wait := roundi(DB.story.auto_reload_seconds * 60.0) + 10
	var melee_k := 0
	for i in DB.story.prologue.sections.size():
		if DB.story.prologue.sections[i].no_auto_reload:
			melee_k = i + 1
	check(melee_k > 0 and DB.story.prologue.sections[melee_k - 1].drain_ammo, "근접 구간(탄약 0 으로 시작)만 자동 재장전 없음 (%d구간)" % melee_k)
	for k: int in [1, melee_k, melee_k + 1]:
		# 구간 안의 적이 플레이어를 보지 않게 모두 치운다 (전투 밖)
		for sec: int in d._contents:
			for e: Variant in d.contents(sec)["enemies"]:
				if is_instance_valid(e):
					(e as Enemy).queue_free()
		p.teleport(LevelMap.cell_center(level.map.section_cells[k] + Vector2i(1, 0)))
		await step(3)
		p.ammo.set_current(0)
		await step(wait)
		if k == melee_k:
			check(d.section == k and p.ammo.current == 0, "%d구간(근접): 탄을 다 써도 재장전 안 됨 → 근접으로 되찾기" % k)
		else:
			check(d.section == k and p.ammo.current == p.ammo.maximum, "%d구간: 전투 밖에서 탄을 다 쓰면 재장전 (%d/%d)" % [k, p.ammo.current, p.ammo.maximum])
	level.queue_free()
	level = null
	await step(1)


func test_no_instant_restart() -> void:
	var run := await _start_run()
	var first := run.level
	Input.action_press(&"restart")
	await step(DB.game_config.restart_hold_ticks + 5)
	Input.action_release(&"restart")
	check(run.level == first, "R 을 길게 눌러도 재시작하지 않음")
	check(not PlayerInput.is_recording, "입력 기록(리플레이)을 하지 않음")
	run.queue_free()
	await step(1)


func test_skill_change_outside_combat() -> void:
	var run := await _start_run()
	var p := run.level.player
	await step(3)
	check(get_tree().get_first_node_in_group(StartLine.GROUP) == null, "스토리판 프롤로그에는 출발선이 없음")
	p.teleport(p.global_position + Vector2(120, 0))
	await step(3)
	check(not CombatState.in_combat(get_tree()), "주변에 적이 없으면 전투 중 아님")
	check(run.change_skill(DB.skill_by_id("blink")) and p.skill.data.id == "blink", "시험 중에도 전투 중이 아니면 스킬 변경 가능")
	# 적이 플레이어를 보면 전투 중
	var e := spawn_enemy_in(run.level, "charger_weak", p.global_position + Vector2(40, 0))
	await wait_until(func() -> bool: return e.has_target, 30)
	check(CombatState.in_combat(get_tree()), "적이 플레이어를 보면 전투 중")
	check(not run.change_skill(DB.skill_by_id("mark")) and p.skill.data.id == "blink", "전투 중에는 스킬 변경 불가")
	e.dead = true
	e.queue_free()
	await step(2)
	check(run.change_skill(DB.skill_by_id("mark")), "전투가 끝나면 다시 변경 가능")
	run.queue_free()
	await step(1)


func spawn_enemy_in(lv: Level, key: String, pos: Vector2) -> Enemy:
	level = lv
	var e := spawn_enemy(key, pos)
	level = null
	return e


func test_prologue_ending() -> void:
	SaveData.set_value(GolemCutscene.SAVE_KEY, false)
	await new_tutorial_level(DB.story.prologue)
	Debug.god_mode = true
	level.player.teleport(LevelMap.cell_center(level.map.section_cells[7] + Vector2i(2, 0)))
	await step(2)
	var g: Golem = null
	for n in get_tree().get_nodes_in_group(Enemy.GROUP):
		if n is Golem:
			g = n
	check(g != null and g.mode != Golem.Mode.DORMANT and CombatState.in_combat(get_tree()), "보스방: 골렘이 깨어나면 전투 중")
	var d := g.gd()
	await wait_until(func() -> bool: return g.mode == Golem.Mode.FIGHT, d.intro_ticks + 10)
	g.hp = 1
	var hit := HitInfo.new()
	hit.kind = HitInfo.Kind.REFLECT
	hit.damage = DB.parry.reflect_damage
	hit.team = Team.PLAYER
	g.hurtbox.handler.call(hit)
	await step(2)
	var cut: GolemCutscene = null
	for n in level.props.get_children():
		if n is GolemCutscene:
			cut = n
	check(cut != null, "골렘 격파 → 컷씬")
	var ladder: Ladder = null
	for n in level.props.get_children():
		if n is Ladder:
			ladder = n
	check(ladder != null and not ladder.usable, "골렘 방에 사다리가 미리 걸려 있음 (시험 중에는 못 오름)")
	_prologue_finished = 0
	_demo_finished = 0
	var awakened := [0]
	var on_awake := func() -> void: awakened[0] += 1
	Events.prologue_awakened.connect(on_awake)
	await wait_until(func() -> bool: return cut.step == GolemCutscene.Step.TEXT,
		d.cut_awaken_ticks + d.cut_special_ticks + d.cut_collapse_ticks + d.cut_fade_ticks + 20)
	check(cut._text.text == "" and cut._black.color.a >= 1.0, "암전 → 글자 없이 어둠만 (\"한나절 뒤\" 없음)")
	await step(2)
	var rubble := 0
	for n in level.props.get_children():
		if n is Rubble:
			rubble += 1
	check(not is_instance_valid(g) and rubble > 0, "어둠 속에서 골렘은 떠나고 잔해만 남음")
	var dark_ticks := roundi(DB.story.prologue_dark_seconds * Engine.physics_ticks_per_second)
	var wake_ticks := roundi(DB.story.prologue_wake_seconds * Engine.physics_ticks_per_second)
	await wait_until(func() -> bool: return cut.step == GolemCutscene.Step.WAKE, dark_ticks + 5)
	check(not level.player.is_dead() and level.player.health.current == level.player.health.maximum, "같은 자리에서 깨어남 (체력 회복)")
	await step(wake_ticks / 2)
	var mid: float = cut._black.color.a
	check(mid > 0.1 and mid < 0.9, "화면이 서서히 밝아짐 (%.2f)" % mid)
	await wait_until(func() -> bool: return awakened[0] > 0, wake_ticks + 5)
	await step(1)
	check(awakened[0] == 1 and _prologue_finished == 0 and _demo_finished == 0, "깨어남 알림 (아직 프롤로그는 안 끝남, 기록 화면 없음)")
	check(not is_instance_valid(cut) and not level.player.cutscene_lock, "깨어난 뒤 다시 움직일 수 있음")
	Events.prologue_awakened.disconnect(on_awake)
	# 사다리: StoryMain 이 깨어남 알림을 받아 켠다 (여기서는 직접)
	var climbed := [0]
	var on_climb := func() -> void: climbed[0] += 1
	Events.ladder_climbed.connect(on_climb)
	level.player.teleport(ladder.global_position + Vector2(0, 6))
	input.push(Vector2.ZERO, 1, 0, InputFrame.INTERACT)
	await step(3)
	check(climbed[0] == 0, "깨어나기 전 상태의 사다리는 오를 수 없음")
	ladder.usable = true
	await step(1)
	check(ladder._prompt.visible, "깨어난 뒤 사다리 앞: 오르기 표시")
	input.push(Vector2.ZERO, 1, 0, InputFrame.INTERACT)
	await step(3)
	check(climbed[0] == 1 and level.player.cutscene_lock, "E → 사다리를 오름")
	Events.ladder_climbed.disconnect(on_climb)
	Debug.god_mode = false
	level.queue_free()
	level = null
	await step(1)


func test_main_flow() -> void:
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	await step(2)
	var kinds: Array[String] = []
	for n in main.get_children():
		kinds.append((n.get_script() as Script).get_global_name() if n.get_script() else n.get_class())
	check(kinds.has("StoryTitleScreen") and not kinds.has("TitleScreen"), "스토리판 타이틀 사용")
	var speedrun: Array[String] = []
	for k in ["RunTimer", "ResultScreen", "AdminPanel"]:
		if kinds.has(k):
			speedrun.append(k)
	check(speedrun.is_empty(), "타이머·기록 화면·관리자 창을 만들지 않음 %s" % [speedrun])
	check(main.title.is_showing() and main.run == null, "처음엔 타이틀")
	main.title.activate(StoryTitleScreen.Item.NEW_GAME)
	await step(2)
	check(main.run != null and main.run.level != null and main.run.level.tutorial != null and not main.title.is_showing(), "새 게임 → 프롤로그(튜토리얼) 시작")
	Events.prologue_awakened.emit()
	await step(1)
	var ladder_usable := false
	for n in main.run.level.props.get_children():
		if n is Ladder:
			ladder_usable = (n as Ladder).usable
	check(ladder_usable and Story.has_flag("prologue_awake"), "깨어나면 골렘 방 사다리를 오를 수 있음")
	check(not main.saves.can_save(), "깨어난 뒤 ~ 사다리 전에는 저장하지 않음")
	Events.ladder_climbed.emit()
	await step(roundi(DB.story.ladder_fade_out_seconds * 60.0 * 0.5))
	check(main._fade.color.a > 0.2 and main.run.level.tutorial != null, "사다리 → 화면이 어두워짐 (글자 없음)")
	await wait_until(func() -> bool: return Story.has_flag("prologue_done"), roundi(DB.story.ladder_fade_out_seconds * 60.0) + 30)
	await step(2)
	check(Story.has_flag("prologue_done") and Story.area == DB.story.after_prologue_area, "프롤로그 끝 → 진행도 기록, 다음 지역은 %s" % Story.area)
	check(main._fade.color.a > 0.5, "바깥 세상은 어두운 데서 시작해")
	await step(roundi(DB.story.ladder_fade_in_seconds * 60.0) + 10)
	check(main._fade.color.a <= 0.0, "…서서히 밝아짐")
	check(main.run != null and main.run.level.area != null and main.run.level.area.id == "lab" and main.run.level.area.interior
		and main.run.level.tutorial == null, "사다리 → 연구소 안 (바깥 세상과 따로 떨어진 건물 안)")
	var hatch_near := false
	for n in main.run.level.props.get_children():
		if n is Ladder and n.global_position.distance_to(main.run.level.player.global_position) <= 24.0:
			hatch_near = true
	check(hatch_near, "올라온 승강구 바로 옆에서 시작")
	main.queue_free()
	PlayerInput.source = ScriptedInputSource.new()
	await step(2)
