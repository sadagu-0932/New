class_name SaveConfig
extends Resource
## 스토리판 저장 규칙. 실제 값은 res://data/save.tres

## 저장 파일 폴더
@export var save_dir: String = "user://saves"
## 자동저장 칸 수 (수동 1칸은 따로 → 합쳐서 저장 칸 수)
@export var auto_slots: int = 0
## 자동저장 검사 주기 (초, 게임이 멈춰 있는 시간은 세지 않는다)
@export var autosave_interval_seconds: float = 0.0
## 마지막 저장 위치에서 이 거리(px) 넘게 움직였으면 "좌표가 변했다"로 본다
@export var min_move_distance: float = 0.0
## 저장 알림 글이 떠 있는 시간 (초)
@export var toast_seconds: float = 0.0
## 저장 종류 → 목록에 보일 이름
@export var kind_names: Dictionary = {}
@export var text_saved_manual: String = ""
@export var text_saved_auto: String = ""
@export var text_cannot_save: String = ""
@export var text_no_saves: String = ""
## 예전 저장의 진행도 깃발 이름 바꾸기 (예전 이름 → 지금 이름). 건물 안이 생기면서 연구소 상자 둘이 연구소 안으로 옮겨져
## 바깥 상자 번호가 당겨졌다 → 예전 저장의 "열린 상자" 깃발을 지금 번호로 옮긴다.
## 깃발 legacy_skip_flag 가 있는 저장(이미 지금 번호로 된 저장)이나, 옮긴 뒤 남기는 깃발 legacy_done_flag 가 있으면 건너뛴다
@export var legacy_flag_renames: Dictionary = {}
@export var legacy_skip_flag: String = ""
@export var legacy_done_flag: String = ""
