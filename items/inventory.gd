class_name Inventory
extends RefCounted
## 인벤토리·장착 (스토리판). Story 오토로드가 하나 갖고 있고 저장 파일에 들어간다.
##  - 아이템: id → 개수
##  - 장착: 원거리 무기 한 칸 + 갑옷류 세 칸 (투구·갑옷·바지) + 아티팩트 칸 (data 의 artifact_slots)
##    아티팩트 칸도 갑옷류 칸과 같은 사전(armor_ids)에 칸 id 로 들어간다 (저장 파일 구조 그대로)
##  - 패시브: 가지고만 있으면 늘 적용 · 설계도: 재료를 써서 장비를 만든다 (설계도는 남는다)
##  - 스킬: 보유 스킬 중 Q(0번 칸)·F(1번 칸)에 지정
## 바뀌면 Events.inventory_changed, 전투 수치에 영향을 주는 변경이면 Events.loadout_changed 도 낸다.

const SLOT_Q := 0
const SLOT_F := 1

var items: Dictionary = {}
var weapon_id: String = ""
## 갑옷류·아티팩트 장착: 칸 id(helmet·armor·pants·artifact_1…) → 아이템 id
var armor_ids: Dictionary = {}
## 보유 스킬
var owned_skills: Array[String] = []
## 칸별 지정 스킬 id ("" = 비어 있음)
var skill_ids: Array[String] = ["", ""]


## 새 게임 시작 상태 (data/inventory.tres)
func reset_to_start() -> void:
	var cfg := DB.inventory
	items = {}
	for id: String in cfg.start_items:
		items[id] = int(cfg.start_items[id])
	weapon_id = cfg.start_weapon
	armor_ids = {}
	for id: String in cfg.start_armor:
		var item := DB.item(id)
		if item != null and item.category == ItemData.Category.ARMOR:
			armor_ids[item.armor_slot] = id
	owned_skills = cfg.start_skills.duplicate()
	var q := cfg.start_skill_q if not cfg.start_skill_q.is_empty() else DB.game_config.default_skill_id
	skill_ids = [q, ""]


func count(id: String) -> int:
	return int(items.get(id, 0))


func has(id: String) -> bool:
	return count(id) > 0


func add(id: String, amount: int = 1) -> void:
	var item := DB.item(id)
	if amount <= 0 or item == null:
		return
	if item.category == ItemData.Category.SKILL:
		learn_skill(item.skill_id)
		return
	items[id] = count(id) + amount
	Events.inventory_changed.emit()
	_passive_changed(id)


func remove(id: String, amount: int = 1) -> bool:
	if count(id) < amount:
		return false
	items[id] = count(id) - amount
	if items[id] <= 0:
		items.erase(id)
	Events.inventory_changed.emit()
	_passive_changed(id)
	return true


## 패시브는 가지고만 있어도 전투 수치가 바뀐다 → 플레이어가 다시 읽게
func _passive_changed(id: String) -> void:
	var item := DB.item(id)
	if item != null and item.category == ItemData.Category.PASSIVE:
		Events.loadout_changed.emit()


## 가진 아이템 중 해당 분류들 (목록 순서대로)
func owned(categories: Array) -> Array[ItemData]:
	var out: Array[ItemData] = []
	for item in DB.items_sorted():
		if has(item.id) and categories.has(item.category):
			out.append(item)
	return out


func equipped_weapon() -> ItemData:
	return DB.item(weapon_id)


## 그 칸(helmet·armor·pants)에 입은 것의 id ("" = 없음)
func armor_id(slot: String) -> String:
	return String(armor_ids.get(slot, ""))


func equipped_armor(slot: String) -> ItemData:
	return DB.item(armor_id(slot))


## 입고 있는 갑옷류 전부
func equipped_armors() -> Array[ItemData]:
	var out: Array[ItemData] = []
	for slot: String in DB.inventory.armor_slot_names:
		var item := equipped_armor(slot)
		if item != null:
			out.append(item)
	return out


