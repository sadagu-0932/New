class_name FeelData
extends Resource
## 화면 연출 수치 (화면 흔들림·번쩍임·잔상). 게임 로직·기록에는 영향 없음.
## 실제 값은 res://data/feel.tres

@export_group("화면 흔들림 (세기 px, 시간 초)")
@export var shake_hit: Vector2 = Vector2.ZERO
@export var shake_perfect: Vector2 = Vector2.ZERO
@export var shake_execute: Vector2 = Vector2.ZERO
@export var shake_groggy: Vector2 = Vector2.ZERO
@export var shake_enemy_death: Vector2 = Vector2.ZERO

@export_group("화면 번쩍임 (불투명도, 시간 초)")
@export var flash_perfect: Vector2 = Vector2.ZERO
@export var flash_hit: Vector2 = Vector2.ZERO

@export_group("망토 (움직임에 따라 휘날림, 화면 표시만)")
## 스프링 세기: 클수록 빨리 따라감
@export var cloak_stiffness: float = 0.0
## 감쇠: 클수록 덜 출렁임 (0~1)
@export var cloak_damping: float = 0.0
## 이동 속도(달리기 = 1)일 때 목표 기울기 (0 늘어짐 ~ 3 펄럭)
@export var cloak_run_lean: float = 0.0
## 위아래로 움직일 때 반영 비율
@export var cloak_vertical_factor: float = 0.0
## 회피·돌진 중 목표 기울기
@export var cloak_dodge_lean: float = 0.0
## 뒤로 걸을 때(조준 반대 방향) 몸 쪽으로 눌리는 정도
@export var cloak_backpedal_lean: float = 0.0

@export_group("플레이어 그림 방향 (화면 표시만)")
## 조준이 세로로 이 배율 이상 기울면 정면/뒷모습 (|y| > |x| × 값)
@export var view_switch_ratio: float = 0.0
## 방향이 바뀌는 경계에서 지금 그림을 유지하는 여유 (0.2 = 20%)
@export var view_hysteresis: float = 0.0

@export_group("총 (화면 표시만)")
## 총이 떠 있는 거리 (가슴 높이 중심에서 px)
@export var gun_orbit_radius: float = 0.0
## 떠다니며 위아래로 움직이는 폭 (px) / 한 번 오르내리는 시간 (틱)
@export var gun_hover_px: float = 0.0
@export var gun_hover_period_ticks: float = 0.0
## 쏠 때 총이 뒤로 밀리는 거리 (px)
@export var gun_recoil_px: float = 0.0
## 반동이 돌아오는 비율 (매 틱 곱함, 작을수록 빨리 돌아옴)
@export var gun_recoil_return: float = 0.0
## 스토리판: 근접 = 총으로 후려치기. 휘두르는 동안 총이 조준 방향을 가로질러 도는 각도(도)와 몸에서의 거리(px)
@export var gun_swing_arc_deg: float = 0.0
## 벤 나무가 옆으로 넘어가며 사라지는 시간 (초, 화면 표시 전용)
@export var tree_fall_seconds: float = 0.0
@export var gun_swing_reach: float = 0.0

@export_group("탄 꼬리")
## 탄 꼬리 잔상이 사라지는 시간 (초)
@export var bullet_trail_fade_seconds: float = 0.0

@export_group("잔상 (회피·돌진 중)")
## 몇 틱마다 잔상을 남길지
@export var afterimage_interval_ticks: int = 0
## 잔상이 사라지는 시간 (초)
@export var afterimage_fade_seconds: float = 0.0

@export_group("보스 체력바")
## 지연 체력바: 맞은 뒤 줄어든 만큼이 밝게 남아 있는 시간 (초) → 그다음 이 속도(막대 전체 비율/초)로 따라 줄어든다
@export var boss_bar_trail_delay: float = 0.0
@export var boss_bar_trail_speed: float = 0.0

@export_group("글자 바탕")
## 안내·자막·알림 글 뒤 어두운 네모 바탕 (배경이 복잡해도 글이 잘 읽히게): 색 · 1px 테두리 색 · 글자와의 여백(px)
@export var text_box_color: Color = Color(0, 0, 0, 0)
@export var text_box_border: Color = Color(0, 0, 0, 0)
@export var text_box_padding: Vector2 = Vector2.ZERO

@export_group("발밑 그림자")
## 주인공·적·주민 발밑 그림자의 진하기 (0~1, 배경과 캐릭터를 떼어 보이게)
@export var char_shadow_alpha: float = 0.0

@export_group("회피 쿨타임 막대")
## 발밑 막대 자리(플레이어 기준 px) · 크기 · 바탕 · 차오르는 색 · 다 찼을 때 반짝이는 색과 시간(초)
@export var dodge_meter_offset: Vector2 = Vector2.ZERO
@export var dodge_meter_size: Vector2 = Vector2.ZERO
@export var dodge_meter_back: Color = Color(0, 0, 0, 0)
@export var dodge_meter_fill: Color = Color(0, 0, 0, 0)
@export var dodge_meter_flash: Color = Color(0, 0, 0, 0)
@export var dodge_meter_flash_seconds: float = 0.0

@export_group("근접 범위 고리")
## 휘두르는 동안 판정 원 테두리 색 (알파 = 진하기)
@export var melee_ring_color: Color = Color(0, 0, 0, 0)

@export_group("머리 위 글")
## 획득 알림 등이 떠 있는 시간(초) · 그동안 오르는 높이(px) · 플레이어 발에서 처음 뜨는 높이(px) · 여러 개일 때 쌓이는 간격(px)
@export var float_text_seconds: float = 0.0
@export var float_text_rise: float = 0.0
@export var float_text_height: float = 0.0
@export var float_text_stack: float = 0.0

@export_group("정예 적")
## 정예(강해진 적) 몸 그림에 곱하는 색 (붉은 기) · 머리 위 마석 색 · 몸 위로 띄우는 높이(px) · 숨쉬는 주기(초)
@export var elite_tint: Color = Color.WHITE
@export var elite_mark_color: Color = Color.WHITE
@export var elite_mark_height: float = 0.0
@export var elite_mark_period: float = 1.0
