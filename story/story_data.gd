class_name StoryData
extends Resource
## 스토리판 공통 설정·글. 실제 값은 res://data/story.tres
## 숨은 테크는 여기 글에도 절대 넣지 않는다.

## 타이틀 화면의 부제
@export var title_subtitle: String = ""
@export_group("체력 막대")
## 예전 하트 한 칸 = 체력 몇 점 (시작 체력 5칸 = 100, 갑옷·아티팩트의 최대 체력 +1 = +20, 회복 약병 1 = 20).
## 적마다 깎는 양은 data/enemies·projectiles 의 story_contact_damage·story_damage
@export var hp_unit: int = 20
## 막대 길이: 체력 1점에 몇 px (최대 체력이 늘면 막대가 길어진다) · 높이 · 숫자 보이기
@export var hp_bar_px_per_hp: float = 0.8
@export var hp_bar_height: int = 6
@export var hp_bar_fill: Color = Color(0.86, 0.25, 0.3)
@export var hp_bar_low: Color = Color(0.97, 0.45, 0.3)
@export var hp_bar_trail: Color = Color(0.98, 0.86, 0.7)
@export var hp_bar_back: Color = Color(0.08, 0.06, 0.1, 0.85)
@export var hp_bar_rim: Color = Color(0.45, 0.42, 0.5)
## 이 비율 아래면 막대가 깜빡인다 (위험)
@export var hp_bar_low_ratio: float = 0.25
## 저장에 이 깃발이 없으면 예전(하트) 저장 → 불러올 때 체력 × hp_unit
@export var hp_bar_flag: String = "hp_bar"
@export_group("")
@export_group("이름 정하기")
## 게임을 처음 켤 때 뜨는 이름 입력 창 (ui/name_entry_panel.gd). 정하면 바꿀 수 없다
@export var name_title: String = ""
@export var name_hint: String = ""
@export var name_max_chars: int = 8
## 쓸 수 있는 글자 (정규식 문자 묶음): 완성된 한글·영문·숫자
@export var name_allowed: String = ""
@export var text_name_invalid: String = ""
## 확인 질문 (%s = 이름) · 예 · 아니오
@export var text_name_confirm: String = ""
@export var text_name_yes: String = ""
@export var text_name_no: String = ""
## 타이틀 아래에 보이는 이름 (%s = 이름)
@export var title_name_text: String = ""
## 게임을 클리어하면(TO BE CONTINUED) 주인공 이름을 지운다 → 다음 판은 이름부터 (사용자 요청, 지금은 이름을 고정하지 않음)
@export var name_reset_on_clear: bool = false
## 개발자 초기화 (DevResetPanel): 비밀번호의 SHA-256 값 (비밀번호 글 자체는 두지 않는다) · 글
@export var dev_reset_hash: String = ""
@export var text_dev_button: String = ""
@export var text_dev_title: String = ""
@export var text_dev_hint: String = ""
@export var text_dev_wrong: String = ""
@export var text_dev_help: String = ""
@export var text_dev_done: String = ""
## 상점 (떠돌이 상인, NpcData.shop)
@export var shop: ShopData
## Windows exe 업데이트 (UpdateChecker): GitHub 저장소 "주인/이름" · 스토리판 릴리스 태그 앞부분 · 받을 파일 이름 · 받은 파일이 이보다 작으면 실패로 본다
@export var update_repo: String = ""
@export var update_tag_prefix: String = ""
@export var update_asset: String = ""
@export var update_min_bytes: int = 0
## 타이틀 글: 지금 버전 (%s) · 새 버전 있음 (%s 버전, %s 키) · 받는 중 (%d 퍼센트) · 확인 실패 · 받기 실패
@export var text_version: String = ""
@export var text_update_available: String = ""
@export var text_update_downloading: String = ""
@export var text_update_check_failed: String = ""
@export var text_update_failed: String = ""
@export_group("")
## 프롤로그(연구소 지하) 맵. 스피드런판 튜토리얼과 따로 둔다 (기술을 자연스럽게 익히게 다시 짠 것)
@export var prologue: TutorialData
## 골렘에게 쓰러진 뒤: 화면이 어두워진 채 머무는 시간 → 같은 자리에서 깨어나며 밝아지는 시간 (초, 글자 없음)
@export var prologue_dark_seconds: float = 0.0
@export var prologue_wake_seconds: float = 0.0
## 사다리를 오를 때 어두워지는 시간 / 바깥 세상에서 밝아지는 시간 (초)
@export var ladder_fade_out_seconds: float = 0.0
@export var ladder_fade_in_seconds: float = 0.0
## 웨이스톤 순간이동 연출 (TeleportFx, 틱): 마법진 그리기 → (떠날 때) 위로 오르며 원통 → 빛줄기로 가늘어짐
##   / (도착할 때) 빛줄기가 내려옴 → 원통으로 넓어짐 → 가루로 흩어짐
@export var teleport_circle_ticks: int = 0
@export var teleport_rise_ticks: int = 0
@export var teleport_narrow_ticks: int = 0
@export var teleport_line_ticks: int = 0
@export var teleport_widen_ticks: int = 0
@export var teleport_scatter_ticks: int = 0
## 마법진 반지름 (px, 캐릭터 크기) · 원통 높이 (px, 캐릭터 키) · 흩어지는 가루 수
@export var teleport_ring_radius: float = 0.0
@export var teleport_height: float = 0.0
@export var teleport_particles: int = 0
## 떠난 뒤 화면이 살짝 어두워지는 정도(0~1)·시간, 도착하며 다시 밝아지는 시간 (초)
@export var teleport_dim_alpha: float = 0.0
@export var teleport_dim_seconds: float = 0.0
@export var teleport_brighten_seconds: float = 0.0
## 마법진을 주인공 위치(몸 판정 가운데)에서 아래로 내리는 거리 (px) → 발바닥 높이에 그려지게
@export var teleport_ground_offset: float = 0.0
## 사다리 앞 표시 (%s = 상호작용 키 이름)
@export var text_climb: String = ""
## 스토리 트리거 id → 화면 위쪽에 차례로 흘러가는 글 (Array[String]). 게임을 멈추지 않는다
@export var lines: Dictionary = {}
## 글 한 줄이 떠 있는 틱
@export var line_ticks: int = 0
## 전투 중 판정: 플레이어를 본 적이 이 거리(px) 안에 살아 있으면 전투 중
@export var combat_radius: float = 0.0
## 전투 중이라 스킬 창을 못 열 때 잠깐 보여주는 글
@export_multiline var skill_locked_notice: String = ""
## 프롤로그가 끝난 뒤 깨어나는 지역 id
@export var after_prologue_area: String = ""
## 웨이스톤에 닿았다고 보는 거리 / 획득물을 줍는 거리 / NPC 에게 말을 걸 수 있는 거리 (px)
@export var waystone_radius: float = 0.0
@export var pickup_radius: float = 0.0
@export var talk_radius: float = 0.0
## 건물 문: 문 앞으로 보는 거리(px) · 위로 이만큼(틱) 밀면 들어간다 · 앞에 뜨는 글 (%s = 상호작용 키)
@export var door_reach_px: float = 0.0
@export var door_push_ticks: int = 0
@export var text_enter_door: String = ""
## 건물 안 출입구 앞에 뜨는 글 (%s = 상호작용 키). 출입구 칸에서 E 를 누르거나 바깥 쪽으로 잠깐 밀면 나간다
@export var text_exit_door: String = ""
## 건물에 들어가고 나올 때 화면이 어두워지는 시간 · 다시 밝아지는 시간 (초)
@export var door_fade_out_seconds: float = 0.0
@export var door_fade_in_seconds: float = 0.0
## 건물 안 출입구로 들어오는 바깥 빛 (더하기 합성): 색 · 출입구에서 방 안쪽으로 닿는 길이(px) · 끝에서 옆으로 퍼지는 폭(px)
@export var exit_light_color: Color = Color(0, 0, 0, 0)
@export var exit_light_length_px: float = 0.0
@export var exit_light_spread_px: float = 0.0
## 적이 떨어뜨린 수집품이 플레이어 쪽으로 끌려오기 시작하는 거리(px) · 끌려오는 속도(px/초)
@export var loot_magnet_px: float = 0.0
@export var loot_magnet_speed: float = 0.0
## 상자 앞 표시 (%s = 상호작용 키 이름). 무엇이 들었는지는 보이지 않는다
@export var text_open_chest: String = ""
## 머리 위 획득 알림 (%s = 아이템 이름) · 개수가 2 이상일 때 (%s 이름, %d 개수)
@export var text_gained: String = ""
@export var text_gained_many: String = ""
## 대화가 끝난 뒤 이 틱 동안은 다시 말을 걸지 않는다 (대사를 넘긴 키 입력이 곧바로 다시 말을 걸지 않게)
@export var talk_cooldown_ticks: int = 0
## %s = 지도 키 이름
@export var text_waystone_activated: String = ""
@export var text_item_picked: String = ""
@export var text_cannot_teleport: String = ""
@export var text_no_waystone: String = ""
## 지도 화면을 처음 열 때 맵 한 칸의 크기 (px)
@export var map_tile_px: int = 1
## 지도 확대 단계들 (한 칸 px). 이보다 작은 "전체 보기" 단계가 맨 앞에 자동으로 붙는다
@export var map_zoom_levels: Array[float] = []
## 지도에서 맵 한 칸이 이 크기(px) 이상일 때 작은 지역 이름이 나온다 (그보다 작게 보면 묶음 이름만)
@export var map_area_names_px: float = 0.0
## 지도를 밝히는 원: 탑 하나가 밝히는 반지름, 처음에 연구소 둘레를 밝히는 반지름, 가장자리가 흐려지는 폭 (칸)
@export var map_reveal_radius: float = 0.0
@export var map_start_radius: float = 0.0
@export var map_reveal_fade: float = 0.0
## 지도에서 가리키는 곳(마우스)이 지명에 이 거리(px) 안으로 오면 그 지명이 뜬다
@export var map_label_radius_px: float = 0.0
## 지도에 꽂을 수 있는 핀 수, 다 찼을 때의 글 (%d = 핀 수)
@export var map_max_pins: int = 0
@export var text_pins_full: String = ""
## 바깥 세상에서 전투 중이 아니면 이 시간(초)마다 탄창을 가득 채운다 (0 = 끔)
@export var auto_reload_seconds: float = 0.0
@export var text_reloaded: String = ""
## 챕터 (사용자 요청: 지금까지가 프롤로그): 이 자료를 읽으면 그 글이 다 흘러간 뒤(chapter_start_delay_seconds)
## 챕터 제목 카드가 뜨고 진행도 chapter_flag 가 생긴다 → 챕터 목표·대사가 열린다. 게임은 그대로 이어진다
@export var chapter_start_document: String = ""
@export var chapter_start_delay_seconds: float = 0.0
@export var chapter_flag: String = ""
@export var chapter_card_top: String = ""
@export var chapter_card_title: String = ""
@export var chapter_card_seconds: float = 0.0
## 카드가 뜬 뒤 흘러가는 글 (lines 의 id)
@export var chapter_start_story: String = ""
## 이 자료를 읽으면 그 글이 다 흘러간 뒤(ending_delay_seconds) 끝 글을 보여주고 타이틀로
@export var ending_document: String = ""
@export var ending_delay_seconds: float = 0.0
@export_multiline var ending_text: String = ""
## 이번 범위의 끝 글(AreaExitData.end_text)이 떠 있는 시간 (초). 그 뒤 타이틀로
@export var end_seconds: float = 0.0