## 끼고 있는 아티팩트 전부 (칸 순서)
func equipped_artifacts() -> Array[ItemData]:
	var out: Array[ItemData] = []
	for slot: String in DB.inventory.artifact_slots:
		var item := equipped_armor(slot)
		if item != null:
			out.append(item)
	return out


## 그 아티팩트를 낀 칸 id ("" = 안 낌)
func artifact_slot_of(id: String) -> String:
	for slot: String in DB.inventory.artifact_slots:
		if armor_id(slot) == id:
			return slot
	return ""


## 가진 패시브 전부 (늘 적용)
func passives() -> Array[ItemData]:
	return owned([ItemData.Category.PASSIVE])


func is_equipped(id: String) -> bool:
	return not id.is_empty() and (id == weapon_id or armor_ids.values().has(id))


## 설계도로 만들 수 있는지 (재료가 다 있는지)
func can_craft(blueprint_id: String) -> bool:
	var bp := DB.item(blueprint_id)
	if bp == null or bp.category != ItemData.Category.BLUEPRINT or not has(blueprint_id) or DB.item(bp.craft_output) == null:
		return false
	for id: String in bp.craft_cost:
		if count(id) < int(bp.craft_cost[id]):
			return false
	return true


## 설계도로 만든다: 재료를 쓰고 만든 것을 넣는다. 만들었으면 true
func craft(blueprint_id: String) -> bool:
	if not can_craft(blueprint_id):
		return false
	var bp := DB.item(blueprint_id)
	for id: String in bp.craft_cost:
		items[id] = count(id) - int(bp.craft_cost[id])
		if int(items[id]) <= 0:
			items.erase(id)
	items[bp.craft_output] = count(bp.craft_output) + 1
	Events.inventory_changed.emit()
	return true


## 장착. 무기는 바꿔 끼우기만 되고, 갑옷류는 자기 칸에 들어가며 입은 것을 다시 고르면 벗는다. 바뀌었으면 true
func equip(id: String) -> bool:
	var item := DB.item(id)
	if item == null or not has(id):
		return false
	match item.category:
		ItemData.Category.WEAPON:
			if weapon_id == id or item.weapon == null:
				return false
			weapon_id = id
		ItemData.Category.ARMOR:
			if not DB.inventory.armor_slot_names.has(item.armor_slot):
				return false
			if armor_id(item.armor_slot) == id:
				armor_ids.erase(item.armor_slot)
			else:
				armor_ids[item.armor_slot] = id
		ItemData.Category.ARTIFACT:
			# 낀 것을 다시 고르면 뺀다. 아니면 빈 칸에 낀다 (칸이 다 찼으면 못 낀다)
			var worn := artifact_slot_of(id)
			if not worn.is_empty():
				armor_ids.erase(worn)
			else:
				var free := ""
				for slot: String in DB.inventory.artifact_slots:
					if armor_id(slot).is_empty():
						free = slot
						break
				if free.is_empty():
					return false
				armor_ids[free] = id
		_:
			return false
	Events.inventory_changed.emit()
	Events.loadout_changed.emit()
	return true


## 스킬을 익힌다 (상자 등에서 얻은 스킬 아이템): 보유 스킬에 넣고, 빈 스킬 칸(Q, 열렸으면 F)이 있으면 바로 지정한다.
## 새로 익혔으면 true
func learn_skill(skill_id: String) -> bool:
	if skill_id.is_empty() or owned_skills.has(skill_id) or DB.find_skill(skill_id) == null:
		return false
	owned_skills.append(skill_id)
	if skill_ids[SLOT_Q].is_empty():
		skill_ids[SLOT_Q] = skill_id
	elif skill_ids[SLOT_F].is_empty() and skill2_unlocked():
		skill_ids[SLOT_F] = skill_id
	Events.inventory_changed.emit()
	Events.loadout_changed.emit()
	return true


## 스킬2(F) 칸이 열렸는지 (프롤로그가 끝나면 열린다)
func skill2_unlocked() -> bool:
	return Story.has_flag(DB.inventory.skill2_unlock_flag)


