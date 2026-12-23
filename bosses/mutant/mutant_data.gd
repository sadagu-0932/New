class_name MutantData
extends EnemyData
## 변이체 (챕터 1 보스, 제2연구소) 수치. 실제 값은 res://data/bosses/mutant.tres
## 공통 적 수치(체력·크기·시야 등)는 EnemyData 에 있다.

## 보스 체력바 위에 뜨는 이름
@export var display_name: String = ""
## 이 거리(px) 안에 오면 깨어난다 · 깨어나서 움직이기까지 틱
@export var wake_radius: float = 0.0
@export var intro_ticks: int = 0
## 패턴 사이 쉬는 틱 (2페이즈는 phase2_speed 로 나눈다)
@export var rest_ticks: int = 0
## 패턴이 쓰는 탄 · 탄이 나오는 거리(px)
@export var projectile: ProjectileData
@export var muzzle_offset: float = 0.0

@export_group("돌진")
## 예고(몸을 웅크림) 틱 · 돌진 틱 · 돌진 속도(px/s) · 돌진 중 양옆으로 탄을 흘리는 간격(틱, 0 = 안 흘림)
@export var dash_windup_ticks: int = 0
@export var dash_ticks: int = 0
@export var dash_speed: float = 0.0
@export var dash_trail_interval_ticks: int = 0
## 돌진 뒤 멈칫하는 틱 (이때 때리기 좋다)
@export var dash_recover_ticks: int = 0

@export_group("부채꼴")
## 조준 부채꼴: 탄 수 · 퍼짐(도) · 연발 횟수 · 간격 (느린 탄이라 튕겨내기 좋다)
@export var fan_bullets: int = 0
@export var fan_spread_deg: float = 0.0
@export var fan_volleys: int = 0
@export var fan_interval_ticks: int = 0

@export_group("고리")
## 원형: 탄 수 · 연발 횟수 · 간격 · 연발마다 돌리는 각도(도)
@export var ring_bullets: int = 0
@export var ring_volleys: int = 0
@export var ring_interval_ticks: int = 0
@export var ring_rotation_deg: float = 0.0

@export_group("2페이즈: 결정 장막")
## 체력이 이 비율 아래로 떨어지면 2페이즈 (결정 장막이 돋아난다)
@export var phase2_hp_ratio: float = 0.5
## 2페이즈 패턴 빠르기 배율
@export var phase2_speed: float = 1.0
## 장막을 깨는 데 필요한 반사탄(튕겨낸 탄) 수 — 일반 탄·근접은 장막에 막힌다
@export var shield_hits: int = 0
## 장막이 깨진 뒤 비틀거리는 틱 (공격 안 함, 받는 피해 배율 stagger_damage_mult) · 장막이 다시 돋기까지 틱
@export var stagger_ticks: int = 0
@export var stagger_damage_mult: float = 1.0
@export var shield_regrow_ticks: int = 0
## 2페이즈 나선: 지속 틱 · 간격 · 팔 수 · 발사마다 회전(도)
@export var spiral_ticks: int = 0
@export var spiral_interval_ticks: int = 0
@export var spiral_arms: int = 0
@export var spiral_rotation_deg: float = 0.0

@export_group("쓰러짐")
## 체력 0 → 무너지는 데 걸리는 틱 · 떨어뜨리는 아이템 id · 쓰러뜨렸다는 진행도
@export var collapse_ticks: int = 0
@export var drop_item: String = ""
@export var cleared_flag: String = ""
