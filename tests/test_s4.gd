extends TestBase
## S4~S7: 한 장으로 이어진 바깥 세상(연구소·광산촌·숲·골렘 터), 웨이스톤 탑·지도·순간이동, NPC 대화,
## 나무 베기, 골렘 2페이즈·자료 발견, 범위의 끝.

var main: Node
var world: AreaData
var _toasts: Array[String] = []
var _stories: Array[String] = []


func run_all() -> void:
	print("\n[S4~S7] 열린 세계·웨이스톤·지도·NPC·골렘 2페이즈")
	StorySave.clear_all()
	world = DB.area("world")
	Events.toast.connect(func(t: String) -> void: _toasts.append(t))
	Events.story_triggered.connect(func(id: String) -> void: _stories.append(id))
	test_world_data()
	await _boot()
	await test_wake_in_lab()
	await test_loot_and_objective()
	await test_pickups()
	await test_waystone()
	await test_walk_to_village()
	await test_npc_dialogue()
	await test_shop()
	await test_house_interior()
	await test_floating_sticks()
	await test_map_and_teleport()
	await test_forest()
	await test_boss_room_rules()
	await test_golem_phase2()
	await test_document_and_ending()
	await test_chapter1()
	main.queue_free()
	PlayerInput.source = ScriptedInputSource.new()
	await step(2)
	StorySave.clear_all()


func test_world_data() -> void:
	var interiors: Array[String] = []
	for a: AreaData in DB.areas.values():
		if a.interior:
			interiors.append(a.id)
	check(DB.area("prologue") != null and world != null and DB.areas.size() == 2 + interiors.size() and interiors.has("lab") and interiors.size() >= 5,
		"지역 파일: 프롤로그 · 바깥 세상(한 장) · 건물 안 %d곳 %s" % [interiors.size(), interiors])
	# 건물 문마다 그 건물 안 지역이 있고, 안에서 나가면 그 문 바로 아래(바깥)로
	var doors_ok := world.doors.size() == world.prop_cells("d").size() and world.doors.size() == interiors.size()
	for i in world.doors.size():
		var inside := DB.area(world.doors[i].target_area)
		var door_cell: Vector2i = world.prop_cells("d")[i] if i < world.prop_cells("d").size() else Vector2i(-1, -1)
		if inside == null or not inside.interior or inside.outside_cell != door_cell or inside.exits.size() != 1 \
				or inside.exits[0].target_area != "world" or inside.exits[0].target_cell != door_cell + Vector2i.DOWN \
				or not world.level_map().is_floor(door_cell + Vector2i.DOWN) or not world.level_map().is_wall(door_cell + Vector2i.UP):
			doors_ok = false
	check(doors_ok, "건물 문 %d개 ↔ 건물 안 지역 (안에서 나가면 그 문 바로 아래)" % world.doors.size())
	var m := world.level_map()
	check(m.width == m.height and m.width >= 120, "세상은 넓은 정사각형 (%d×%d칸)" % [m.width, m.height])
	check(world.groups().size() == 10 and world.zones.size() >= 40, "지역 묶음 10개, 그 안의 작은 지역 %d개" % world.zones.size())
	var per_group_ok := true
	for g: String in world.groups():
		if world.zones_in_group(g).size() < 3:
			per_group_ok = false
	check(per_group_ok, "묶음마다 작은 지역이 여럿")
	var named: Array[String] = []
	for z in world.zones:
		if not z.display_name.is_empty():
			named.append(z.id)
	var names := {}
	for z in world.zones:
		names[z.display_name] = true
	check(named.size() == world.zones.size() and names.size() == world.zones.size() and names.has("연구소") and names.has("마석 광산촌") and names.has("골렘 터"),
		"작은 지역마다 서로 다른 이름이 있음 (연구소·마석 광산촌·골렘 터 …)")
	# 지역은 네모가 아니다: 지역마다 칸을 세어, 그 칸들을 감싸는 네모보다 훨씬 적은지 본다
	var counts := {}
	var boxes := {}
	for y in m.height:
		for x in m.width:
			var z := world.zone_at(Vector2i(x, y))
			if z == null:
				continue
			counts[z.id] = int(counts.get(z.id, 0)) + 1
			var box: Rect2i = boxes.get(z.id, Rect2i(x, y, 1, 1))
			boxes[z.id] = box.expand(Vector2i(x, y)).expand(Vector2i(x + 1, y + 1))
	check(counts.size() == world.zones.size(), "모든 칸이 어느 한 지역에 들어 있고, 빈 지역이 없음 (%d)" % counts.size())
	var irregular := 0
	for id: String in counts:
		if float(counts[id]) < float((boxes[id] as Rect2i).get_area()) * 0.9:
			irregular += 1
	check(irregular >= world.zones.size() * 3 / 4, "지역 모양이 네모로 딱 떨어지지 않음 (구불구불한 지역 %d개)" % irregular)
	# 연구소는 한가운데
	var lab_pos := world.landmark("lab_pos")
	var lab_center := Vector2(lab_pos) + Vector2(world.landmark("lab_size")) * 0.5
	check(lab_center.distance_to(Vector2(m.width, m.height) * 0.5) < 4.0 and world.zone_at(m.spawn_cell).id == "lab", "출발하는 연구소가 세상 한가운데")
	check(world.zone("lab").revealed_at_start and not world.zone("village").revealed_at_start, "연구소 지역만 처음부터 지도에 밝혀져 있음")
	check(world.prop_cells("E").size() == world.exits.size() and world.prop_cells("Y").size() == world.waystones.size()
		and world.prop_cells("$").size() == world.pickups.size() and world.prop_cells("N").size() == world.npcs.size()
		and world.prop_cells("I").size() == world.signs.size(), "맵의 소품 수 = 지역 데이터 수")
	check(world.exits.is_empty(), "화면이 바뀌는 출입구는 없음 (골렘까지 잡으면 TO BE CONTINUED)")
	# 골렘 이야기는 전부 연구소 가까이에 모여 있고, 나머지 넓은 땅은 다음 이야기용으로 남겨 둔다
	var lab_c := Vector2(world.landmark("lab_pos")) + Vector2(world.landmark("lab_size")) * 0.5
	var near := float(m.width) * 0.28
	check(Vector2(world.landmark("village_center")).distance_to(lab_c) < near and Vector2(world.landmark("lair_gate")).distance_to(lab_c) < near,
		"광산촌·골렘 터가 연구소 가까이에 (세상 한 변의 28%% 안, %.0f · %.0f칸)" % [Vector2(world.landmark("village_center")).distance_to(lab_c), Vector2(world.landmark("lair_gate")).distance_to(lab_c)])
	# 철길은 직각으로 꺾이지 않고 비스듬히(지그재그로) 이어진다: 가로·세로로 곧게 뻗은 구간이 짧다
	var rail: Array[Vector2i] = []
	for y in m.height:
		for x in m.width:
			if world.ground_at(Vector2i(x, y)) == "r":
				rail.append(Vector2i(x, y))
	var longest := 0
	for c in rail:
		var run := 0
		while world.ground_at(c + Vector2i(run + 1, 0)) == "r" and world.ground_at(c + Vector2i(run + 1, 1)) != "r" and world.ground_at(c + Vector2i(run + 1, -1)) != "r":
			run += 1
		longest = maxi(longest, run)
	check(longest < 14, "철길이 비스듬히 이어짐 (곧게 뻗은 가장 긴 구간 %d칸)" % longest)
	var sprites := {}
	for n in world.npcs:
		sprites[String(n.sprite)] = true
	check(sprites.size() == world.npcs.size() and sprites.has("npc_miner") and sprites.has("npc_child"), "주민마다 특징에 맞는 그림 %s" % [sprites.keys()])
	for name: String in sprites:
		check(DB.theme.load_sheet("story_props").has_animation(StringName(name)) or DB.theme.load_sheet("villagers").has_animation(StringName(name)), "주민 그림 %s 있음" % name)
	# 길: 철길만 뚫려 있고, 쓰러진 나무 길은 나무를 베어야 한다
	var walk := _flood(m, false, false)
	check(walk.has(world.landmark("village_gate")), "연구소에서 철길을 따라 광산촌까지 걸어서 닿음")
	check(not _flood(m, false, true).has(world.landmark("village_gate")), "연구소 둘레는 숲으로 막혀 있고 철길이 유일하게 뚫린 길")
	check(walk.has(world.landmark("trail_before_block_0")) and not walk.has(world.landmark("trail_after_block_0")), "쓰러진 나무 길은 나무가 막고 있어 베어야 지나감")
	check(_flood(m, true, false).has(world.landmark("lair_gate")), "나무를 베면 골렘 터까지 닿음")
	var rail_cells := 0
	var trail_cells := 0
	for y in m.height:
		for x in m.width:
			var g := world.ground_at(Vector2i(x, y))
			rail_cells += 1 if g == "r" else 0
			trail_cells += 1 if g == "t" else 0
	check(rail_cells > 20 and world.ground_at(world.landmark("rail_mid")) == "r", "연구소와 광산촌은 철길로 이어짐 (%d칸)" % rail_cells)
	check(trail_cells > 60, "광산촌에서 골렘 터까지 쓰러진 나무 길 (%d칸)" % trail_cells)
	check(world.boss_room_rect.has_point(world.prop_cells("Z")[0]) and world.zone_at(world.prop_cells("Z")[0]).id == "golem_lair" and world.zone("golem_lair").group == "golem", "골렘은 쓰러진 숲 묶음의 골렘 터 안에")
	var ways: Array[String] = []
	for w in world.waystones:
		ways.append(w.id)
	ways.sort()
	check(ways.size() == 10 and ways.has("lab_exit") and ways.has("village") and ways.has("boss_gate"), "지역마다 지도를 여는 탑이 하나씩 (10개) %s" % [ways])
	var tower_zones := {}
	var tower_cells := world.prop_cells("Y")
	for cell in tower_cells:
		tower_zones[world.zone_at(cell).group] = true
	check(tower_zones.size() == 10, "탑은 묶음마다 하나씩 흩어져 있음")
	# 땅 모습이 여러 가지: 숲·물·바위·흙길이 다 있다
	var kinds := {}
	var water := 0
	var open_land := 0
	for y in m.height:
		for x in m.width:
			kinds[world.ground_at(Vector2i(x, y))] = true
			water += 1 if m.is_pit(Vector2i(x, y)) else 0
			open_land += 1 if m.is_floor(Vector2i(x, y)) else 0
	check(kinds.has("w") and kinds.has("m") and kinds.has("p") and kinds.has("g"), "지형이 섞여 있음: 숲·물·바위·흙길 %s" % [kinds.keys()])
	check(water > 300 and float(open_land) / float(m.width * m.height) > 0.35, "호수가 있고, 온통 숲이 아니라 트인 땅이 넓음 (물 %d칸, 트인 땅 %d%%)" % [water, open_land * 100 / (m.width * m.height)])
	# 마을은 작고 둥그스름하다: 흙바닥이 네모를 꽉 채우지 않는다
	var dirt := 0
	var dirt_box := Rect2i(world.landmark("village_center"), Vector2i.ONE)
	for y in m.height:
		for x in m.width:
			if world.ground_at(Vector2i(x, y)) == "v":
				dirt += 1
				dirt_box = dirt_box.expand(Vector2i(x, y)).expand(Vector2i(x + 1, y + 1))
	var fill := float(dirt) / float(dirt_box.get_area())
	check(fill > 0.6 and fill < 0.9 and dirt_box.size.x < 40, "광산촌은 작고 둥그스름함 (가로 %d칸, 네모의 %d%% 를 채움)" % [dirt_box.size.x, int(fill * 100)])
	for contents: String in world.pickups:
		var parsed := Chest.parse(contents)
		check(not parsed.is_empty() and parsed.size() == contents.split(",").size(), "상자 %s 의 아이템이 모두 있는 아이템" % contents)
	check(world.signs.any(func(t: String) -> bool: return t.contains("근접") and t.contains("벨 수")), "쓰러진 나무 길에서 나무를 벨 수 있다는 것을 알려줌 (표지판)")
	var forbidden := ["처형", "은신", "돌진 베기", "재패링", "콤보", "연속"]
	var bad: Array[String] = []
	var texts: Array[String] = []
	texts.append_array(world.signs)
	for n in world.npcs:
		texts.append_array(n.lines)
		texts.append_array(n.alt_lines)
	for t in texts:
		for word: String in forbidden:
			if t.contains(word):
				bad.append(t)
	check(bad.is_empty(), "글·대사에 숨은 테크 단어 없음 %s" % [bad])
	var only_known := true
	var enemy_in_village := false
	var vil := Rect2i(world.landmark("village_pos"), world.landmark("village_size"))
	for entry: Dictionary in m.props:
		if not Level.SPAWNS.has(entry["char"]):
			only_known = false
		if "CcSBZ".contains(entry["char"]) and vil.has_point(entry["cell"]):
			enemy_in_village = true
	check(only_known, "맵은 기존 적 글자(C c S B Z)와 스토리 소품만 사용 (새 적 없음)")
	check(not enemy_in_village and world.npcs.size() >= 3, "광산촌: 주민 있고 적 없음")
	for name: String in world.tilesets():
		check(DB.theme.load_json(name).has("tiles"), "타일 그림 %s" % name)
	for z in world.zones:
		for key: String in z.enemy_overrides.values():
			check(DB.enemies.has(key), "%s: 적 수치 %s 있음" % [z.id, key])
	var forest_charger := DB.enemies["charger_forest"] as EnemyData
	check(forest_charger.get_script() == (DB.enemies["charger"] as EnemyData).get_script() and forest_charger.max_hp != (DB.enemies["charger"] as EnemyData).max_hp,
		"지역별 적 차이는 같은 종류의 수치(data)로만")