## 칸에 스킬 지정. 다른 칸에 이미 있던 스킬이면 서로 맞바꾼다. 바뀌었으면 true
# TODO: 스킬 2개 사용 규칙(중복 선택·쿨타임 공유)은 임시 — 중복 불가, 쿨타임 따로
func set_skill(slot: int, id: String) -> bool:
	if slot < 0 or slot >= skill_ids.size() or not owned_skills.has(id) or skill_ids[slot] == id:
		return false
	if slot == SLOT_F and not skill2_unlocked():
		return false
	# 같은 스킬을 두 칸에 둘 수 없다 (사용자 결정): 다른 칸에 이미 있으면 거절
	if skill_ids[1 - slot] == id:
		return false
	skill_ids[slot] = id
	Events.inventory_changed.emit()
	Events.loadout_changed.emit()
	return true


func skill_data(slot: int) -> SkillData:
	var id := skill_ids[slot]
	if id.is_empty() or (slot == SLOT_F and not skill2_unlocked()):
		return null
	# DB.skills 를 직접 읽지 않는다: 이 스크립트는 DB 가 스킬 data 를 preload 하는 도중에 컴파일될 수 있어
	# (blink.tres → Skill → Player → Loadout → Story → Inventory) 내보낸 빌드에서 순환 참조가 된다
	return DB.find_skill(id)


## 소모품 사용. 효과가 하나라도 들어갔으면 하나 쓰고 true
func use(id: String, player: Player) -> bool:
	var item := DB.item(id)
	if item == null or player == null or not has(id) or item.category != ItemData.Category.CONSUMABLE:
		return false
	var applied := false
	for effect in item.use_effects:
		if effect != null and apply_effect(effect, player):
			applied = true
	if not applied:
		return false
	remove(id)
	return true


## 지금 쓰면 효과가 있는지 (쓰지는 않는다 — 사용 확인 창을 띄우기 전에 본다)
func can_use(id: String, player: Player) -> bool:
	var item := DB.item(id)
	if item == null or player == null or not has(id) or item.category != ItemData.Category.CONSUMABLE:
		return false
	for effect in item.use_effects:
		if effect == null:
			continue
		match effect.kind:
			"heal":
				if player.health.current < player.health.maximum:
					return true
			"ammo":
				if player.ammo.current < player.ammo.maximum:
					return true
	return false


## 효과 하나 적용. 아무 변화가 없으면(이미 가득) false
static func apply_effect(effect: ItemEffect, player: Player) -> bool:
	match effect.kind:
		"heal":
			if player.health.current >= player.health.maximum:
				return false
			player.health.heal(effect.amount * Player.hp_unit())
			Events.player_hp_changed.emit(player.health.current, player.health.maximum)
			return true
		"ammo":
			if player.ammo.current >= player.ammo.maximum:
				return false
			player.ammo.add(effect.amount)
			return true
	push_warning("모르는 아이템 효과: %s" % effect.kind)
	return false


func to_dict() -> Dictionary:
	return {
		"items": items.duplicate(),
		"weapon": weapon_id,
		"armor": armor_ids.duplicate(),
		"owned_skills": owned_skills.duplicate(),
		"skills": skill_ids.duplicate(),
	}


func from_dict(d: Dictionary) -> void:
	reset_to_start()
	if d.is_empty():
		return
	items = {}
	for id: String in d.get("items", {}):
		if DB.item(id) != null:
			items[id] = int(d["items"][id])
	weapon_id = String(d.get("weapon", weapon_id))
	armor_ids = {}
	var saved_armor: Variant = d.get("armor", {})
	if saved_armor is Dictionary:
		for slot: String in saved_armor:
			if DB.item(String(saved_armor[slot])) != null:
				armor_ids[slot] = String(saved_armor[slot])
	if DB.item(weapon_id) == null:
		weapon_id = DB.inventory.start_weapon
	var owned_list: Array = d.get("owned_skills", [])
	if not owned_list.is_empty():
		owned_skills.assign(owned_list)
	var slots: Array = d.get("skills", [])
	for i in mini(slots.size(), skill_ids.size()):
		skill_ids[i] = String(slots[i])


func signature() -> String:
	return JSON.stringify(to_dict())