@export_group("안내")
## 바깥 세상에서 탄약이 0 일 때 아래에 띄우는 글 (탄약이 생기면 사라진다)
@export var text_ammo_empty: String = ""
## 프롤로그에서 쓰러지면 들어와 있던 구역 입구에서 다시 시작할 때 잠깐 뜨는 글
@export var text_checkpoint: String = ""
## 지금 할 일 (위에서부터 차례로). ObjectiveData
@export var objectives: Array[ObjectiveData] = []
## 목표 줄 앞에 붙는 말
@export var objective_prefix: String = ""
## 목표 자리에 이 거리(px) 안으로 오면 그 목표는 끝 (done_flag 가 없는 목표)
@export var objective_reach_px: float = 0.0
## 화면 가장자리 화살표가 가장자리에서 떨어진 거리 (px) · 목표가 화면 안에 있을 때 그 위에서 통통 튀는 표시의 높이·폭(px)·주기(초)
@export var objective_edge_margin: float = 0.0
@export var objective_marker_height: float = 0.0
@export var objective_marker_bob: float = 0.0
@export var objective_marker_period: float = 0.0
## 목표 화살표를 몇 배로 그릴지 (정수 배율 → 도트가 흐려지지 않고 또렷하게 커진다)
@export var objective_arrow_scale: int = 1