## 시작점에서 걸어서 닿는 칸들. chop = 나무(벨 수 있는 벽)를 지나갈 수 있다고 치는지, no_rail = 철길을 막았다고 치는지
func _flood(m: LevelMap, chop: bool, no_rail: bool) -> Dictionary:
	var seen := {m.spawn_cell: true}
	var queue: Array[Vector2i] = [m.spawn_cell]
	var blocked := "RNY~"
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var n := c + d
			if seen.has(n) or n.x < 1 or n.y < 1 or n.x >= m.width - 1 or n.y >= m.height - 1:
				continue
			var ch := m.char_at(n)
			if blocked.contains(ch) or (ch == "#" and not (chop and world.breakable_at(n))) or (no_rail and world.ground_at(n) == "r"):
				continue
			seen[n] = true
			queue.append(n)
	return seen


func _boot() -> void:
	if level != null:
		level.queue_free()
		level = null
	main = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	await step(2)
	main.start_new_game()
	_scripted()
	await step(2)


func _scripted() -> void:
	input = ScriptedInputSource.new()
	PlayerInput.source = input


func _p() -> Player:
	return main.run.level.player


func _lv() -> Level:
	return main.run.level


func _props(type: Variant) -> Array:
	var out: Array = []
	for n in _lv().props.get_children():
		if is_instance_of(n, type) and not n.is_queued_for_deletion():
			out.append(n)
	return out


func _zone() -> String:
	return _lv().area_director.zone_id


func _kill_enemies() -> void:
	for n in get_tree().get_nodes_in_group(Enemy.GROUP):
		if not (n is Golem):
			(n as Enemy).dead = true
			n.queue_free()


func _waystone(id: String) -> Waystone:
	for n in _props(Waystone):
		if (n as Waystone).data.id == id:
			return n
	return null


func _mark(mark: String, offset: Vector2i = Vector2i.ZERO) -> Vector2:
	return LevelMap.cell_center(world.landmark(mark) + offset)


func test_wake_in_lab() -> void:
	_stories.clear()
	Events.prologue_finished.emit()
	_scripted()
	await step(3)
	var lab := DB.area("lab")
	check(Story.area == "lab" and _lv().area == lab and lab.interior and lab.outside_area == "world",
		"프롤로그 뒤 연구소 안에서 깨어남 (바깥 세상과 따로 떨어진 건물 안)")
	check(_stories.has("lab_wake"), "깨어나는 글이 흘러감")
	check(Story.inventory.skill2_unlocked(), "튜토리얼이 끝나면 스킬 칸이 하나 더 열림")
	check(StorySave.latest()["state"]["story"]["area"] == "lab" and StorySave.latest()["state"]["place"] == "연구소",
		"깨어난 자리에서 자동저장 (저장 목록에는 장소 이름)")
	check(_props(Rubble).size() > 0, "부서진 벽의 잔해가 있음")
	check(_lv().nature == null, "건물 안은 방만 (바깥의 나무·구름 그림자 없음)")
	# 목표: 연구소 밖으로 — 골렘이 부순 벽(나가는 곳)을 가리킨다
	var tracker := _tracker()
	await get_tree().process_frame
	check(tracker.current() != null and tracker.current().id == "leave_lab" and tracker._target != null
		and (tracker._target as Vector2).distance_to(LevelMap.cell_center(lab.landmark("exit"))) < 1.0,
		"목표: 연구소 밖으로 — 부서진 벽을 가리킴 (%s)" % tracker.current_text())
	Debug.god_mode = true
	_kill_enemies()
	await step(2)
	# 부서진 벽(E)으로 걸어 나가면 화면이 어두워졌다가 바깥 마당의 연구소 문 앞에서 밝아진다
	var lv := _lv()
	# 출입구 칸에 서면 "E 나가기" — 서 있기만 해서는 나가지 않고, E 를 눌러야 나간다
	_p().teleport(LevelMap.cell_center(lab.landmark("exit")))
	await step(10)
	var exit_node: AreaExit = _props(AreaExit)[0]
	check(_lv() == lv and exit_node._prompt.visible and exit_node._prompt.text.contains("나가기"), "출입구에 서면 '나가기' 표시 (서 있기만 해서는 안 나감)")
	input.push(Vector2.ZERO, 1, 0, InputFrame.INTERACT)
	await wait_until(func() -> bool: return _lv() != lv and _lv() != null and _lv().area == world, 120)
	_scripted()
	await step(roundi(DB.story.door_fade_in_seconds * 60.0) + 4)
	var door := world.landmark("lab_door")
	check(Story.area == "world" and _lv().area == world and _p().global_position.distance_to(LevelMap.cell_center(door + Vector2i.DOWN)) < 2.0
		and main._fade.color.a <= 0.0, "부서진 벽으로 나가면 바깥 마당 — 연구소 문 바로 아래에서 밝아짐")
	check(_zone() == "lab" and tracker.current() != null and tracker.current().id == "village",
		"밖에 나오면 다음 목표 (%s)" % [tracker.current_text()])
	# 문 앞에서 위로 밀기만 해서는 들어가지 않는다 → E 를 누르면 다시 연구소 안 — 부서진 벽 앞에 선다
	lv = _lv()
	input.push(Vector2.UP, 20)
	await step(24)
	check(_lv() == lv, "문 앞에서 밀기만 해서는 들어가지 않음")
	input.push(Vector2.ZERO, 1, 0, InputFrame.INTERACT)
	await wait_until(func() -> bool: return _lv() != lv and _lv() != null and _lv().area == lab, 120)
	_scripted()
	check(Story.area == "lab" and _p().global_position.distance_to(lab.spawn_position(1)) < 4.0, "문 앞에서 E → 다시 연구소 안 (부서진 벽 앞)")
	main.travel("world", 0)
	_scripted()
	await step(3)
	# 칸마다 그 땅의 타일 그림을 고른다 (바닥 무늬는 풀밭을 같이 쓰고 마을 흙·흙길은 이중 격자가 덮어도, 고른 그림은 땅마다 다르다)
	var kinds := {}
	for cell: Vector2i in [world.level_map().spawn_cell, world.landmark("village_center"), Vector2i(1, 1),
			world.landmark("rail_mid"), world.landmark("trail_before_block_0")]:
		kinds[String(LevelBuilder.set_info(_lv().tiles, cell).get("name", ""))] = true
	kinds.erase("")
	check(kinds.size() == 5, "한 맵 안에서 땅마다 타일 그림이 다름 (연구소 마당·마을·숲·철길·쓰러진 나무 길)")
	check(_lv().nature != null and _lv().tiles.get_node_or_null("terrain_water") != null,
		"바깥 세상은 나무·땅 경계를 따로 그린다 (NatureRenderer · 이중 격자)")
	_kill_enemies()
	await step(2)


func _tracker() -> ObjectiveTracker:
	return main.get_children().filter(func(n: Node) -> bool: return n is ObjectiveTracker)[0] as ObjectiveTracker


