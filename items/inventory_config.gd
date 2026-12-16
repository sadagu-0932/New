class_name InventoryConfig
extends Resource
## 인벤토리 규칙·글. 실제 값은 res://data/inventory.tres

## 새 게임 때 갖고 시작하는 아이템 (id → 개수)
@export var start_items: Dictionary = {}
@export var start_weapon: String = ""
## 처음에 입고 있는 것 (아이템 id 들. 칸은 아이템의 armor_slot 을 따른다)
@export var start_armor: Array[String] = []
## 갑옷류 칸 이름 (칸 id → 화면에 보일 이름). 이 순서로 장착 칸이 놓인다
@export var armor_slot_names: Dictionary = {}
## 빈 갑옷류 칸에 흐리게 놓을 그림 (칸 id → items 시트의 애니메이션 이름)
@export var armor_slot_icons: Dictionary = {}
## 아티팩트 칸 id 들 (이 순서로 놓인다. 저장 파일에는 갑옷류 칸과 같은 자리에 들어간다)
@export var artifact_slots: Array[String] = []
## 빈 아티팩트 칸에 흐리게 놓을 그림 (items 시트의 애니메이션 이름)
@export var artifact_slot_icon: String = ""
## 처음부터 보유한 스킬 id (나머지는 상자에서 스킬 아이템으로 찾는다)
@export var start_skills: Array[String] = []
## 처음에 Q 에 지정된 스킬 ("" = game_config 의 default_skill_id)
@export var start_skill_q: String = ""
## 스킬2(F) 칸이 열리는 스토리 진행도 이름
@export var skill2_unlock_flag: String = ""
## 스탯 이름 → 화면에 보일 이름
@export var stat_names: Dictionary = {}
## 탭 이름 (스킬·무기·갑옷·아이템 순)
@export var tab_names: Array[String] = []
## 아이템 분류 이름 (ItemData.Category 순)
@export var category_names: Array[String] = []
@export var text_in_combat: String = ""
@export var text_skill2_locked: String = ""
## 다른 스킬 칸에 이미 있는 스킬을 고를 때 (%s = 그 칸의 키 이름)
@export var text_skill_in_other_slot: String = ""
@export var text_empty: String = ""
@export var text_equipped: String = ""
@export var text_used: String = ""
@export var text_cannot_use: String = ""
## 사용 확인 창 (%s = 아이템 이름 + 을/를) · 설계도 제작 확인 (%s = 만들 것 + 을/를) · 고르는 글
@export var text_confirm_use: String = ""
@export var text_confirm_craft: String = ""
@export var text_confirm_yes: String = ""
@export var text_confirm_no: String = ""
## 아티팩트 칸이 다 찼을 때
@export var text_artifact_full: String = ""
## 설계도: 만들었을 때 (%s = 만든 것) · 재료가 모자랄 때 · 설명에 붙는 재료 줄 (%s 이름, %d 가진 수, %d 필요 수)
@export var text_crafted: String = ""
@export var text_cannot_craft: String = ""
@export var text_craft_line: String = ""
## 설계도·패시브·아티팩트 설명에 덧붙는 안내
@export var text_blueprint_hint: String = ""
@export var text_passive_hint: String = ""
@export var text_artifact_hint: String = ""
