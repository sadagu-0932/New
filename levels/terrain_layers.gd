class_name TerrainLayers
extends RefCounted
## 땅 종류 경계를 이중 격자로 그린다 (화면 표시 전용, 충돌 없음).
## 모서리 타일 하나가 칸 네 개의 1/4 씩을 덮는다 → 경계가 칸 경계를 따라가되 모서리가 둥글고 살짝 굽는다
## (계단처럼 각진 물가·흙길·바위 언덕 대신 둥근 모양).
##
## 땅 그림(terrain_*.png/json, tools/world_art.py 가 만든다)마다 TileMapLayer 하나. 칸 타일 층의 바닥 바로 위에 넣는다.
## 모서리 번호 = 왼쪽 위 칸 1 · 오른쪽 위 2 · 왼쪽 아래 4 · 오른쪽 아래 8 (그 칸이 그 땅이면 켬).
## 넓은 세상을 한꺼번에 채우지 않고, NatureRenderer 가 화면에 가까워진 조각만 fill_chunk 로 채운다.
##
## 어느 칸이 어느 땅인지:
##   terrain_lush   타일셋 meta "lush" 인 칸 중 부드러운 잡음이 높은 자리 (무성한 풀)
##   그 밖          타일셋 meta "dual" 이 그 이름인 칸 (meta "dual_cells": "wall" 이면 벽 칸만, "pit" 이면 물 칸만)

const LUSH := "terrain_lush"
const LUSH_SEED := 31

var renderer: NatureRenderer
var art: WorldArtData
var map: LevelMap
## 땅 그림 이름들 (아래에서 위 순서) · 이름마다 { "layer", "tiles", "variants", "interior", "slices" }
var names: Array[String] = []
var _info: Array[Dictionary] = []
## 칸마다 켜진 땅 비트 (255 = 아직 안 셈)
var _cell_bits: PackedByteArray
## 채운 조각
var _filled: Dictionary = {}


func _init(owner: NatureRenderer, tiles_root: Node2D, theme: ThemeData) -> void:
	renderer = owner
	art = owner.art
	map = owner.map
	_cell_bits = PackedByteArray()
	_cell_bits.resize(map.width * map.height)
	_cell_bits.fill(255)
	# 이 맵에서 쓰는 땅 그림만 (타일셋 meta 의 dual + 무성한 풀)
	var used: Dictionary = {}
	for info: Dictionary in (tiles_root.get_meta(&"sets") as Dictionary).values():
		var meta: Dictionary = info["meta"]
		if meta.has("dual"):
			used[String(meta["dual"])] = true
		if bool(meta.get("lush", false)):
			used[LUSH] = true
	var insert_at := 1
	for terrain_name in art.terrain_order:
		if not used.has(terrain_name):
			continue
		var meta := theme.load_json(terrain_name)
		var texture := theme.load_texture(terrain_name)
		if meta.is_empty() or texture == null:
			continue
		var layer := TileMapLayer.new()
		layer.name = terrain_name
		layer.collision_enabled = false
		layer.tile_set = _tile_set(texture, meta)
		# 모서리 (i, j) 의 타일이 칸 경계 교차점을 가운데로 놓이게 반 칸 당긴다
		layer.position = -Vector2.ONE * LevelMap.TILE_SIZE * 0.5
		tiles_root.add_child(layer)
		# 칸 바닥 층(Floor) 바로 위, 덧그림·벽 층 아래
		tiles_root.move_child(layer, insert_at)
		insert_at += 1
		names.append(terrain_name)
		_info.append({"layer": layer, "tiles": meta.get("tiles", {}), "variants": int(meta.get("variants", 1)),
			"interior": int(meta.get("interior", 1)), "slices": int(meta.get("slices", 0))})