func test_pickups() -> void:
	# 맵에 놓아 둔 획득물은 상자: 열기 전에는 무엇이 들었는지 보이지 않고, E 로 열면 든 것이 들어온다
	check(world.pickups.size() >= 30 and world.prop_cells("$").size() == world.pickups.size(), "상자가 세상 곳곳에 놓여 있음 (%d개)" % world.pickups.size())
	var lab := DB.area("lab")
	main.travel("lab", 0)
	_scripted()
	await step(3)
	var gun_chest: Chest = null
	var memo_chest: Chest = null
	for n in _props(Chest):
		if (n as Chest).contents.contains("skill_blink"):
			gun_chest = n
		elif (n as Chest).contents.contains("lab_memo"):
			memo_chest = n
	check(gun_chest != null and memo_chest != null and _props(Chest).size() == lab.pickups.size(), "연구소 안에도 상자 (%d개)" % _props(Chest).size())
	check(_props(ItemPickup).is_empty(), "땅에 그냥 놓인 획득물은 없음 (전부 상자)")
	_p().teleport(gun_chest.global_position + Vector2(0, 12))
	await step(3)
	check(gun_chest._prompt.visible and gun_chest._prompt.text.contains("열기") and not gun_chest._prompt.text.contains("스킬"),
		"가까이 가면 '열기' 표시 (든 것의 이름은 안 보임): %s" % gun_chest._prompt.text)
	input.push(Vector2.ZERO, 1, 0, InputFrame.INTERACT)
	await step(2)
	check(gun_chest.is_opened() and Story.inventory.owned_skills.has("blink") and Story.inventory.has("ammo_cell"),
		"E 로 열면 든 것이 인벤토리에 들어감 (연구소 상자의 스킬은 바로 익힘)")
	check(Story.inventory.skill_ids[Inventory.SLOT_F] == "blink", "빈 F 칸이 있으면 새로 익힌 스킬이 바로 들어감")
	var popups: Array[String] = []
	for n in _lv().effects.get_children():
		if n is FloatText:
			popups.append((n as FloatText)._label.text)
	check(popups.any(func(t: String) -> bool: return t.contains(DB.item("skill_blink").display_name)), "머리 위에 획득 알림 %s" % [popups])
	memo_chest.open()
	await step(3)
	await get_tree().process_frame
	await get_tree().process_frame
	check(Story.inventory.has("lab_memo") and main.inventory_panel.reading, "자료가 든 상자를 열면 바로 펼쳐 보여줌")
	main.inventory_panel._close_document()
	check(not main.inventory_panel.is_open and Story.has_flag("read:lab_memo") and not get_tree().paused, "닫으면 게임으로, 읽었다는 진행도 기록")
	main.load_save(StorySave.latest())
	Story.set_flag("pickup:lab:%d" % lab.pickups.find(gun_chest.contents))
	main.travel("lab", 0)
	_scripted()
	await step(3)
	var reopened := 0
	for n in _props(Chest):
		if (n as Chest).is_opened():
			reopened += 1
	check(reopened >= 1, "한 번 연 상자는 열린 채로 남음 (다시 열 수 없음)")
	main.travel("world", 0)
	_scripted()
	await step(3)
	_kill_enemies()
	await step(2)


## 적이 떨어뜨리는 수집품 · 지금 할 일(목표) 표시
func test_loot_and_objective() -> void:
	# 목표: 연구소 밖에 나오면 광산촌으로, 화면 밖 목표는 가장자리 화살표가 가리킨다
	var tracker := _tracker()
	await get_tree().process_frame
	check(tracker.current() != null and tracker.current().id == "village" and not tracker.current_text().is_empty(),
		"연구소 밖에 나오면 목표: %s" % tracker.current_text())
	# 길을 건너뛰어 광산촌 입구로 바로 가도 목표가 앞으로 넘어간다 (연구소 밖 → 광산촌 → 쓰러진 나무 길)
	_p().teleport(LevelMap.cell_center(world.landmark("village_gate")))
	await get_tree().process_frame
	await get_tree().process_frame
	check(tracker.current() != null and tracker.current().id == "trail", "길을 건너뛰어도 목표가 따라감 (%s)" % [tracker.current().id if tracker.current() else "없음"])
	# 수집품: 바깥 세상에서 쓰러진 적이 떨어뜨리고, 가까이 가면 끌려와 들어온다
	var horn_before := Story.inventory.count("charger_horn")
	var drop := ItemPickup.new()
	drop.item_id = "charger_horn"
	drop.loot = true
	drop.position = _p().position + Vector2(20, 0)
	_lv().props.add_child(drop)
	await step(30)
	check(Story.inventory.count("charger_horn") == horn_before + 1, "떨어진 수집품은 가까이 가면 끌려와 들어옴")
	var charger_data: EnemyData = DB.enemies["charger"]
	check(charger_data.loot_item == "charger_horn" and charger_data.loot_chance > 0.0, "돌진형은 뿔을 떨어뜨림")
	_p().teleport(LevelMap.cell_center(world.level_map().spawn_cell))
	await step(2)


func test_waystone() -> void:
	Story.waystones.clear()
	var stone := _waystone("lab_exit")
	stone.refresh()
	check(stone != null and not stone.active, "웨이스톤 탑은 처음엔 꺼져 있음")
	var m := world.level_map()
	check(MapPanel.reveal_circles().size() == 1, "처음엔 연구소 둘레의 원 하나만 밝혀져 있음")
	check(MapPanel.is_revealed(m.spawn_cell) and MapPanel.is_revealed(world.landmark("lab_gate"))
		and not MapPanel.is_revealed(world.landmark("village_center")) and not MapPanel.is_revealed(Vector2i(3, 3)),
		"연구소 둘레까지 밝혀지고 마을·먼 땅은 안개")
	# 원: 가운데는 다 밝혀지고 가장자리로 갈수록 점점 흐려진다
	var c0: Vector3 = MapPanel.reveal_circles()[0]
	var center := Vector2(c0.x, c0.y)
	var fade := DB.story.map_reveal_fade
	check(MapPanel.fog_at(center, MapPanel.reveal_circles()) == 0.0 and MapPanel.fog_at(center + Vector2(c0.z + 1.0, 0), MapPanel.reveal_circles()) == 1.0, "원 안은 밝고 원 밖은 안개")
	var mid := MapPanel.fog_at(center + Vector2(c0.z - fade * 0.5, 0), MapPanel.reveal_circles())
	check(mid > 0.2 and mid < 0.8, "원 가장자리는 점점 흐려짐 (%.2f)" % mid)
	var same := absf(MapPanel.fog_at(center + Vector2(c0.z - 3.0, 0), MapPanel.reveal_circles()) - MapPanel.fog_at(center + Vector2(0, c0.z - 3.0), MapPanel.reveal_circles())) < 0.001
	check(same, "완전한 원 (어느 쪽이든 같은 거리에서 같은 진하기)")
	var p := _p()
	p.health.current = 2
	p.ammo.set_current(1)
	var before := int(StorySave.latest()["seq"])
	_toasts.clear()
	_stories.clear()
	Story.flags.erase("tip_teleport")
	p.teleport(stone.global_position + Vector2(0, 10))
	await step(3)
	check(stone.active and Story.waystones == ["lab_exit"], "닿으면 켜짐")
	check(_stories.count("tip_teleport") == 1 and DB.story.lines.has("tip_teleport")
		and Story.has_flag("tip_teleport"), "처음 켠 웨이스톤 → 순간이동 안내가 흘러감")
	check((StorySave.latest()["state"]["story"]["flags"] as Dictionary).has("tip_teleport"), "안내를 본 것이 저장됨 (불러와도 다시 안 뜸)")
	check(UiText.for_device("{map} 지도").begins_with("[%s]" % Settings.key_name(&"map")), "안내의 지도 키 이름")
	check(p.health.current == p.health.maximum and p.ammo.current == p.ammo.maximum, "켜면 회복 (체력·탄약)")
	check(int(StorySave.latest()["seq"]) == before + 1 and StorySave.latest()["kind"] == "auto", "켜면 자동저장")
	check(StorySave.latest()["state"]["story"]["waystones"] == ["lab_exit"], "저장에 켠 웨이스톤이 들어감")
	check(_toasts.has(DB.story.text_waystone_activated % Settings.key_name(&"map")), "알림 (지도 키 안내) %s" % [_toasts])
	var seq := int(StorySave.latest()["seq"])
	await step(5)
	check(int(StorySave.latest()["seq"]) == seq, "이미 켠 탑은 다시 닿아도 변화 없음")
	var block := p.global_position
	p.teleport(stone.global_position + Vector2(0, 12))
	input.push(Vector2.UP, 40)
	await step(41)
	check(_p().global_position.y > stone.global_position.y + 4.0, "탑은 지나갈 수 없는 구조물")
	p.teleport(block)


func test_walk_to_village() -> void:
	# 연구소의 부서진 벽에서 철길을 따라 걸어 나간다: 화면이 바뀌지 않는다
	var p := _p()
	var lv := _lv()
	var gate := world.landmark("lab_gate")
	check(lv.map.is_floor(gate + Vector2i.LEFT) and world.ground_at(gate) == "r", "연구소 동쪽 벽이 뚫려 있고 그 앞에서 철길이 시작됨")
	p.teleport(_mark("lab_gate", Vector2i(-2, 0)))
	await step(2)
	check(_zone() == "lab", "아직 연구소")
	input.push(Vector2.RIGHT, 80)
	await step(81)
	check(p.global_position.x > _mark("lab_gate").x + 30.0 and _lv() == lv and p == _p(), "걸어서 벽 밖 철길로 — 같은 화면 그대로 (레벨·플레이어가 바뀌지 않음)")
	p.health.current = 3
	_toasts.clear()
	_stories.clear()
	p.teleport(_mark("rail_mid"))
	await step(2)
	p.teleport(_mark("village_gate", Vector2i(-1, 0)))
	await step(2)
	input.push(Vector2.RIGHT, 80)
	await step(81)
	check(_zone() == "village" and _lv() == lv, "철길 끝에서 걸어서 광산촌으로 (화면 전환 없음)")
	check(_toasts.has("마석 광산촌") and _stories.has("village_enter"), "지역에 들어서면 이름이 뜨고, 처음이면 글이 흘러감")
	check(p.health.current == 3 and Story.area == "world", "체력 그대로, 같은 세상")


