class_name NpcData
extends Resource
## NPC 하나 (맵 글자 'N', 맵에서 읽는 순서대로 AreaData.npcs 와 짝지어진다).

@export var id: String = ""
@export var display_name: String = ""
## 그림 (story_props 시트의 애니메이션 이름)
@export var sprite: StringName = &"npc_a"
## 대사 (한 줄씩 넘긴다)
@export var lines: Array[String] = []
## 이 스토리 진행도가 생긴 뒤에는 alt_lines 를 말한다 ("" = 없음)
@export var alt_flag: String = ""
@export var alt_lines: Array[String] = []
## 상인이면 말을 걸 때 상점이 열린다 (lines 의 첫 줄이 상점 인사말)
@export var shop: bool = false
## 스토리 진행도별 대사: 깃발 → 대사 목록. 가진 깃발 중 목록에서 가장 뒤에 적힌 것의 대사를 말한다 (alt_flag 보다 먼저 본다)
## 그 대사로 말을 걸면 "talked:<id>:<깃발>" 이 남는다 (목표의 끝 조건에 쓴다)
@export var flag_lines: Dictionary = {}
## 말을 걸면 건네주는 아이템 id ("" = 없음) · 그 진행도가 있을 때만 ("" = 언제나). 한 번만 준다 ("got:<id>" 깃발)
@export var give_item: String = ""
@export var give_flag: String = ""