static func _tile_set(texture: Texture2D, meta: Dictionary) -> TileSet:
	var size := int(meta.get("tile_size", LevelMap.TILE_SIZE))
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(size, size)
	var source := TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = Vector2i(size, size)
	tile_set.add_source(source, 0)
	var tiles: Dictionary = meta.get("tiles", {})
	for tile_name: String in tiles:
		var c: Array = tiles[tile_name]
		var coords := Vector2i(int(c[0]), int(c[1]))
		if not source.has_tile(coords):
			source.create_tile(coords)
	return tile_set


## 칸에 켜진 땅 비트 (names 순서)
func cell_bits(cell: Vector2i) -> int:
	if cell.x < 0 or cell.y < 0 or cell.x >= map.width or cell.y >= map.height:
		return 0
	var i := cell.y * map.width + cell.x
	var bits := _cell_bits[i]
	if bits != 255:
		return bits
	bits = 0
	var meta: Dictionary = renderer.set_meta_at(cell)
	var dual := String(meta.get("dual", ""))
	for k in names.size():
		var terrain_name := names[k]
		var on := false
		if terrain_name == LUSH:
			on = bool(meta.get("lush", false)) \
				and LevelBuilder.cell_noise(cell, art.lush_scale, LUSH_SEED) > art.lush_threshold
		elif terrain_name == dual:
			match String(meta.get("dual_cells", "")):
				"wall":
					on = map.is_wall(cell)
				"pit":
					on = map.is_pit(cell)
				_:
					on = true
		if on:
			bits |= 1 << k
	_cell_bits[i] = bits
	return bits


## 조각(chunk_cells x chunk_cells 모서리)을 채운다 (한 번만)
func fill_chunk(chunk: Vector2i) -> void:
	if _filled.has(chunk) or names.is_empty():
		return
	_filled[chunk] = true
	var n := art.chunk_cells
	for j in range(chunk.y * n, chunk.y * n + n):
		for i in range(chunk.x * n, chunk.x * n + n):
			_paint_vertex(Vector2i(i, j))


## 칸이 바뀌었을 때 그 칸의 네 모서리를 다시 고른다
func refresh_cell(cell: Vector2i) -> void:
	if cell.x < 0 or cell.y < 0 or cell.x >= map.width or cell.y >= map.height:
		return
	_cell_bits[cell.y * map.width + cell.x] = 255
	for v: Vector2i in [cell, cell + Vector2i.RIGHT, cell + Vector2i.DOWN, cell + Vector2i.ONE]:
		var n := art.chunk_cells
		if _filled.has(Vector2i(floori(float(v.x) / n), floori(float(v.y) / n))):
			_paint_vertex(v)


func _paint_vertex(v: Vector2i) -> void:
	if v.x < 0 or v.y < 0 or v.x > map.width or v.y > map.height:
		return
	var tl := cell_bits(v + Vector2i(-1, -1))
	var tr := cell_bits(v + Vector2i(0, -1))
	var bl := cell_bits(v + Vector2i(-1, 0))
	var br := cell_bits(v)
	for k in names.size():
		var bit := 1 << k
		var mask := (1 if tl & bit else 0) | (2 if tr & bit else 0) | (4 if bl & bit else 0) | (8 if br & bit else 0)
		var info := _info[k]
		var layer: TileMapLayer = info["layer"]
		if mask == 0:
			layer.erase_cell(v)
			continue
		var tile_name: String
		var slices: int = info["slices"]
		if slices > 0:
			var variant := 0 if mask == 15 else LevelBuilder.cell_hash(v, 77) % int(info["variants"])
			tile_name = "m%d_%d_%d_%d" % [mask, variant, posmod(v.x, slices), posmod(v.y, slices)]
		else:
			var count: int = info["interior"] if mask == 15 else info["variants"]
			tile_name = "m%d_%d" % [mask, LevelBuilder.cell_hash(v, 77) % count]
		var c: Array = (info["tiles"] as Dictionary).get(tile_name, [])
		if c.is_empty():
			layer.erase_cell(v)
		else:
			layer.set_cell(v, 0, Vector2i(int(c[0]), int(c[1])))
