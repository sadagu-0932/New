class_name LevelBuilder
extends RefCounted
## LevelMap → 타일맵 노드. 타일셋도 코드로 만든다 (에디터 없이 수정 가능하게).
## 바닥 레이어(충돌 없음) + 벽 레이어(벽: WORLD 충돌, 구덩이: PIT 충돌) 두 장.
##
## 타일셋(이름.json 의 tiles)에 아래 이름이 있으면 골라 쓰고, 없으면 기본 타일로 돌아간다:
##   바닥   floor · floor_alt · floor_alt2 · floor_alt3 (칸 좌표로 섞음) · floor_shadow (벽 바로 아래 칸)
##          floor_stump (베어 낸 나무 자리) · floor_exit (건물 안 출입구 칸 E — 문 앞 깔개)
##   벽 윗면 wall_top + 열린 쪽 글자 n·s·w·e (예: wall_top_nw). s = 바로 아래가 벽 앞면(처마)
##   벽 앞면 wall_face · wall_face_l · wall_face_r (줄의 양 끝) · wall_face_door (줄 가운데) · wall_face_window
##          wall_face_alt1~3 (문이 없는 타일셋에서 칸 좌표로 섞음)
##   meta "connect_floor": true 면 바닥이 이웃과 이어진다 (철길): floor_ + 이어진 쪽 글자 n·s·w·e (예: floor_we, floor_ne)
##   meta "wall_over_floor": true 면 벽 칸 밑에도 바닥을 깐다 (나무처럼 가장자리가 뚫린 그림용)
##   meta "edge_floor": true 면 다른 타일 그림과 맞닿은 쪽에 풀이 번진 가장자리를 쓴다 (흙길·마을 흙): floor_edge_ + 맞닿은 쪽 글자
##   물(pit)은 물이 아닌 쪽마다 물가를 그린다: pit_ + 그 쪽 글자 (pit_n, pit_sw 등). 숲 지붕 안쪽은 wall_top_alt1·2 를 섞는다
##   meta "floor_slices": [벌 수, n] 면 바닥은 큰 무늬를 n x n 으로 자른 조각 floor_s{벌}_{x%n}_{y%n} (이음매 없이 이어진다)
##   meta "hidden_walls": true 면 벽은 그림 없는 충돌 타일 wall_hidden (나무·바위는 NatureRenderer·이중 격자가 그린다)
##   meta "base_floor": true 면 바닥 칸은 기본 타일 그림의 바닥(풀밭)으로 깐다 (그 땅은 이중 격자가 그 위에 그린다)
##   meta "overlay_prefix" (connect_floor 와 함께) 면 이어지는 그림(철길)을 바닥 대신 덧그림 층에 prefix + 이어진 쪽 글자로
## 한 맵에 타일 그림을 여러 개 섞어 쓸 수 있다 (구역마다 다른 그림): 칸마다 pick 이 고른다.

const FLOOR := "Floor"
const WALLS := "Walls"
## 바닥 위 덧그림 층 (철길처럼 바닥 무늬 위에 얹는 그림, 충돌 없음)
const OVERLAY := "Overlay"


## tilesets: 쓸 타일 그림들 (첫 번째가 기본). pick: 칸(Vector2i) → 타일 그림 이름 (없으면 전부 기본)
static func build(map: LevelMap, theme: ThemeData, tilesets: Array[String] = ["tiles"], pick: Callable = Callable()) -> Node2D:
	var root := Node2D.new()
	root.name = "Tiles"
	var tile_set := _new_tile_set(int(theme.load_json(tilesets[0]).get("tile_size", LevelMap.TILE_SIZE)))
	# 타일 그림 이름 → { "source": 소스 번호, "tiles": 이름 → 좌표, "over_floor": 벽 밑에도 바닥을 까는지 }
	var sets: Dictionary = {}
	for i in tilesets.size():
		var meta := theme.load_json(tilesets[i])
		_add_source(tile_set, i, theme.load_texture(tilesets[i]), meta)
		sets[tilesets[i]] = {"source": i, "tiles": meta.get("tiles", {}), "over_floor": bool(meta.get("wall_over_floor", false)),
			"connect": bool(meta.get("connect_floor", false)), "edge": bool(meta.get("edge_floor", false)),
			"name": tilesets[i], "meta": meta}
	root.set_meta(&"sets", sets)
	root.set_meta(&"default_set", tilesets[0])
	root.set_meta(&"pick", pick)

	var floor_layer := TileMapLayer.new()
	floor_layer.name = FLOOR
	floor_layer.tile_set = tile_set
	floor_layer.collision_enabled = false
	root.add_child(floor_layer)

	var overlay_layer := TileMapLayer.new()
	overlay_layer.name = OVERLAY
	overlay_layer.tile_set = tile_set
	overlay_layer.collision_enabled = false
	root.add_child(overlay_layer)

	var wall_layer := TileMapLayer.new()
	wall_layer.name = WALLS
	wall_layer.tile_set = tile_set
	root.add_child(wall_layer)

	for y in map.height:
		for x in map.width:
			paint(root, map, Vector2i(x, y))
	return root