## 상점: 마을 웨이스톤 옆 떠돌이 상인 → 재료를 팔고 소모품을 산다 (은화)
func test_shop() -> void:
	var panel: ShopPanel = main.shop_panel
	var merchant: Npc = null
	for n in _props(Npc):
		if (n as Npc).data.shop:
			merchant = n
	check(merchant != null and merchant.data.sprite == &"npc_merchant" and DB.theme.load_sheet("villagers").has_animation(&"npc_merchant"), "마을에 떠돌이 상인 (상인 그림)")
	_p().teleport(merchant.global_position + Vector2(0, 14))
	# 바로 앞 대화가 끝난 뒤의 잠깐 쉬는 틈이 지나야 말을 걸 수 있다
	await step(DB.story.talk_cooldown_ticks + 3)
	check(merchant._prompt.visible and merchant._prompt.text.contains("상점"), "가까이 가면 '상점' 안내 (%s)" % merchant._prompt.text)
	input.push(Vector2.ZERO, 1, 0, InputFrame.INTERACT)
	await step(3)
	check(panel.is_open and get_tree().paused and not main.dialogue_box.is_open, "E → 상점이 열리고 게임이 멈춤")
	var inv := Story.inventory
	inv.items.erase("coin")
	inv.add("wood", 3)
	inv.add("charger_horn", 1)
	var sells := ShopPanel.sell_list()
	check(sells.has("wood") and sells.has("charger_horn") and not sells.has("coin") and not sells.has("lab_gun") and not sells.has("golem_record"),
		"팔기: 재료·수집품만 (돈·무기·자료 제외) %s" % [sells])
	check(ShopPanel.buy_list() == (["heal_vial", "ammo_cell"] as Array[String]), "사기: 물약·탄창")
	var vials := inv.count("heal_vial")
	check(not panel.buy("heal_vial") and inv.count("heal_vial") == vials and panel.current_notice() == DB.story.shop.text_no_money, "은화가 모자라면 못 삼")
	var horn := DB.item("charger_horn").sell_price
	check(panel.sell("charger_horn") and not inv.has("charger_horn") and ShopPanel.money() == horn, "팔면 은화를 받음 (+%d)" % horn)
	# 키보드: → 팔기 칸, Enter 한 개
	panel.column = 0
	panel.index[1] = ShopPanel.sell_list().find("wood")
	_shop_key(&"move_right")
	check(panel.column == 1 and panel.selected_id() == "wood", "→ 팔기 칸")
	_shop_key(&"menu_confirm")
	check(inv.count("wood") == 2 and ShopPanel.money() == horn + DB.item("wood").sell_price, "Enter → 나무토막 하나 팖")
	inv.add("coin", 30)
	var before := ShopPanel.money()
	_shop_key(&"move_left")
	panel.index[0] = 0
	_shop_key(&"menu_confirm")
	check(inv.count("heal_vial") == vials + 1 and ShopPanel.money() == before - DB.item("heal_vial").buy_price, "Enter → 회복 약병을 은화로 삼")
	_shop_key(&"pause")
	check(not panel.is_open and not get_tree().paused, "Esc → 닫고 다시 진행")
	inv.items.erase("coin")
	await step(DB.story.talk_cooldown_ticks + 2)


func _shop_key(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	main.shop_panel._unhandled_input(ev)


func test_npc_dialogue() -> void:
	var npcs := _props(Npc).filter(func(n: Npc) -> bool: return ["miner", "homeless", "child", "afraid"].has(n.data.id))
	check(npcs.size() == 4, "광산촌 주민 4명 (+ 상인)")
	var npc: Npc = npcs[0]
	var p := _p()
	var box: DialogueBox = main.dialogue_box
	p.teleport(npc.global_position + Vector2(0, 16))
	await step(2)
	check(npc._prompt.visible and npc._prompt.text.contains("대화"), "가까이 가면 대화 안내 (%s)" % npc._prompt.text)
	input.push(Vector2.ZERO, 1, 0, InputFrame.INTERACT)
	await step(2)
	check(box.is_open and box._speaker.text == npc.data.display_name and box._text.text == npc.data.lines[0], "상호작용 키로 대사창: %s" % box._text.text)
	check(p.cutscene_lock, "대화 중에는 주인공이 움직이지 않음")
	var tick := Game.tick
	await step(3)
	check(Game.tick > tick, "대사창이 떠 있어도 게임은 돌아감")
	for i in npc.data.lines.size() - 1:
		box.advance()
	check(box.is_open and box._text.text == npc.data.lines[npc.data.lines.size() - 1], "한 줄씩 넘김")
	box.advance()
	check(not box.is_open and not p.cutscene_lock, "마지막 줄 뒤 닫히고 다시 움직일 수 있음")
	input.push(Vector2.ZERO, 1, 0, InputFrame.INTERACT)
	await step(2)
	check(not box.is_open, "대화가 끝난 직후의 키 입력으로 곧바로 다시 말을 걸지 않음")
	await step(DB.story.talk_cooldown_ticks + 2)
	input.push(Vector2.ZERO, 1, 0, InputFrame.INTERACT)
	await step(2)
	check(box.is_open, "잠시 뒤에는 다시 말을 걸 수 있음")
	box.close()
	Story.set_flag("golem_destroyed")
	var changed := false
	for n in npcs:
		if not (n as Npc).data.alt_lines.is_empty() and (n as Npc).current_lines() == (n as Npc).data.alt_lines:
			changed = true
	check(changed, "스토리 진행에 따라 대사가 바뀜")
	Story.flags.erase("golem_destroyed")
	var label := UiText.make_label()
	var font := label.get_theme_font(&"font")
	label.free()
	var too_long: Array[String] = []
	for n in world.npcs:
		for line: String in n.lines + n.alt_lines:
			if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.SIZE_SMALL).x > 264.0 * 2.0:
				too_long.append(line)
	for id: String in DB.story.lines:
		for line: String in DB.story.lines[id]:
			if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.SIZE_SMALL).x > 316.0:
				too_long.append(line)
	check(too_long.is_empty(), "대사·글이 칸 안에 들어감 %s" % [too_long])


## 터치: 화면 왼쪽을 누르면 그 자리에 이동 스틱, 오른쪽을 누르면 조준 스틱 (떼면 원래 자리로)
func test_floating_sticks() -> void:
	var mode_before := Settings.touch_mode
	Settings.set_touch_mode("touch")
	await get_tree().process_frame
	var tc := TouchControls.instance
	var d := DB.touch
	check(tc != null and tc.mode() == "play", "터치 조작 켜짐 (게임 중)")
	var left := Vector2(100, 90)
	check(tc._on_press(0, left) and tc._move_stick.center == left, "왼쪽을 누르면 그 자리에 이동 스틱")
	tc._on_drag(0, left + Vector2(d.stick_radius, 0))
	check(tc.move_vec.x > 0.9, "끌면 그쪽으로 이동 (%s)" % tc.move_vec)
	var right := Vector2(250, 60)
	check(tc._on_press(1, right) and tc._aim_stick.center == right, "오른쪽을 누르면 그 자리에 조준 스틱")
	tc._on_release(0)
	tc._on_release(1)
	check(tc._move_stick.center == Settings.touch_position("stick:move", d.move_stick_center) and tc.move_vec == Vector2.ZERO,
		"떼면 스틱이 원래 자리로")
	Settings.set_touch_mode(mode_before)
	await get_tree().process_frame
	_scripted()


## 건물 안 (동물의 숲처럼 바깥과 따로 떨어진 공간): 마을 집 문으로 들어가고 나온다
func test_house_interior() -> void:
	var door_cell := world.landmark("house_1_door")
	var inside := DB.area("house_1")
	_p().teleport(LevelMap.cell_center(door_cell + Vector2i.DOWN))
	await step(2)
	var door: Door = null
	for n in _props(Door):
		if (n as Door).data.target_area == "house_1":
			door = n
	check(door != null and not door._prompt.visible, "집 문 (조금 떨어져 있으면 표시 없음)")
	var lv := _lv()
	input.push(Vector2.UP, 5)
	await step(5)
	check(door._prompt.visible and door._prompt.text.contains("들어가기") and _lv() == lv, "문 앞에 서면 '들어가기' 표시: %s" % door._prompt.text)
	input.push(Vector2.UP, 14)
	await step(16)
	check(_lv() == lv and door._prompt.text.begins_with("[%s]" % Settings.key_name(&"interact")), "밀기만 해서는 안 들어감 · '[E] 들어가기'")
	input.push(Vector2.ZERO, 1, 0, InputFrame.INTERACT)
	await wait_until(func() -> bool: return _lv() != lv and _lv() != null and _lv().area == inside, 120)
	_scripted()
	await step(roundi(DB.story.door_fade_in_seconds * 60.0) + 4)
	check(Story.area == "house_1" and _p().global_position.distance_to(inside.spawn_position(0)) < 4.0 and main._fade.color.a <= 0.0,
		"E 를 누르면 그 집 안 — 화면이 어두워졌다가 밝아짐")
	check(_props(Furniture).size() >= 8 and _lv().nature == null and _toasts.has(inside.display_name),
		"집 안: 가구 %d개, 바깥 그림 없음, 장소 이름 알림" % _props(Furniture).size())
	# 가구는 지나갈 수 없다 (침대·식탁·통 …), 깔개는 밟고 지나간다
	var blocking := 0
	var walkable := 0
	for n in _props(Furniture):
		var f := n as Furniture
		if f.blocks():
			blocking += 1
		else:
			walkable += 1
	check(blocking >= 6 and walkable >= 1, "가구는 막고 깔개·의자는 지나감 (막는 것 %d · 지나가는 것 %d)" % [blocking, walkable])
	# 지도는 바깥 세상 지도, 지금 위치는 그 집 문 앞
	check(MapPanel.world() == world, "건물 안에서 여는 지도는 바깥 세상 지도")
	# 아래 출입구(E)로 걸어 나가면 바깥 — 그 집 문 바로 아래
	lv = _lv()
	# 바깥 쪽(아래)으로 밀기만 해서는 나가지 않고 (가장자리는 막혀 있음) E 를 눌러야 나간다
	_p().teleport(LevelMap.cell_center(inside.landmark("exit") + Vector2i.UP))
	input.push(Vector2.DOWN, 30)
	await step(34)
	check(_lv() == lv, "출입구에서 밀기만 해서는 나가지 않음")
	input.push(Vector2.ZERO, 1, 0, InputFrame.INTERACT)
	await wait_until(func() -> bool: return _lv() != lv and _lv() != null and _lv().area == world, 120)
	_scripted()
	await step(roundi(DB.story.door_fade_in_seconds * 60.0) + 4)
	check(Story.area == "world" and _p().global_position.distance_to(LevelMap.cell_center(door_cell + Vector2i.DOWN)) < 4.0,
		"E 로 나가면 바깥 세상 — 그 집 문 바로 아래")
	# 저장된 자리가 지금은 벽 속이면 (예전 저장의 연구소 단지 자리가 지금은 건물 안) 가장 가까운 바닥에서 시작
	var inside_wall := LevelMap.cell_center(world.landmark("lab_door") + Vector2i(0, -3))
	check(world.level_map().is_wall(world.landmark("lab_door") + Vector2i(0, -3)), "연구소 건물 안은 벽")
	main._start_run({"pos": [inside_wall.x, inside_wall.y]})
	_scripted()
	await step(3)
	var at := Vector2i((_p().global_position / LevelMap.TILE_SIZE).floor())
	check(_lv().map.is_floor(at) and _p().global_position.distance_to(inside_wall) < 6.0 * LevelMap.TILE_SIZE,
		"벽 속 자리로 불러오면 가장 가까운 바닥에서 시작 (%s)" % at)


