class_name FurnitureData
extends Resource
## 집 안 가구 (맵 글자 → 그림·막힘). 실제 값은 res://data/furniture.tres
## kinds: 글자 → { "sprite": furniture 시트의 이름, "block": 막는 네모 Rect2 (그 칸 왼쪽 위 기준 px, 크기 0 = 안 막음) }

@export var kinds: Dictionary = {}