static func _set_for(root: Node2D, cell: Vector2i) -> Dictionary:
	var sets: Dictionary = root.get_meta(&"sets")
	var pick: Callable = root.get_meta(&"pick")
	var set_name := String(pick.call(cell)) if pick.is_valid() else ""
	return sets.get(set_name, sets[root.get_meta(&"default_set")])


## 그 칸의 타일 그림 정보 (source · tiles · meta(json) · name)
static func set_info(root: Node2D, cell: Vector2i) -> Dictionary:
	return _set_for(root, cell)


## 기본 타일 그림 정보 (풀밭)
static func default_set(root: Node2D) -> Dictionary:
	var sets: Dictionary = root.get_meta(&"sets")
	return sets[root.get_meta(&"default_set")]


## 칸 하나를 (다시) 그린다. 맵이 바뀌었을 때(나무를 벰) 그 칸과 둘레 칸에 부른다
static func paint(root: Node2D, map: LevelMap, cell: Vector2i, stump: bool = false) -> void:
	var tile_info := _set_for(root, cell)
	var tiles: Dictionary = tile_info["tiles"]
	var source: int = tile_info["source"]
	var meta: Dictionary = tile_info["meta"]
	var floor_layer := root.get_node(FLOOR) as TileMapLayer
	var wall_layer := root.get_node(WALLS) as TileMapLayer
	var overlay_layer := root.get_node_or_null(OVERLAY) as TileMapLayer
	if overlay_layer != null:
		overlay_layer.erase_cell(cell)
	# 바닥 무늬를 가져올 그림: base_floor 면 기본 그림(풀밭) — 그 땅(마을 흙)은 이중 격자가 위에 그린다
	var base_floor := bool(meta.get("base_floor", false))
	var floor_info := default_set(root) if base_floor else tile_info
	var floor_tiles: Dictionary = floor_info["tiles"]
	var floor_source: int = floor_info["source"]
	if map.is_floor(cell):
		wall_layer.erase_cell(cell)
		var floor_name := _floor_name(floor_tiles, floor_info["meta"], map, cell, stump)
		if bool(tile_info["connect"]):
			# 이어지는 바닥(철길): 같은 그림이 놓인 이웃 쪽을 보고 곧은 것·꺾인 것을 고른다
			var suffix := ""
			for pair: Array in [["n", Vector2i.UP], ["s", Vector2i.DOWN], ["w", Vector2i.LEFT], ["e", Vector2i.RIGHT]]:
				if _set_for(root, cell + (pair[1] as Vector2i))["source"] == source:
					suffix += String(pair[0])
			var prefix := String(meta.get("overlay_prefix", ""))
			if prefix.is_empty():
				if tiles.has("floor_%s" % suffix):
					floor_name = "floor_%s" % suffix
			elif overlay_layer != null:
				# 바닥은 풀밭 그대로, 철길은 덧그림 층에
				var over_name := prefix + suffix
				if not tiles.has(over_name):
					over_name = prefix.trim_suffix("_")
				if tiles.has(over_name):
					overlay_layer.set_cell(cell, source, _coords(tiles, over_name))
		elif bool(tile_info.get("edge", false)) and floor_name != "floor_stump" and not base_floor:
			# 흙길·마을 흙: 다른 땅과 맞닿은 쪽에 풀이 번져 자연스럽게 이어진다
			var edge := ""
			for pair: Array in [["n", Vector2i.UP], ["s", Vector2i.DOWN], ["w", Vector2i.LEFT], ["e", Vector2i.RIGHT]]:
				var other := cell + (pair[1] as Vector2i)
				if _set_for(root, other)["source"] != source and not map.is_pit(other):
					edge += String(pair[0])
			if not edge.is_empty() and tiles.has("floor_edge_%s" % edge):
				floor_name = "floor_edge_%s" % edge
		floor_layer.set_cell(cell, floor_source, _coords(floor_tiles, floor_name))
	elif map.is_wall(cell):
		if bool(tile_info["over_floor"]):
			var under := "floor"
			if (floor_info["meta"] as Dictionary).has("floor_slices"):
				under = _floor_name(floor_tiles, floor_info["meta"], map, cell, false)
			floor_layer.set_cell(cell, floor_source, _coords(floor_tiles, under))
		wall_layer.set_cell(cell, source, _coords(tiles, _wall_name(tiles, meta, map, cell)))
	elif map.is_pit(cell):
		if bool(meta.get("hidden_walls", false)):
			# 물은 이중 격자(terrain_water)가 그린다: 칸에는 풀밭 + 그림 없는 구덩이 충돌만
			floor_layer.set_cell(cell, floor_source, _coords(floor_tiles, _floor_name(floor_tiles, floor_info["meta"], map, cell, false)))
			wall_layer.set_cell(cell, source, _coords(tiles, "pit"))
			return
		# 물: 물이 아닌 쪽마다 물가(풀둑·모래·거품), 안쪽은 칸 좌표로 물결을 섞는다
		var pit_name := "pit"
		var shore := ""
		for pair: Array in [["n", Vector2i.UP], ["s", Vector2i.DOWN], ["w", Vector2i.LEFT], ["e", Vector2i.RIGHT]]:
			if not map.is_pit(cell + (pair[1] as Vector2i)):
				shore += String(pair[0])
		if not shore.is_empty() and tiles.has("pit_%s" % shore):
			pit_name = "pit_%s" % shore
		elif not shore.is_empty() and shore.contains("n") and tiles.has("pit_n"):
			pit_name = "pit_n"
		elif tiles.has("pit_alt") and cell_hash(cell, 21) % 5 == 0:
			pit_name = "pit_alt"
		elif tiles.has("pit_alt2") and cell_hash(cell, 22) % 7 == 0:
			pit_name = "pit_alt2"
		wall_layer.set_cell(cell, source, _coords(tiles, pit_name))
	else:
		wall_layer.erase_cell(cell)