func test_map_and_teleport() -> void:
	var panel: MapPanel = main.map_panel
	var stone := _waystone("village")
	_stories.clear()
	_p().teleport(stone.global_position + Vector2(0, 10))
	await step(3)
	check(not _stories.has("tip_teleport"), "두 번째 웨이스톤부터는 순간이동 안내 없음")
	check(Story.waystones.has("village") and MapPanel.reveal_circles().size() == Story.waystones.size() + 1 and MapPanel.is_revealed(world.landmark("village_center"))
		and MapPanel.revealed_zones().has("village"), "광산촌 탑 → 그 둘레가 둥글게 밝혀짐")
	check(MapPanel.is_revealed(world.landmark("trail_start")), "마을 둘레 숲(길 들머리)까지 밝혀짐")
	# 이웃한 원은 겹쳐서 이어진다: 연구소 원과 광산촌 원 사이 철길 가운데도 밝혀짐
	check(MapPanel.is_revealed(world.landmark("rail_mid")), "연구소 원과 광산촌 원이 자연스럽게 이어짐 (철길 가운데도 밝혀짐)")
	check(panel.open() and get_tree().paused, "지도 열기 (게임 일시정지)")
	check(MapPanel.VIEW == Rect2(0, 0, 320, 180), "지도가 화면 전체")
	var fit_size := MapPanel.world_size()
	check(panel.zoom_index == 0 and fit_size.x <= 320.5 and fit_size.y <= 180.5 and (fit_size.x >= 319.5 or fit_size.y >= 179.5), "열면 세상 전체가 한 화면에 (%s)" % fit_size)
	panel.press_zoom_button(0)
	check(panel.zoom_index == 1, "＋ 단추 → 크게")
	panel.press_zoom_button(0)
	panel.press_zoom_button(1)
	check(panel.zoom_index == 1, "－ 단추 → 작게")
	panel.toggle_whole()
	check(panel.zoom_index == 0, "F(전체 단추) → 세상 전체")
	panel.toggle_whole()
	check(panel.zoom_index == 1, "다시 F → 보던 크기로")
	panel.set_zoom(0)
	check(panel.targets.size() == 2, "순간이동할 수 있는 곳 = 켠 탑 2곳")
	check(MapPanel.zone_label(world.zone("lab")) == "연구소" and MapPanel.zone_label(world.zone("golem_lair")) == ""
		and MapPanel.zone_label(world.zones_in_group("highland")[0]) == "", "가려진 지역은 이름도 가려짐")
	check(panel._fog_old != null and panel._fog_fade > 0.9 and Story.has_flag("map_seen:village"), "새로 밝혀진 곳은 안개가 걷히는 것부터 보여줌")
	# 지명은 가리키는 곳 가까이에 있는 것만 뜬다. 열리지 않은 곳에는 아무 글자도 없다
	panel._use_mouse = false
	panel._fog_fade = 0.0
	var zoom_before: int = panel.zoom_index
	var camera_before: Vector2 = panel.camera
	panel.set_zoom(2)
	var lab_name_pos := MapPanel.world_pos(world.zone_center("lab"))
	panel.center_on(lab_name_pos)
	var near_names: Array = panel.labels_near_pointer().map(func(l: Dictionary) -> String: return l["text"])
	check(near_names.has("연구소"), "가리키는 곳 가까이의 지명이 뜸 %s" % [near_names])
	var far_zone := world.zones_in_group("village")[0]
	check(not near_names.has(far_zone.display_name) or MapPanel.world_pos(world.zone_center(far_zone.id)).distance_to(lab_name_pos) <= DB.story.map_label_radius_px, "먼 곳의 지명은 뜨지 않음")
	var fog_zone := world.zones_in_group("highland")[0]
	panel.center_on(MapPanel.world_pos(world.zone_center(fog_zone.id)))
	panel._refresh()
	check(panel.labels_near_pointer().is_empty() and panel._info.text == "", "아직 열리지 않은 곳에는 아무 글자도 띄우지 않음 (??? 없음)")
	panel.set_zoom(zoom_before)
	panel.camera = camera_before
	panel._fog_fade = 1.0
	for i in 90:
		await get_tree().process_frame
	check(panel._fog_fade < 0.05, "안개가 걷힘")
	var here := MapPanel.world_pos(_p().global_position / LevelMap.TILE_SIZE)
	check(Rect2(panel.camera, MapPanel.VIEW.size).grow(1.0).has_point(here), "지도를 열면 지금 있는 곳이 보임")
	# 휠: 크게/작게. 가장 작게 하면 세상 전체가 한눈에
	var start_zoom: int = panel.zoom_index
	panel.set_zoom(0)
	check(MapPanel.world_size().x <= MapPanel.VIEW.size.x + 0.5 and MapPanel.world_size().y <= MapPanel.VIEW.size.y + 0.5,
		"가장 작게 → 세상 전체가 지도 창 안에 (%.0f×%.0f px)" % [MapPanel.world_size().x, MapPanel.world_size().y])
	var whole := Rect2(panel.camera, MapPanel.VIEW.size).grow(1.0)
	check(whole.has_point(Vector2.ZERO) and whole.has_point(MapPanel.world_size()), "전체 보기에서는 세상의 양 끝이 다 보임")
	panel.set_zoom(99)
	check(panel.zoom_index == MapPanel.zoom_levels().size() - 1 and MapPanel.world_size().x > MapPanel.VIEW.size.x * 2.0, "가장 크게 (한 칸 %.0f px)" % MapPanel.tile_px())
	var anchor := Vector2(40, 30)
	var before_cell := panel.cell_at(anchor)
	panel.set_zoom(panel.zoom_index - 1, anchor)
	check((panel.cell_at(anchor) - before_cell).length() <= 1.5, "휠로 크기를 바꿔도 마우스가 가리키던 곳은 그 자리에")
	panel.set_zoom(start_zoom)
	# 이 아래는 크게 본 지도에서 (열 때는 전체 보기라 끌 곳이 없다): 예전 처음 크기 map_tile_px 단계로
	var levels := MapPanel.zoom_levels()
	panel.set_zoom(levels.find(float(DB.story.map_tile_px)))
	check(MapPanel.tile_px() == float(DB.story.map_tile_px), "크게 보기 (한 칸 %.0f px)" % MapPanel.tile_px())
	# 끌어서 움직이기 (마우스)
	panel.center_on(MapPanel.world_size() * 0.5)
	var cam: Vector2 = panel.camera
	panel._dragging = true
	panel._drag_moved = 10.0
	var drag := InputEventMouseMotion.new()
	drag.relative = Vector2(-20, -10)
	panel._input(drag)
	panel._dragging = false
	check(panel.camera.is_equal_approx(cam + Vector2(20, 10)), "지도를 끌면 따라 움직임")
	# 핀: 빈 곳을 누르면 작은 창 → 핀 꽂기
	var spot := world.landmark("camp_0")
	panel.click_cell(spot)
	check(panel.popup_open and panel.popup_options == ([MapPanel.OPT_PIN, MapPanel.OPT_CANCEL] as Array[String]), "빈 곳을 누르면 핀 꽂기 창")
	panel.choose(1)
	check(not panel.popup_open and Story.pins.is_empty(), "취소하면 아무 일 없음")
	panel.click_cell(spot)
	panel.choose(0)
	check(Story.pins == [[spot.x, spot.y]] and not panel.popup_open, "원하는 자리에 핀을 꽂음 (안개 속에도)")
	panel.click_cell(spot + Vector2i(1, 0))
	check(panel.popup_open and panel.popup_options[0] == MapPanel.OPT_UNPIN, "핀을 누르면 지우기 창")
	panel.choose(0)
	check(Story.pins.is_empty(), "핀 지우기")
	for i in DB.story.map_max_pins:
		Story.pins.append([10 + i * 8, 10])
	panel.click_cell(Vector2i(80, 140))
	check(not panel.popup_open and panel.current_notice() == DB.story.text_pins_full % DB.story.map_max_pins, "핀은 정해진 개수까지")
	Story.pins = [[spot.x, spot.y]]
	# 탑을 누르면 순간이동 창
	var lab_tower: Vector2i = Vector2i.ZERO
	for t in panel.targets:
		if (t["waystone"] as WaystoneData).id == "lab_exit":
			lab_tower = t["cell"]
	# 탑 표시는 작게 있다가, 가리키는 곳이 가까이 오면 커지며 활성화된다
	panel._use_mouse = false
	panel.center_on(MapPanel.world_pos(Vector2(lab_tower) + Vector2(40, 30)))
	panel._refresh()
	check(panel.hovered == -1, "멀리 있으면 탑 표시는 작은 채로")
	panel.center_on(MapPanel.world_pos(Vector2(lab_tower) + Vector2(0.5, 0.5)))
	panel._refresh()
	check(panel.hovered >= 0 and (panel.targets[panel.hovered]["waystone"] as WaystoneData).id == "lab_exit", "탑 그림 위에 올리면 그 탑이 커지며 활성화됨")
	# 탑 그림 바로 옆(몇 px 떨어진 곳)은 아니다: 거의 위에 올려야 한다
	var tower_px := MapPanel.world_pos(Vector2(lab_tower) + Vector2(0.5, 0.5)).round()
	panel.hovered = -1
	panel.center_on(tower_px + Vector2(6, 2))
	panel._refresh()
	check(panel.hovered == -1, "탑 그림에서 몇 px 떨어져 있으면 커지지 않음")
	panel.center_on(tower_px + Vector2(1, -3))
	panel._refresh()
	check(panel.hovered >= 0, "탑 그림 위에 올리면 커짐")
	panel.center_on(tower_px + Vector2(4, -10))
	panel._refresh()
	check(panel.hovered >= 0, "커진 뒤에는 커진 그림 안에 있는 동안 그대로 (떨리지 않게)")
	panel.center_on(tower_px + Vector2(4, -10))
	panel.hovered = -1
	panel._refresh()
	check(panel.hovered == -1, "커지기 전에는 그 자리(커진 그림 범위)로는 커지지 않음")
	panel.click_cell(lab_tower)
	check(panel.popup_open and panel.popup_options[0] == MapPanel.OPT_TELEPORT and panel._popup_title.text == "연구소 탑", "켠 탑을 누르면 순간이동 창 (%s)" % panel._popup_title.text)
	var hp := _p().health.current
	var lv := _lv()
	panel.choose(0)
	await step(3)
	check(not panel.is_open and not get_tree().paused and main.is_teleporting(), "'여기로 순간이동' → 지도가 닫히고 순간이동 연출")
	await wait_until(func() -> bool: return not main.is_teleporting(), 200)
	check(_zone() == "lab", "연구소 탑으로 도착")
	check(_lv() == lv, "같은 세상 안의 순간이동은 화면을 다시 띄우지 않음")
	check(_p().global_position.distance_to(_waystone("lab_exit").global_position) <= LevelMap.TILE_SIZE * 1.5 and _p().health.current == hp, "탑 옆에 도착, 체력 그대로")
	# 핀은 저장된다
	var saved_pins: Array = []
	if main.saves.save_manual():
		saved_pins = StorySave.latest()["state"]["story"]["pins"]
	check(saved_pins.size() == 1 and int(saved_pins[0][0]) == spot.x and int(saved_pins[0][1]) == spot.y, "꽂은 핀은 저장에 들어감")
	# 전투 중에는 불가
	level = _lv()
	var e := spawn_enemy("charger_weak", _p().global_position + Vector2(40, 0))
	level = null
	await wait_until(func() -> bool: return e.has_target, 30)
	panel.open()
	var village_tower: Vector2i = Vector2i.ZERO
	for t in panel.targets:
		if (t["waystone"] as WaystoneData).id == "village":
			village_tower = t["cell"]
	panel.click_cell(village_tower)
	panel.choose(0)
	check(panel.is_open and panel.current_notice() == DB.story.text_cannot_teleport, "전투 중에는 순간이동 불가 + 안내")
	check(not main.teleport("village"), "전투 중 순간이동 요청은 거절")
	panel.close()
	e.dead = true
	e.queue_free()
	await step(2)
	check(not main.teleport("boss_gate"), "켜지 않은 탑으로는 갈 수 없음")
	var start_pos := _p().global_position
	check(main.teleport("village"), "전투가 끝나면 순간이동 가능")
	check(not main.teleport("village") and main.is_teleporting(), "연출 중에는 겹쳐 부를 수 없음")
	await step(3)
	var fx: TeleportFx = null
	for n in _lv().effects.get_children():
		if n is TeleportFx:
			fx = n
	check(fx != null and fx.mode == TeleportFx.Mode.DEPART and _p().cutscene_lock and _p().global_position == start_pos,
		"순간이동: 먼저 발밑 마법진 (그 자리에 멈춤)")
	check(fx._ground != null and fx._ground.get_parent() == _lv().props and fx._ground.get_index() >= 0
		and _lv().props.get_index() < _p().get_index(), "마법진은 주인공보다 아래 층에 그려짐 (주인공이 마법진 위에 섬)")
	var d := DB.story
	await wait_until(func() -> bool: return fx.stage == TeleportFx.Stage.NARROW, d.teleport_circle_ticks + d.teleport_rise_ticks + 5)
	check(_p().modulate.a < 0.3, "마법진이 위로 오르며 원통 → 주인공은 빛 속으로 흐려짐 (%.2f)" % _p().modulate.a)
	await wait_until(func() -> bool: return main._fade.color.a > d.teleport_dim_alpha * 0.5, d.teleport_narrow_ticks + 20)
	check(main._fade.color.a > d.teleport_dim_alpha * 0.5 and main._fade.color.a <= d.teleport_dim_alpha + 0.01, "사라진 뒤 화면이 살짝 어두워짐 (%.2f)" % main._fade.color.a)
	await wait_until(func() -> bool: return _zone() == "village", roundi(d.teleport_dim_seconds * 60.0) + 20)
	var arrive: TeleportFx = null
	for n in _lv().effects.get_children():
		if n is TeleportFx and (n as TeleportFx).mode == TeleportFx.Mode.ARRIVE:
			arrive = n
	check(arrive != null and _p().cutscene_lock, "빛줄기로 사라진 뒤 도착 자리에서 마법진 → 빛줄기 → 원통")
	await wait_until(func() -> bool: return arrive.stage == TeleportFx.Stage.SCATTER, d.teleport_circle_ticks + d.teleport_line_ticks + d.teleport_widen_ticks + 5)
	check(arrive._particles.size() == d.teleport_particles, "원통이 가루로 흩어짐")
	await wait_until(func() -> bool: return not main.is_teleporting(), d.teleport_scatter_ticks + 5)
	check(_zone() == "village" and not _p().cutscene_lock and _p().modulate.a == 1.0, "광산촌으로 돌아옴 → 다시 움직일 수 있음")
	check(main._fade.color.a <= 0.0, "도착하며 화면이 다시 밝아짐")


