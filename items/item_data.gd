class_name ItemData
extends Resource
## 아이템 정의. res://data/items/ 아래에 .tres 를 넣으면 자동으로 등록된다 (코드 수정 없음).

## WEAPON 무기 · ARMOR 갑옷류 · CONSUMABLE 소모품 · MATERIAL 재료·수집품 · DOCUMENT 자료
## PASSIVE 패시브(가지고만 있어도 늘 적용) · ARTIFACT 아티팩트(아티팩트 칸에 껴야 적용) · BLUEPRINT 설계도(재료로 장비를 만든다)
## (저장 파일·data 가 번호로 기억하므로 순서를 바꾸지 말고 뒤에만 붙인다)
enum Category { WEAPON, ARMOR, CONSUMABLE, MATERIAL, DOCUMENT, PASSIVE, ARTIFACT, BLUEPRINT, SKILL }

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var category: Category = Category.MATERIAL
## 아이콘 (art 테마의 items 시트 애니메이션 이름)
@export var icon: StringName = &""
## 목록에서의 순서 (작을수록 위)
@export var order: int = 0
## 갑옷류: 어느 칸에 끼는지 (helmet 투구 · armor 갑옷 · pants 바지)
@export var armor_slot: String = "armor"
## 무기: 전투 수치
@export var weapon: WeaponData
## 무기·갑옷·아티팩트: 장착하고 있는 동안의 스탯 수정 / 패시브: 가지고 있는 동안의 스탯 수정
@export var stat_mods: Array[StatMod] = []
## 소모품: 썼을 때 효과
@export var use_effects: Array[ItemEffect] = []
## 자료(문서): 읽을 내용
@export_multiline var document_text: String = ""
## 설계도: 만들어지는 아이템 id · 드는 재료 (아이템 id → 개수). 설계도는 써도 없어지지 않는다
@export var craft_output: String = ""
@export var craft_cost: Dictionary = {}
## 스킬: 익히게 되는 스킬 id (data/skills 의 id)
@export var skill_id: String = ""
## 상점: 팔 때 받는 은화 (0 = 팔 수 없다) · 살 때 내는 은화 (상점 목록 data/shop.tres 에 있는 것만 판다)
@export var sell_price: int = 0
@export var buy_price: int = 0


func is_equipment() -> bool:
	return category == Category.WEAPON or category == Category.ARMOR or category == Category.ARTIFACT