## 바탕 무늬 이름들 (floor, floor_b … floor_h) · 넓은 얼룩 무늬 (floor_p1 …)
const BASE_FLOORS: Array[String] = ["floor", "floor_b", "floor_c", "floor_d", "floor_e", "floor_f", "floor_g", "floor_h"]
const PATCH_FLOORS: Array[String] = ["floor_p1", "floor_p2", "floor_p3", "floor_p4"]


## 칸 좌표 → 0~(n-1) 섞인 정수 (게임 RNG 를 쓰지 않음. 선형 식처럼 대각선 줄무늬가 생기지 않게)
static func cell_hash(cell: Vector2i, seed: int = 0) -> int:
	var h := (cell.x * 374761393 + cell.y * 668265263 + seed * 1442695041) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return (h ^ (h >> 16)) & 0x7fffffff


## 부드러운 값 잡음 0~1 (scale 칸마다 격자, 사이는 매끄럽게) — 넓은 얼룩 자리
static func cell_noise(cell: Vector2i, scale: float, seed: int) -> float:
	var fx := cell.x / scale
	var fy := cell.y / scale
	var x0 := int(floor(fx))
	var y0 := int(floor(fy))
	var tx := fx - x0
	var ty := fy - y0
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a := float(cell_hash(Vector2i(x0, y0), seed) % 1000) / 999.0
	var b := float(cell_hash(Vector2i(x0 + 1, y0), seed) % 1000) / 999.0
	var c := float(cell_hash(Vector2i(x0, y0 + 1), seed) % 1000) / 999.0
	var d := float(cell_hash(Vector2i(x0 + 1, y0 + 1), seed) % 1000) / 999.0
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)