func test_forest() -> void:
	main.load_save(StorySave.latest())
	_scripted()
	await step(3)
	var p := _p()
	var lv := _lv()
	var kinds := {}
	var only_three := true
	var charger: Enemy = null
	for n in get_tree().get_nodes_in_group(Enemy.GROUP):
		var e := n as Enemy
		var z := world.zone_at_pos(e.global_position)
		if e is Golem or z == null or z.group != "golem":
			continue
		kinds[(e.get_script() as Script).get_global_name()] = true
		if not (e is Charger or e is Shooter or e is Spreader):
			only_three = false
		if e is Charger:
			charger = e
	check(only_three and kinds.size() == 3, "쓰러진 숲의 적은 기존 3종의 조합 %s (불러오면 적이 다시 나옴)" % [kinds.keys()])
	check(charger != null and charger.data == DB.enemies["charger_forest"], "쓰러진 숲의 돌진형은 숲용 수치를 씀")
	Debug.god_mode = true
	_kill_enemies()
	await step(2)
	# 쓰러진 나무 길: 표지판이 나무를 벨 수 있다고 알려주고, 길을 막은 나무를 근접으로 벤다
	p.teleport(_mark("trail_before_block_0", Vector2i(0, 0)))
	await step(3)
	var sign_shown := false
	for n in _props(Signpost):
		if (n as Signpost).is_showing() and (n as Signpost).text.contains("벨 수"):
			sign_shown = true
	check(sign_shown, "막힌 곳 앞 표지판: 근접 공격으로 나무를 벨 수 있다")
	# 막힌 나무와 그 앞에 설 자리 (세상 생성기가 적어 둔 지점)
	var tree := world.landmark("trail_block_tree_0")
	var dir := tree - world.landmark("trail_block_stand_0")
	check(lv.map.is_wall(tree) and lv.breakable.can_break(tree), "길을 막은 나무는 벨 수 있음")
	check(not lv.breakable.can_break(Vector2i(0, 5)), "세상 맨 바깥 테두리는 못 벰")
	var lab_wall := Vector2i(-1, -1)
	var lr := Rect2i(world.landmark("lab_pos"), world.landmark("lab_size"))
	for y in range(lr.position.y, lr.end.y):
		for x in range(lr.position.x, lr.end.x):
			if lab_wall.x < 0 and lv.map.is_wall(Vector2i(x, y)) and world.ground_at(Vector2i(x, y)) == "L":
				lab_wall = Vector2i(x, y)
	var house := Vector2i(-1, -1)
	var vr := Rect2i(world.landmark("village_pos"), world.landmark("village_size"))
	for y in range(vr.position.y, vr.end.y):
		for x in range(vr.position.x, vr.end.x):
			if house.x < 0 and lv.map.is_wall(Vector2i(x, y)) and world.ground_at(Vector2i(x, y)) == "v":
				house = Vector2i(x, y)
	check(lv.map.is_wall(lab_wall) and not lv.breakable.can_break(lab_wall) and house.x >= 0 and not lv.breakable.can_break(house), "연구소 벽과 마을 집은 벨 수 없음")
	var far_tree := Vector2i(-1, -1)
	var rock := Vector2i(-1, -1)
	for y in range(4, lv.map.height - 4):
		for x in range(4, lv.map.width - 4):
			var c := Vector2i(x, y)
			if not lv.map.is_wall(c):
				continue
			if rock.x < 0 and world.ground_at(c) == "m":
				rock = c
			if far_tree.x < 0 and world.ground_at(c) == "g" and not ["lab", "village", "golem"].has(world.zone_at(c).group):
				far_tree = c
	check(far_tree.x >= 0 and lv.breakable.can_break(far_tree), "먼 땅의 나무도 어디서든 벨 수 있음")
	check(rock.x >= 0 and not lv.breakable.can_break(rock), "바위는 벨 수 없음")
	var stand := tree - dir
	p.teleport(LevelMap.cell_center(stand))
	await step(2)
	input.push(Vector2(dir), 30)
	await step(31)
	check(p.global_position.distance_to(LevelMap.cell_center(tree)) > 8.0, "베기 전에는 나무에 막힘")
	var wood := Story.inventory.count("wood")
	var swings := 0
	while lv.map.is_wall(tree) and swings < 6:
		p.teleport(LevelMap.cell_center(stand))
		input.push(Vector2.ZERO, 1, 0, InputFrame.MELEE, LevelMap.cell_center(tree))
		await step(p.weapon.melee.active_ticks + p.weapon.melee.recovery_ticks + 3)
		swings += 1
	check(not lv.map.is_wall(tree) and swings == world.break_hits, "근접으로 %d번 치면 나무가 베어짐" % swings)
	check(Story.inventory.count("wood") > wood, "벤 나무에서 나무토막을 얻음")
	# 나무를 베면 탄약도 채워진다
	p.ammo.set_current(0)
	var tree2 := tree + Vector2i(0, -1)
	while not (lv.map.is_wall(tree2) and lv.breakable.can_break(tree2)) and tree2.y > tree.y - 6:
		tree2 += Vector2i(0, -1)
	if lv.breakable.can_break(tree2):
		for i in world.break_hits:
			lv.breakable.hit(tree2)
	check(p.ammo.current == world.break_ammo, "나무를 베면 탄약이 %d발 채워짐 (%d)" % [world.break_ammo, p.ammo.current])
	# 수풀(키 큰 풀)은 근접에 닿으면 베이고, 덤불은 한 번에 베어진다
	var grass_cell := Vector2i(-1, -1)
	var bush_cell := Vector2i(-1, -1)
	for yy in range(20, lv.map.height - 20):
		for xx in range(20, lv.map.width - 20):
			var cc := Vector2i(xx, yy)
			var gch := world.ground_at(cc)
			if grass_cell.x < 0 and gch == "h" and lv.map.is_floor(cc) and lv.map.is_floor(cc + Vector2i.LEFT):
				grass_cell = cc
			if bush_cell.x < 0 and gch == "b" and lv.map.is_wall(cc) and lv.map.is_floor(cc + Vector2i.LEFT):
				bush_cell = cc
		if grass_cell.x >= 0 and bush_cell.x >= 0:
			break
	check(grass_cell.x >= 0 and bush_cell.x >= 0, "세상에 수풀과 덤불이 있음")
	p.teleport(LevelMap.cell_center(grass_cell + Vector2i.LEFT))
	await step(2)
	input.push(Vector2.ZERO, 1, 0, InputFrame.MELEE, LevelMap.cell_center(grass_cell))
	await step(p.weapon.melee.active_ticks + p.weapon.melee.recovery_ticks + 3)
	check(lv.breakable.is_cut(grass_cell), "수풀은 근접에 닿으면 베임")
	p.teleport(LevelMap.cell_center(bush_cell + Vector2i.LEFT))
	await step(2)
	input.push(Vector2.ZERO, 1, 0, InputFrame.MELEE, LevelMap.cell_center(bush_cell))
	await step(p.weapon.melee.active_ticks + p.weapon.melee.recovery_ticks + 3)
	check(lv.map.is_floor(bush_cell), "덤불은 근접 한 번에 베어짐")
	# 전투 중이 아니면, 탄을 전부 쓴 뒤 일정 시간이 지나면 재장전 (남아 있으면 하지 않음)
	var director: AreaDirector = lv.area_director
	p.ammo.set_current(2)
	director.reload_ticks = 3
	await step(5)
	check(p.ammo.current == 2, "탄이 남아 있으면 재장전하지 않음")
	p.ammo.set_current(0)
	director.reload_ticks = 3
	await step(5)
	check(p.ammo.current == p.ammo.maximum, "탄을 다 쓰면 전투 중이 아닐 때 %d초 뒤 재장전" % int(DB.story.auto_reload_seconds))
	check(director.reload_ticks > int(DB.story.auto_reload_seconds * 60.0) - 10, "재장전 뒤 다시 처음부터 셈")
	p.teleport(LevelMap.cell_center(stand))
	input.push(Vector2(dir), 20, 0, 0, LevelMap.cell_center(tree))
	await step(21)
	check(p.global_position.distance_to(LevelMap.cell_center(tree)) < 8.0 or Vector2(p.global_position - LevelMap.cell_center(stand)).dot(Vector2(dir)) > 12.0, "벤 자리로 지나갈 수 있음")
	check((lv.tiles.get_node(LevelBuilder.WALLS) as TileMapLayer).get_cell_source_id(tree) == -1, "벤 칸의 벽 타일이 사라짐 (그루터기만 남음)")
	check(world.level_map().is_wall(tree), "불러오면 나무는 다시 자라 있음 (원본 맵은 그대로)")
	# 골렘 터 앞 탑
	var gate := _waystone("boss_gate")
	p.teleport(gate.global_position + Vector2(0, 10))
	await step(3)
	check(Story.waystones.has("boss_gate") and MapPanel.is_revealed(world.landmark("lair_gate")) and MapPanel.revealed_zones().has("golem_lair"), "골렘 터 앞 탑 → 골렘 터 둘레가 지도에 밝혀짐")
	check(StorySave.latest()["state"]["story"]["waystones"].has("boss_gate"), "골렘 터 앞에서 자동저장")


