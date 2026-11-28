class_name WorldArtData
extends Resource
## 바깥 세상 그림 수치 (화면 표시 전용 — 게임 로직·리플레이에 영향 없음).
## 나무·덤불·수풀·땅 장식은 NatureRenderer, 땅 종류 경계는 LevelTerrain(이중 격자), 구름 그림자는 CloudShadows.

## 켜기 (끄면 예전처럼 칸 타일만)
@export var enabled: bool = true

@export_group("조각 그리기")
## 한 조각(따로 그리는 묶음)의 칸 수 (가로·세로)
@export var chunk_cells: int = 16
## 화면 밖으로 몇 조각까지 미리 그려 두는지
@export var chunk_margin: int = 1
## 플레이어보다 앞에 그리는 층(나무 수관이 위쪽 칸으로 넘친 부분)의 z
@export var overhang_z: int = 4

@export_group("나무")
## 나무 줄기 위치 흔들림 (px, 칸마다 섞인 값)
@export var tree_jitter: Vector2i = Vector2i(2, 1)
## 수관 가운데가 칸 위쪽 경계에서 얼마나 떨어져 있는지 (px, 음수 = 위)
@export var crown_offset_y: int = -1
## 그림자 색 (반투명)
@export var shadow_color: Color = Color(0.106, 0.188, 0.176, 0.45)
## 나무 그림자 위치 (밑동에서, px)
@export var tree_shadow_offset: Vector2 = Vector2(3, 0)

@export_group("땅 장식")
## 장식 종류(타일셋 meta 의 decor) → 칸마다 장식이 놓일 확률 (한 칸에 두 번 굴림)
@export var decor_chance: Dictionary = {
	"grass": 0.38, "path": 0.14, "trail": 0.3, "village": 0.08, "rock": 0.12, "water": 0.04,
}
## 풀밭 장식 중 꽃 무리 비율 · 숲 가장자리에서 고사리·버섯이 될 비율 · 물가 갈대 확률
@export var flower_ratio: float = 0.11
@export var forest_edge_ratio: float = 0.3
@export var shore_chance: float = 0.3

@export_group("무성한 풀 자리")
## 부드러운 잡음 크기(칸) · 이 값보다 높은 곳에 짙은 풀 덩어리
@export var lush_scale: float = 5.0
@export var lush_threshold: float = 0.6

@export_group("이중 격자 경계")
## 아래에서 위로 그리는 순서 (뒤에 올수록 위). terrain_lush 는 잡음 자리, 나머지는 타일셋 meta 의 dual
@export var terrain_order: Array[String] = [
	"terrain_lush", "terrain_water", "terrain_railbed", "terrain_village", "terrain_path", "terrain_trail", "terrain_yard", "terrain_rock",
]

@export_group("구름 그림자")
@export var clouds: bool = true
## 그림자 진하기 (0~1) · 구름 크기(px) · 바람(px/초) · 덮는 비율(높을수록 구름이 적다) · 가장자리 흐림 폭
@export var cloud_alpha: float = 0.16
@export var cloud_scale: float = 260.0
@export var cloud_wind: Vector2 = Vector2(5.0, 1.5)
@export var cloud_threshold: float = 0.56
@export var cloud_softness: float = 0.1
@export var cloud_color: Color = Color(0.106, 0.118, 0.2, 1)
@export var cloud_z: int = 6