static func _floor_name(tiles: Dictionary, meta: Dictionary, map: LevelMap, cell: Vector2i, stump: bool) -> String:
	if stump and tiles.has("floor_stump"):
		return "floor_stump"
	# 건물 안 출입구 칸 (맵의 E): 문 앞 깔개 (타일 그림에 floor_exit 이 있을 때)
	if tiles.has("floor_exit") and map.char_at(cell) == "E":
		return "floor_exit"
	# 큰 무늬 조각: 칸 좌표로 이어 붙인다 (몇 벌 중 어느 것인지는 n x n 묶음마다 섞는다)
	var slices: Array = meta.get("floor_slices", [])
	if slices.size() == 2:
		var n := int(slices[1])
		var v := cell_hash(Vector2i(cell.x / n, cell.y / n), 9) % int(slices[0])
		return "floor_s%d_%d_%d" % [v, posmod(cell.x, n), posmod(cell.y, n)]
	if tiles.has("floor_shadow") and map.is_wall(cell + Vector2i.UP):
		return "floor_shadow"
	# 드문 장식 무늬 (꽃·돌멩이·배수구 등): 칸마다 섞인 값으로 고른다
	var h := cell_hash(cell, 11) % 23
	if h == 0:
		return "floor_alt"
	if h == 7 and tiles.has("floor_alt2"):
		return "floor_alt2"
	if h == 15 and tiles.has("floor_alt3"):
		return "floor_alt3"
	# 넓은 얼룩: 부드러운 잡음이 높은 곳엔 얼룩 무늬 (풀이 무성한 곳·밟혀 닳은 곳)
	if tiles.has("floor_p1") and cell_noise(cell, 7.0, 5) > 0.62:
		var patches: Array[String] = []
		for n in PATCH_FLOORS:
			if tiles.has(n):
				patches.append(n)
		return patches[cell_hash(cell, 3) % patches.size()]
	# 바탕 무늬: 있는 것 중에서 칸마다 섞는다
	var bases: Array[String] = []
	for n in BASE_FLOORS:
		if tiles.has(n):
			bases.append(n)
	return bases[cell_hash(cell, 1) % bases.size()]


## 벽 앞면인지: 벽이고 바로 아래가 바닥
static func _is_face(map: LevelMap, cell: Vector2i) -> bool:
	return map.is_wall(cell) and map.is_floor(cell + Vector2i.DOWN)


## 2층 벽인지 (타일 그림에 wall_face_upper 가 있을 때만): 앞면 바로 위이고, 그 위에도 벽(지붕)이 있다
static func _is_upper(tiles: Dictionary, map: LevelMap, cell: Vector2i) -> bool:
	return tiles.has("wall_face_upper") and map.is_wall(cell) and _is_face(map, cell + Vector2i.DOWN) \
		and map.is_wall(cell + Vector2i.UP)


## 앞면이나 2층 벽 (지붕 처마가 이 위에 온다)
static func _is_front(tiles: Dictionary, map: LevelMap, cell: Vector2i) -> bool:
	return _is_face(map, cell) or _is_upper(tiles, map, cell)