func _golem() -> Golem:
	for n in get_tree().get_nodes_in_group(Enemy.GROUP):
		if n is Golem:
			return n
	return null


func test_boss_room_rules() -> void:
	var p := _p()
	var lair := world.boss_room_rect
	var g := _golem()
	check(g != null and g.data == DB.enemies["golem_return"] and g.mode == Golem.Mode.DORMANT, "다시 만나는 골렘이 있음 (아직 깨어나지 않음)")
	check(lair.has_point(Vector2i((g.global_position / LevelMap.TILE_SIZE).floor())), "골렘은 골렘 터 안에 있음")
	check(not CombatState.is_restricted(get_tree()), "골렘 터 밖에서는 제한 없음")
	# 걸어서 들어간다 (서쪽 입구, 골렘이 깨지 않을 만큼 먼 자리)
	p.teleport(_mark("lair_gate", Vector2i(-1, 0)))
	await step(2)
	input.push(Vector2.RIGHT, 50)
	await step(51)
	check(lair.has_point(Vector2i((p.global_position / LevelMap.TILE_SIZE).floor())) and world.in_boss_room(p.global_position), "걸어서 골렘 터(보스방)로 들어감")
	check(g.mode == Golem.Mode.DORMANT and not CombatState.in_combat(get_tree()) and CombatState.is_restricted(get_tree()), "골렘이 깨기 전에도 보스방 안은 제한 구역")
	var before := int(StorySave.latest()["seq"])
	check(not main.saves.save_manual() and not main.saves.save_auto("timer") and int(StorySave.latest()["seq"]) == before, "보스방에서는 수동·자동 저장 모두 불가")
	check(not main.teleport("village"), "보스방에서는 순간이동 불가")


func test_golem_phase2() -> void:
	var g := _golem()
	var d := g.gd()
	var prologue := DB.enemies["golem"] as GolemData
	var p := _p()
	Debug.god_mode = true
	p.teleport(g.global_position + Vector2(0, 70))
	await step(2)
	check(g.mode == Golem.Mode.INTRO and CombatState.in_combat(get_tree()), "가까이 가면 깨어남")
	await wait_until(func() -> bool: return g.mode == Golem.Mode.FIGHT, d.intro_ticks + 5)
	check(g.phase is GolemPhase1 and not (g.phase is GolemPhase2), "프롤로그에서 봤던 1페이즈부터")
	check((g.phase as GolemPhase1).speed_mult > 1.0 and d.phase1_speed_mult > prologue.phase1_speed_mult, "1페이즈가 프롤로그보다 빠름 (×%.2f)" % (g.phase as GolemPhase1).speed_mult)
	check(d.ring_bullets > prologue.ring_bullets and d.groggy_perfect_hits > prologue.groggy_perfect_hits, "탄이 더 많고 그로기도 더 어렵다")
	# 1페이즈를 깨면 컷씬 없이 다시 일어나 2페이즈로
	g.hp = 1
	g.hurtbox.receive_hit(HitInfo.make(DB.parry.reflect_damage, HitInfo.Kind.REFLECT, Team.PLAYER, Vector2.RIGHT, null))
	check(g.mode == Golem.Mode.INTRO and not g.defeated and g.hp == d.max_hp and _props(GolemCutscene).is_empty(), "1페이즈 격파 → 컷씬 없이 다시 일어남 (체력 다시 참)")
	check(Game.is_story_mode() and not Story.has_flag("golem_destroyed"), "아직 쓰러진 것이 아님")
	await wait_until(func() -> bool: return g.mode == Golem.Mode.FIGHT, d.phase2_transition_ticks + 5)
	check(g.phase is GolemPhase2 and g.phase.number() == 2, "이어서 2페이즈 (기존 페이즈 상태 구조)")
	await wait_until(func() -> bool: return (g.phase as GolemPhase2).history.size() >= 3, d.p2_rest_ticks * 4 + d.p2_aimed_interval_ticks * d.p2_aimed_shots * 3 + 60)
	check((g.phase as GolemPhase2).history == ([GolemPhase2.Pattern.AIMED, GolemPhase2.Pattern.AIMED, GolemPhase2.Pattern.RING] as Array[int]),
		"2페이즈 패턴은 정해진 순서 (랜덤 없음) %s" % [(g.phase as GolemPhase2).history])
	var hp := g.hp
	g.hurtbox.receive_hit(HitInfo.make(1, HitInfo.Kind.BULLET, Team.PLAYER, Vector2.RIGHT, null))
	check(g.hp == hp, "일반 탄 한 발로는 깎이지 않음")
	g.hp = 1
	g.hurtbox.receive_hit(HitInfo.make(DB.parry.reflect_damage, HitInfo.Kind.REFLECT, Team.PLAYER, Vector2.RIGHT, null))
	check(g.mode == Golem.Mode.COLLAPSE and g.defeated, "반사탄으로 코어를 부수면 붕괴 시작 (컷씬 없음)")
	check(_props(GolemCutscene).is_empty(), "2페이즈 격파에는 컷씬이 없음")
	await wait_until(func() -> bool: return g.mode == Golem.Mode.WRECK, d.collapse_ticks + 5)
	check(g.mode == Golem.Mode.WRECK and Story.has_flag("golem_destroyed"), "무너져 잔해가 됨, 진행도 기록")
	check(not CombatState.is_restricted(get_tree()), "쓰러뜨린 뒤에는 보스방 제한이 풀림")
	var drop: ItemPickup = null
	for n in _props(ItemPickup):
		if (n as ItemPickup).item_id == "golem_record":
			drop = n
	check(drop != null, "골렘 몸에서 자료가 떨어짐")
	check(not Story.inventory.has("golem_record") and not _stories.has("read:golem_record"), "전투 중에는 진실이 드러나지 않음 (자료를 읽기 전)")
	Debug.god_mode = false


func test_document_and_ending() -> void:
	var p := _p()
	var drop: ItemPickup = null
	for n in _props(ItemPickup):
		if (n as ItemPickup).item_id == "golem_record":
			drop = n
	_stories.clear()
	p.teleport(drop.global_position)
	await step(3)
	await get_tree().process_frame
	await get_tree().process_frame
	check(Story.inventory.has("golem_record") and main.inventory_panel.reading, "자료를 주우면 펼쳐짐")
	var text: String = main.inventory_panel._doc_text.text
	check(text.contains("폭주") and text.contains("연구소"), "자료에 진실이 적혀 있음 (폭주한 실험체, 다른 연구소들)")
	check(not _stories.has("read:golem_record"), "아직 읽는 중")
	main.inventory_panel._close_document()
	check(Story.has_flag("read:golem_record") and _stories.has("read:golem_record"), "자료를 읽고 나서야 처음 밝혀짐")
	main.inventory_panel.open()
	check(main.inventory_panel.ids(InventoryPanel.KIND_BAG).has("golem_record"), "골렘이 떨어뜨린 자료는 인벤토리에서 다시 읽을 수 있는 문서 아이템")
	main.inventory_panel.close()
	check(main.saves.save_manual() and StorySave.latest()["state"]["place"] == "골렘 터", "쓰러뜨린 뒤에는 보스방에서도 저장 가능")
	main.load_save(StorySave.latest())
	_scripted()
	await step(3)
	var g := _golem()
	check(g != null and g.mode == Golem.Mode.WRECK and not CombatState.in_combat(get_tree()), "불러와도 골렘은 잔해로 남아 있음")
	var again := false
	for n in _props(ItemPickup):
		if (n as ItemPickup).item_id == "golem_record":
			again = true
	check(not again, "이미 주운 자료는 다시 떨어져 있지 않음")
	# 자료(프롤로그 끝)를 읽고 나면 글이 흘러간 뒤 챕터 제목 카드 → 챕터 1 이 이어진다 (타이틀로 가지 않음)
	main._chapter_left = 0.0
	Story.flags.erase(DB.story.chapter_flag)
	_stories.clear()
	main._on_document_read("golem_record")
	check(main._chapter_left > 0.0 and main.run != null and main._ending_left <= 0.0, "골렘 자료를 읽으면 잠시 뒤 챕터 1 (끝나지 않음)")
	await wait_until(func() -> bool: return main.chapter_card.is_showing(), int(DB.story.chapter_start_delay_seconds * 60.0) + 30)
	check(main.chapter_card.current_title() == DB.story.chapter_card_title and Story.has_flag(DB.story.chapter_flag)
		and main.run != null and not main._notice_layer.visible, "챕터 제목 카드 '%s' — 게임은 그대로" % main.chapter_card.current_title())
	await step(5)
	var tr := _tracker()
	await get_tree().process_frame
	check(_stories.has(DB.story.chapter_start_story) and tr.current() != null and tr.current().id == "ch1_ask",
		"챕터 1 첫 목표: %s" % tr.current_text())


## 챕터 1: 광부에게 묻기 → 동쪽 벼랑 제2연구소 → 도망친 실험체(출입 카드) → 잠긴 문 → 안(정예·근무 일지) → 변이체 → 기록 → TO BE CONTINUED
func test_chapter1() -> void:
	var tracker := _tracker()
	main.travel("world", 0)
	_scripted()
	await step(3)
	# 늙은 광부: 챕터 1 대사 + 말을 건 기록
	var miner: Npc = null
	for n in _props(Npc):
		if (n as Npc).data.id == "miner":
			miner = n
	check(miner != null and miner.current_stage() == DB.story.chapter_flag and miner.current_lines()[0].contains("연구소"), "광부의 챕터 1 대사")
	check(tracker.current().id == "ch1_ask" and ObjectiveTracker.target_position(_lv(), tracker.current().target) != null, "목표가 광부를 가리킴")
	_p().teleport(miner.global_position + Vector2(0, 14))
	await step(DB.story.talk_cooldown_ticks + 3)
	input.push(Vector2.ZERO, 1, 0, InputFrame.INTERACT)
	await step(3)
	check(Story.has_flag("talked:miner:chapter1") and main.dialogue_box.is_open, "말을 걸면 대화 + 기록")
	main.dialogue_box.close()
	Events.dialogue_finished.emit()
	await step(2)
	check(tracker.current().id == "ch1_east", "다음 목표: 동쪽 벼랑 (%s)" % tracker.current_text())
	# 제2연구소: 동쪽 벼랑 탑에서 흙길로 걸어서 닿는다, 문은 잠겨 있다
	var world := DB.area("world")
	var gate := world.landmark("lab2_gate")
	check(gate.x > world.level_map().width * 0.75, "제2연구소는 동쪽 벼랑에 (%s)" % gate)
	check(world.zone_at(gate) != null and world.zone_at(gate).id == "lab2", "입구는 '제2연구소' 지역")
	_p().teleport(LevelMap.cell_center(world.landmark("lab2_door")))
	await step(3)
	var door: Door = null
	for n in _props(Door):
		if (n as Door).data.target_area == "lab2":
			door = n
	check(door != null and door.is_locked() and door._prompt.text.contains("출입 카드"), "정문은 잠겨 있음: %s" % (door._prompt.text if door else ""))
	var lv := _lv()
	input.push(Vector2.ZERO, 1, 0, InputFrame.INTERACT)
	await step(5)
	check(_lv() == lv, "카드가 없으면 E 를 눌러도 안 들어감")
	# 마당의 정예 적: 붉은 기 + 머리 위 마석
	var elites := _props(Enemy).filter(func(e: Enemy) -> bool: return e.data.elite)
	check(elites.size() >= 3 and elites[0].get_children().any(func(c: Node) -> bool: return c is EliteMark), "제2연구소 마당엔 정예 적 %d (머리 위 마석 표시)" % elites.size())
	for e in _props(Enemy):
		(e as Enemy).dead = true
		(e as Enemy).queue_free()
	# 도망친 실험체: 말을 걸면 출입 카드
	var survivor: Npc = null
	for n in _props(Npc):
		if (n as Npc).data.id == "survivor":
			survivor = n
	check(survivor != null and DB.theme.load_sheet("villagers").has_animation(&"npc_survivor"), "마당 구석의 도망친 실험체 (그림 있음)")
	_p().teleport(survivor.global_position + Vector2(0, -14))
	await step(DB.story.talk_cooldown_ticks + 3)
	input.push(Vector2.ZERO, 1, 0, InputFrame.INTERACT)
	await step(3)
	check(Story.inventory.has("lab2_keycard") and Story.has_flag("got:lab2_keycard"), "도망친 실험체가 출입 카드를 건넴")
	main.dialogue_box.close()
	await step(2)
	check(survivor.current_stage() == "got:lab2_keycard", "카드를 받은 뒤엔 다른 대사")
	check(tracker.current().id == "ch1_enter", "다음 목표: 제2연구소에 들어가기 (%s)" % tracker.current_text())
	# 카드로 정문이 열린다
	_p().teleport(LevelMap.cell_center(world.landmark("lab2_door")))
	await step(3)
	check(not door.is_locked() and door._prompt.text.contains("들어가기"), "카드가 있으면 '들어가기'")
	input.push(Vector2.ZERO, 1, 0, InputFrame.INTERACT)
	await wait_until(func() -> bool: return _lv() != lv and _lv() != null and _lv().area != null and _lv().area.id == "lab2", 120)
	_scripted()
	await step(roundi(DB.story.door_fade_in_seconds * 60.0) + 4)
	var inside := DB.area("lab2")
	check(Story.area == "lab2" and _stories.has("lab2_inside"), "제2연구소 안 (들어오는 글)")
	check(_props(Chest).size() == 4 and _props(Enemy).filter(func(e: Enemy) -> bool: return e.data.elite).size() >= 4, "안에는 상자 4개(근무 일지)·정예 적")
	var logs := inside.pickups.filter(func(t: String) -> bool: return t.contains("lab2_log"))
	check(logs.size() == 3, "근무 일지 세 장이 상자에")
	# 변이체: 보스방 안에서는 저장 불가, 가까이 가면 깨어난다
	var m: Mutant = null
	for n in _props(Enemy):
		if n is Mutant:
			m = n
	check(m != null and m.mode == Mutant.Mode.DORMANT and tracker.current().id == "ch1_boss", "가장 안쪽에 변이체 (목표: %s)" % tracker.current_text())
	for e in _props(Enemy):
		if not (e is Mutant):
			(e as Enemy).dead = true
			(e as Enemy).queue_free()
	Debug.god_mode = true
	_p().teleport(m.global_position + Vector2(0, 60))
	await step(3)
	check(inside.in_boss_room(_p().global_position) and not main.saves.save_manual(), "격리실(보스방)에서는 저장 불가")
	await wait_until(func() -> bool: return m.mode == Mutant.Mode.FIGHT, DB.enemies["mutant"].intro_ticks + 40)
	check(m.mode == Mutant.Mode.FIGHT and _boss_bar()._name.text == "변이체" and CombatState.in_combat(get_tree()), "깨어나 싸움 (보스 이름 '변이체')")
	await step(400)
	check(m.history.size() >= 2 and m.history[0] == Mutant.Pattern.DASH, "패턴은 정해진 순서 (돌진부터) %s" % [m.history])
	# 2페이즈: 결정 장막 — 일반 탄은 막히고 튕겨낸 탄만 깎는다
	var md := m.md()
	m.hp = ceili(md.max_hp * md.phase2_hp_ratio) + 1
	m._on_hurt(HitInfo.make(2, HitInfo.Kind.BULLET, Team.PLAYER, Vector2.UP, null))
	check(m.phase == 2 and m.shielded, "체력이 반 아래면 2페이즈 — 결정 장막")
	var hp_before := m.hp
	m._on_hurt(HitInfo.make(5, HitInfo.Kind.BULLET, Team.PLAYER, Vector2.UP, null))
	m._on_hurt(HitInfo.make(5, HitInfo.Kind.MELEE, Team.PLAYER, Vector2.UP, null))
	check(m.hp == hp_before and m.shielded, "장막이 있으면 일반 탄·근접은 막힘")
	for i in md.shield_hits:
		m._on_hurt(HitInfo.make(1, HitInfo.Kind.REFLECT, Team.PLAYER, Vector2.UP, null))
	check(not m.shielded and m.mode == Mutant.Mode.STAGGER, "튕겨낸 탄 %d번 → 장막이 깨져 비틀거림" % md.shield_hits)
	m._on_hurt(HitInfo.make(2, HitInfo.Kind.BULLET, Team.PLAYER, Vector2.UP, null))
	check(m.hp == hp_before - ceili(2 * md.stagger_damage_mult), "비틀거리는 동안 큰 피해")
	m.hp = 1
	m._on_hurt(HitInfo.make(2, HitInfo.Kind.BULLET, Team.PLAYER, Vector2.UP, null))
	await wait_until(func() -> bool: return m.mode == Mutant.Mode.WRECK, md.collapse_ticks + 30)
	Debug.god_mode = false
	check(Story.has_flag("mutant_destroyed") and m.dead and not CombatState.in_combat(get_tree()), "변이체 붕괴 → 잔해")
	var record: ItemPickup = null
	for n in _props(ItemPickup):
		if (n as ItemPickup).item_id == "lab2_record":
			record = n
	check(record != null and tracker.current().id == "ch1_record", "기록이 떨어짐 (목표: %s)" % tracker.current_text())
	check(main.saves.save_manual(), "쓰러뜨린 뒤에는 저장 가능")
	# 기록을 읽으면 글이 흘러간 뒤 TO BE CONTINUED → 이름이 지워지고 이름 입력부터
	Story.inventory.add("lab2_record")
	Story.set_flag("got:lab2_record")
	record.queue_free()
	main._ending_left = 0.0
	main._on_document_read("lab2_record")
	check(main._ending_left > 0.0 and main.run != null, "기록을 읽으면 잠시 뒤 끝 (그동안 게임은 계속)")
	await wait_until(func() -> bool: return main._notice_layer.visible, int(DB.story.ending_delay_seconds * 60.0) + 30)
	check(main.run == null and main._notice.text == "TO BE CONTINUED" and _stories.has("read:lab2_record"), "챕터 1 끝 — TO BE CONTINUED")
	check(Settings.player_name.is_empty(), "클리어하면 주인공 이름이 지워짐")
	await wait_until(func() -> bool: return main.name_panel.is_showing(), int(DB.story.end_seconds * 60.0) + 30)
	check(main.name_panel.is_showing() and main.title.can_continue, "끝 글 뒤 이름 입력부터 (저장은 남아 이어하기 가능)")
	Settings.player_name = "테스터"
	main.name_panel.close()
	main.go_title()
	check(main.title.is_showing(), "이름을 정하면 타이틀로")


func _boss_bar() -> BossBar:
	for n in main.get_children():
		if n is BossBar:
			return n
	return null