static func _wall_name(tiles: Dictionary, meta: Dictionary, map: LevelMap, cell: Vector2i) -> String:
	if bool(meta.get("hidden_walls", false)) and tiles.has("wall_hidden"):
		return "wall_hidden"
	if _is_face(map, cell):
		return _face_name(tiles, map, cell)
	if _is_upper(tiles, map, cell):
		# 2층 벽: 아래층 앞면 줄을 따라 (문 위는 간판, 창문 위는 창문, 양끝은 기둥)
		var below := _face_name(tiles, map, cell + Vector2i.DOWN)
		var upper := {"wall_face_door": "wall_face_upper_door", "wall_face_window": "wall_face_upper_window",
			"wall_face_l": "wall_face_upper_l", "wall_face_r": "wall_face_upper_r"}.get(below, "wall_face_upper") as String
		if below.begins_with("wall_face_alt"):
			# 집 안 뒷벽: 아래층 무늬마다 위층 무늬(액자·창문·시계)를 따로 섞는다
			upper = "wall_face_upper_alt%d" % (cell_hash(cell, 43) % 3 + 1) if cell_hash(cell, 44) % 3 == 0 else "wall_face_upper"
		return upper if tiles.has(upper) else "wall_face_upper"
	# 윗면: 열린 쪽(벽이 아닌 쪽)에 따라 가장자리 그림을 고른다
	var suffix := ""
	if not map.is_wall(cell + Vector2i.UP):
		suffix += "n"
	if _is_front(tiles, map, cell + Vector2i.DOWN):
		suffix += "s"
	if not map.is_wall(cell + Vector2i.LEFT):
		suffix += "w"
	if not map.is_wall(cell + Vector2i.RIGHT):
		suffix += "e"
	var tile_name := "wall_top_%s" % suffix
	if suffix.is_empty():
		# 안쪽 윗면: 칸 좌표로 무늬를 섞는다 (숲 지붕이 한 장처럼 반복되지 않게)
		var h := cell_hash(cell, 31) % 3
		if h == 1 and tiles.has("wall_top_alt1"):
			return "wall_top_alt1"
		if h == 2 and tiles.has("wall_top_alt2"):
			return "wall_top_alt2"
		return "wall_top"
	return tile_name if tiles.has(tile_name) else "wall_top"


static func _face_name(tiles: Dictionary, map: LevelMap, cell: Vector2i) -> String:
	# 옆으로 이어진 앞면 줄에서 몇 번째인지
	var left := 0
	while _is_face(map, cell + Vector2i.LEFT * (left + 1)):
		left += 1
	var right := 0
	while _is_face(map, cell + Vector2i.RIGHT * (right + 1)):
		right += 1
	var length := left + right + 1
	if tiles.has("wall_face_door") and length >= 3:
		# 집: 줄 가운데에 문, 문에서 한 칸 건너마다 창문
		var door := (length - 1) / 2
		if left == door:
			return "wall_face_door"
		if left > 0 and right > 0 and absi(left - door) % 2 == 0 and tiles.has("wall_face_window"):
			return "wall_face_window"
	elif not tiles.has("wall_face_door"):
		var h := cell_hash(cell, 41) % 7
		for i in 3:
			if h == i * 2 + 1 and tiles.has("wall_face_alt%d" % (i + 1)):
				return "wall_face_alt%d" % (i + 1)
	if left == 0 and length > 1 and tiles.has("wall_face_l"):
		return "wall_face_l"
	if right == 0 and length > 1 and tiles.has("wall_face_r"):
		return "wall_face_r"
	return "wall_face"


static func _coords(tiles: Dictionary, tile_name: String) -> Vector2i:
	var c: Array = tiles.get(tile_name, [0, 0])
	return Vector2i(int(c[0]), int(c[1]))


static func _new_tile_set(size: int) -> TileSet:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(size, size)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(0, Layers.WORLD)
	tile_set.set_physics_layer_collision_mask(0, 0)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(1, Layers.PIT)
	tile_set.set_physics_layer_collision_mask(1, 0)
	return tile_set


## 타일 그림 하나를 소스로 넣는다 (벽 = WORLD 충돌, 구덩이 = PIT 충돌)
static func _add_source(tile_set: TileSet, source_id: int, texture: Texture2D, meta: Dictionary) -> void:
	var size := tile_set.tile_size.x
	var source := TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = Vector2i(size, size)
	tile_set.add_source(source, source_id)
	var half := size * 0.5
	var square := PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half),
	])
	var tiles: Dictionary = meta.get("tiles", {})
	for tile_name: String in tiles:
		var coords := _coords(tiles, tile_name)
		source.create_tile(coords)
		var physics_layer := -1
		if tile_name.begins_with("wall"):
			physics_layer = 0
		elif tile_name.begins_with("pit"):
			physics_layer = 1
		if physics_layer >= 0:
			var tile_data := source.get_tile_data(coords, 0)
			tile_data.add_collision_polygon(physics_layer)
			tile_data.set_collision_polygon_points(physics_layer, 0, square)
