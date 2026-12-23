class_name NatureRenderer
extends Node2D
## 바깥 세상의 나무·덤불·수풀·땅 장식을 그린다 (화면 표시 전용 — 충돌·게임 로직은 칸 타일 그대로).
##
## 칸 타일은 격자가 그대로 보여 투박해서, 나무는 칸마다 한 그루씩 스프라이트로 그린다:
##  - 줄기 밑동이 칸 아래쪽에 서고 수관은 위로 솟는다. 줄(위 → 아래) 순서로 그리면 아래 나무의 수관이
##    위 나무의 줄기를 덮어 빽빽한 숲이 되고, 숲 가장자리에서만 줄기가 보인다
##  - 숲 안쪽일수록 어두운 수관 (가장자리는 햇빛 받은 밝은 잎)
##  - 위쪽 칸으로 넘친 수관은 플레이어보다 앞 층(overhang_z)에도 한 번 더 그린다 → 나무 뒤에 선 플레이어를 가린다
##  - 그림자·땅 장식(풀포기·꽃·고사리·버섯·조약돌·갈대·연잎…)은 칸 안 아무 자리에나 흩어 놓는다
## 어떤 칸에 무엇을 그릴지는 그 칸 타일셋의 meta (tools/world_art.py): art(tree·bush), floor_art(tallgrass), decor(장식 묶음).
## 넓은 세상을 한꺼번에 그리지 않고 화면 둘레의 조각(chunk_cells 칸 네모)만 만든다. 랜덤 없이 칸 좌표의 섞인 값으로 고른다.
## 수치는 data/world_art.tres

enum Pass { GROUND, TREES, OVER }

## 칸 종류 비트 (ChunkData.kinds)
const K_TREE := 1
const K_BUSH := 2
const K_FLOOR := 4
const K_PIT := 8
const K_TALL := 16
const K_WALL := 32
const K_ROCK := 64
## 건물 (마을 집·부서진 집 조각·연구소 건물): 한 채를 스프라이트 하나로 그린다
const K_BLDG := 128
## 조각 둘레로 더 읽어 두는 칸 (숲 깊이·이웃 확인용)
const PAD := 2

var level: Level
var art: WorldArtData
var map: LevelMap
var tiles_root: Node2D
var terrain: TerrainLayers
var clouds: CloudShadows

var _texture: Texture2D
## 스프라이트 이름 → [원본 자리 Rect2, 기준점 Vector2]
var _sprites: Dictionary = {}
var _pools: Dictionary = {}
var _crown_depths: int = 1
var _crown_shapes: int = 1
var _house_variants: int = 1
var _house_cells: Vector2i = Vector2i(7, 5)
## 층: 땅(장식·그림자) / 나무(줄 순서) / 앞 층(넘친 수관)
var _ground: Node2D
var _trees: Node2D
var _over: Node2D
## 조각 좌표 → [땅, 나무, 앞] 노드
var _chunks: Dictionary = {}
## 칸마다 타일셋 번호 (255 = 아직 안 셈) · 번호 → 타일셋 meta
var _set_index: PackedByteArray
var _set_metas: Array[Dictionary] = []
var _set_by_name: Dictionary = {}
## 타일셋 번호 → 칸 종류 비트(벽·바닥과 상관없는 것: 나무 그림·덤불·수풀·바위) · 장식 묶음 이름
var _set_kind: PackedByteArray = PackedByteArray()
var _set_decor: Array[String] = []
## 조각마다 미리 읽은 칸 정보 (그리는 층 셋이 같이 쓴다)
var _data: Dictionary = {}


class Chunk extends Node2D:
	var renderer: NatureRenderer
	var coord: Vector2i
	var kind: int

	func _draw() -> void:
		renderer.draw_chunk(self, coord, kind)


## 조각 하나 + 둘레 PAD 칸의 칸 종류 (그릴 때마다 맵·타일셋을 다시 읽지 않게)
class ChunkData extends RefCounted:
	var origin: Vector2i
	var size: int
	var kinds: PackedByteArray
	var sets: PackedByteArray

	func k(cell: Vector2i) -> int:
		var x := cell.x - origin.x
		var y := cell.y - origin.y
		if x < 0 or y < 0 or x >= size or y >= size:
			return 0
		return kinds[y * size + x]


## 이 맵에 그릴 것이 있는지 (타일셋 meta 에 art·dual·decor 가 하나라도 있으면)
static func wanted(tiles: Node2D) -> bool:
	if not DB.world_art.enabled or not tiles.has_meta(&"sets"):
		return false
	for info: Dictionary in (tiles.get_meta(&"sets") as Dictionary).values():
		var meta: Dictionary = info["meta"]
		if meta.has("art") or meta.has("dual") or meta.has("decor"):
			return true
	return false


func _init(owner_level: Level) -> void:
	name = "Nature"
	level = owner_level
	art = DB.world_art
	map = owner_level.map
	tiles_root = owner_level.tiles


func _ready() -> void:
	_texture = DB.theme.load_texture("nature")
	var meta := DB.theme.load_json("nature")
	for sprite_name: String in (meta.get("sprites", {}) as Dictionary):
		var s: Array = meta["sprites"][sprite_name]
		_sprites[sprite_name] = [Rect2(s[0], s[1], s[2], s[3]), Vector2(s[4], s[5])]
	_pools = meta.get("decor_pools", {})
	_crown_depths = int(meta.get("crown_depths", 1))
	_crown_shapes = int(meta.get("crown_shapes", 1))
	_house_variants = int(meta.get("house_variants", 1))
	var hc: Array = meta.get("house_cells", [7, 5])
	_house_cells = Vector2i(int(hc[0]), int(hc[1]))
	_set_index = PackedByteArray()
	_set_index.resize(map.width * map.height)
	_set_index.fill(255)
	_ground = Node2D.new()
	_ground.name = "Ground"
	add_child(_ground)
	_trees = Node2D.new()
	_trees.name = "Trees"
	add_child(_trees)
	_over = Node2D.new()
	_over.name = "Over"
	_over.z_index = art.overhang_z
	add_child(_over)
	terrain = TerrainLayers.new(self, tiles_root, DB.theme)
	if art.clouds:
		clouds = CloudShadows.new(art)
		add_child(clouds)
	_update_chunks()


func _process(_delta: float) -> void:
	_update_chunks()


# ---------------------------------------------------------------------------
# 칸 정보
# ---------------------------------------------------------------------------
## 그 칸 타일셋의 meta (지도 밖이면 빈 것)
func set_meta_at(cell: Vector2i) -> Dictionary:
	if cell.x < 0 or cell.y < 0 or cell.x >= map.width or cell.y >= map.height:
		return {}
	var i := cell.y * map.width + cell.x
	var idx := _set_index[i]
	if idx == 255:
		var info := LevelBuilder.set_info(tiles_root, cell)
		var set_name := String(info.get("name", ""))
		if not _set_by_name.has(set_name):
			_set_by_name[set_name] = _set_metas.size()
			_set_metas.append(info["meta"])
		idx = int(_set_by_name[set_name])
		_set_index[i] = idx
	return _set_metas[idx]


## 그 칸 타일셋 번호 (없으면 -1)
func _set_id(cell: Vector2i) -> int:
	if set_meta_at(cell).is_empty():
		return -1
	return _set_index[cell.y * map.width + cell.x]


func _set_kind_of(idx: int) -> int:
	while _set_kind.size() < _set_metas.size():
		var meta := _set_metas[_set_kind.size()]
		var k := 0
		match String(meta.get("art", "")):
			"tree":
				k |= K_TREE
			"bush":
				k |= K_BUSH
		if String(meta.get("floor_art", "")) == "tallgrass":
			k |= K_TALL
		if String(meta.get("decor", "")) == "rock":
			k |= K_ROCK
		if String(meta.get("art", "")) in ["house", "lab_building", "lab2_building"]:
			k |= K_BLDG
		_set_kind.append(k)
		_set_decor.append(String(meta.get("decor", "")))
	return _set_kind[idx]


## 칸 종류 비트 (맵 상태 포함): 나무 = 벽 + 나무 그림
func _kind_now(cell: Vector2i) -> int:
	var idx := _set_id(cell)
	if idx < 0:
		return 0
	var sk := _set_kind_of(idx)
	var row := map.rows[cell.y]
	var ch := row.unicode_at(cell.x) if cell.x < row.length() else 32
	var k := 0
	if ch == 35:           # '#'
		k = K_WALL | (sk & (K_TREE | K_BUSH | K_ROCK | K_BLDG))
	elif ch == 126:        # '~'
		k = K_PIT
	elif ch != 32:         # ' ' 은 지도 밖
		k = K_FLOOR | (sk & K_TALL)
	return k


func _chunk_data(coord: Vector2i) -> ChunkData:
	if _data.has(coord):
		return _data[coord]
	var d := ChunkData.new()
	var n := art.chunk_cells
	d.size = n + PAD * 2
	d.origin = coord * n - Vector2i.ONE * PAD
	d.kinds.resize(d.size * d.size)
	d.sets.resize(d.size * d.size)
	for y in d.size:
		for x in d.size:
			var cell := d.origin + Vector2i(x, y)
			d.kinds[y * d.size + x] = _kind_now(cell)
			var idx := _set_id(cell)
			d.sets[y * d.size + x] = 255 if idx < 0 else idx
	_data[coord] = d
	return d


func _art_at(cell: Vector2i) -> String:
	return String(set_meta_at(cell).get("art", ""))


## 그 칸에 나무가 서 있는지 (벽 + 타일셋 art = tree)
func is_tree(cell: Vector2i) -> bool:
	return map.is_wall(cell) and _art_at(cell) == "tree"


## 그 칸이 나무·덤불 그림으로 그려지는 땅인지 (베어 낸 뒤에도, 쓰러지는 연출용)
func has_plant_art(cell: Vector2i) -> bool:
	var a := _art_at(cell)
	return a == "tree" or a == "bush"


## 그 칸이 건물 벽인지 (조각 밖도 바로 읽는다)
func _is_bldg(cell: Vector2i) -> bool:
	return _kind_now(cell) & K_BLDG != 0


## 건물 칸이 든 네모 (왼쪽 위 칸, 크기). 줄을 따라 왼쪽 끝 → 그 열의 아래 끝 → 오른쪽 끝 → 위 끝
func _bldg_rect(cell: Vector2i) -> Rect2i:
	var x0 := cell.x
	var n := 0
	while n < 64 and _is_bldg(Vector2i(x0 - 1, cell.y)):
		x0 -= 1
		n += 1
	var y1 := cell.y
	while n < 128 and _is_bldg(Vector2i(x0, y1 + 1)):
		y1 += 1
		n += 1
	var x1 := x0
	while n < 192 and _is_bldg(Vector2i(x1 + 1, y1)):
		x1 += 1
		n += 1
	var y0 := y1
	while n < 256 and _is_bldg(Vector2i(x0, y0 - 1)):
		y0 -= 1
		n += 1
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


## 건물 한 채의 그림 이름 ("" = 온전한 건물이 아님 → 부서진 조각)
func _bldg_sprite(cell: Vector2i, rect: Rect2i) -> String:
	var art := _art_at(cell)
	if art == "lab_building" or art == "lab2_building":
		return art
	if art == "house" and rect.size == _house_cells:
		return "house_%d" % (LevelBuilder.cell_hash(rect.position, 61) % maxi(_house_variants, 1))
	return ""


## 건물 그림을 그릴 칸인지: 그 건물의 왼쪽 아래 칸 (아래·왼쪽이 건물이 아님)
func _bldg_anchor(d: ChunkData, cell: Vector2i) -> bool:
	return d.k(cell + Vector2i.DOWN) & K_BLDG == 0 and d.k(cell + Vector2i.LEFT) & K_BLDG == 0


## 숲 깊이: 0 가장자리(네 이웃 중 나무 아닌 곳이 있음) · 1 안쪽 · 2 깊은 안쪽(둘레 2칸이 전부 나무)
func _depth(d: ChunkData, cell: Vector2i) -> int:
	for o: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if not d.k(cell + o) & K_TREE:
			return 0
	if _crown_depths < 3:
		return mini(1, _crown_depths - 1)
	for y in range(-2, 3):
		for x in range(-2, 3):
			if not d.k(cell + Vector2i(x, y)) & K_TREE:
				return 1
	return 2


# ---------------------------------------------------------------------------
# 조각 관리
# ---------------------------------------------------------------------------
func _chunk_of(cell: Vector2i) -> Vector2i:
	var n := art.chunk_cells
	return Vector2i(floori(float(cell.x) / n), floori(float(cell.y) / n))


func _view_rect() -> Rect2:
	var vp := get_viewport()
	if vp == null:
		return Rect2()
	return vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()


func _update_chunks() -> void:
	var view := _view_rect()
	if view.size == Vector2.ZERO:
		return
	var px := float(art.chunk_cells * LevelMap.TILE_SIZE)
	var margin := art.chunk_margin
	var from := Vector2i(floori(view.position.x / px) - margin, floori(view.position.y / px) - margin)
	var to := Vector2i(floori(view.end.x / px) + margin, floori(view.end.y / px) + margin)
	var max_chunk := _chunk_of(Vector2i(map.width, map.height))
	from = from.clamp(Vector2i.ZERO, max_chunk)
	to = to.clamp(Vector2i.ZERO, max_chunk)
	# 화면에 걸친 조각은 바로, 화면 밖 여유 조각은 한 프레임에 하나씩 (걸을 때 끊김이 없게)
	var seen := Rect2i(Vector2i(floori(view.position.x / px), floori(view.position.y / px)), Vector2i.ZERO)
	seen = seen.expand(Vector2i(floori(view.end.x / px), floori(view.end.y / px)))
	var spare: Array[Vector2i] = []
	for cy in range(from.y, to.y + 1):
		for cx in range(from.x, to.x + 1):
			var coord := Vector2i(cx, cy)
			if _chunks.has(coord):
				continue
			if coord.x >= seen.position.x and coord.x <= seen.end.x and coord.y >= seen.position.y and coord.y <= seen.end.y:
				_make_chunk(coord)
			else:
				spare.append(coord)
	if not spare.is_empty():
		var center := Vector2(view.get_center() / px)
		spare.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return Vector2(a).distance_squared_to(center) < Vector2(b).distance_squared_to(center))
		_make_chunk(spare[0])
	# 멀어진 조각은 버린다 (다시 오면 같은 그림으로 다시 만든다)
	for coord: Vector2i in _chunks.keys():
		if coord.x < from.x - 1 or coord.x > to.x + 1 or coord.y < from.y - 1 or coord.y > to.y + 1:
			for node: Node in _chunks[coord]:
				node.queue_free()
			_chunks.erase(coord)
			_data.erase(coord)


func _make_chunk(coord: Vector2i) -> void:
	terrain.fill_chunk(coord)
	var nodes: Array = []
	for kind in [Pass.GROUND, Pass.TREES, Pass.OVER]:
		var chunk := Chunk.new()
		chunk.renderer = self
		chunk.coord = coord
		chunk.kind = kind
		var parent: Node2D = [_ground, _trees, _over][kind]
		parent.add_child(chunk)
		if kind == Pass.TREES:
			# 나무 층은 조각도 줄 순서대로 (아래 조각의 수관이 위 조각의 줄기를 덮게)
			var index := parent.get_child_count() - 1
			while index > 0:
				var prev := parent.get_child(index - 1) as Chunk
				if prev.coord.y < coord.y or (prev.coord.y == coord.y and prev.coord.x < coord.x):
					break
				index -= 1
			parent.move_child(chunk, index)
		nodes.append(chunk)
	_chunks[coord] = nodes


## 칸이 바뀌었을 때 (나무를 벰·수풀을 벰): 둘레 2칸이 든 조각을 다시 그린다
func refresh_cell(cell: Vector2i) -> void:
	terrain.refresh_cell(cell)
	var seen: Dictionary = {}
	for y in range(-2, 3):
		for x in range(-2, 3):
			var coord := _chunk_of(cell + Vector2i(x, y))
			if seen.has(coord) or not _chunks.has(coord):
				continue
			seen[coord] = true
			_data.erase(coord)
			for node: Node2D in _chunks[coord]:
				node.queue_redraw()


# ---------------------------------------------------------------------------
# 그리기
# ---------------------------------------------------------------------------
func _put(ci: CanvasItem, sprite_name: String, at: Vector2, modulate_color := Color.WHITE) -> void:
	var s: Array = _sprites.get(sprite_name, [])
	if s.is_empty():
		return
	var src: Rect2 = s[0]
	var anchor: Vector2 = s[1]
	ci.draw_texture_rect_region(_texture, Rect2((at - anchor).round(), src.size), src, modulate_color)


## 수관 중 y_limit 보다 위에 있는 부분만 (앞 층)
func _put_top(ci: CanvasItem, sprite_name: String, at: Vector2, y_limit: float) -> void:
	var s: Array = _sprites.get(sprite_name, [])
	if s.is_empty():
		return
	var src: Rect2 = s[0]
	var pos := (at - (s[1] as Vector2)).round()
	var h := minf(y_limit - pos.y, src.size.y)
	if h <= 0.0:
		return
	ci.draw_texture_rect_region(_texture, Rect2(pos, Vector2(src.size.x, h)), Rect2(src.position, Vector2(src.size.x, h)))


## 칸 한 그루의 모양: [밑동 위치, 줄기 이름, 수관 이름, 수관 가운데]
func tree_parts(cell: Vector2i, depth: int) -> Array:
	var r := LevelBuilder.cell_hash(cell, 1)
	var jit := art.tree_jitter
	var jx := r % (jit.x * 2 + 1) - jit.x
	var jy := (r >> 8) % (jit.y * 2 + 1) - jit.y
	var t := LevelMap.TILE_SIZE
	var base := Vector2(cell.x * t + t * 0.5 + jx, cell.y * t + t - 1)
	var crown := Vector2(base.x, cell.y * t + art.crown_offset_y + jy)
	return [base, "trunk_%d" % ((r >> 4) % 2), "crown_%d_%d" % [depth, (r >> 12) % _crown_shapes], crown]


func draw_chunk(ci: Chunk, coord: Vector2i, kind: int) -> void:
	var d := _chunk_data(coord)
	var n := art.chunk_cells
	var x0 := coord.x * n
	var y0 := coord.y * n
	for y in range(y0, mini(y0 + n, map.height)):
		for x in range(x0, mini(x0 + n, map.width)):
			var cell := Vector2i(x, y)
			var k := d.k(cell)
			if k == 0:
				continue
			match kind:
				Pass.GROUND:
					_draw_ground_cell(ci, d, cell, k)
				Pass.TREES:
					_draw_tree_cell(ci, d, cell, k)
				Pass.OVER:
					if k & K_BLDG and _bldg_anchor(d, cell):
						# 건물 위로 솟은 굴뚝·안테나를 플레이어 앞에 한 번 더 (건물 뒤에 선 사람을 가린다)
						var r := _bldg_rect(cell)
						var name := _bldg_sprite(cell, r)
						if not name.is_empty():
							_put_top(ci, name, Vector2(r.position * LevelMap.TILE_SIZE), float(r.position.y * LevelMap.TILE_SIZE))
					# 위 칸에 사람이 설 수 있는 나무만: 위로 넘친 수관을 플레이어 앞에 한 번 더
					if k & K_TREE and d.k(cell + Vector2i.UP) & K_FLOOR:
						var parts := tree_parts(cell, _depth(d, cell))
						_put_top(ci, parts[2], parts[3], float(cell.y * LevelMap.TILE_SIZE))


func _decor_of(d: ChunkData, cell: Vector2i) -> String:
	var i := (cell.y - d.origin.y) * d.size + (cell.x - d.origin.x)
	var idx := d.sets[i]
	if idx == 255:
		return ""
	_set_kind_of(idx)
	return _set_decor[idx]


func _draw_ground_cell(ci: CanvasItem, d: ChunkData, cell: Vector2i, k: int) -> void:
	var t := LevelMap.TILE_SIZE
	var origin := Vector2(cell * t)
	var shadow := Color(1, 1, 1, art.shadow_color.a)
	if k & K_FLOOR:
		var breakable := level.breakable
		if breakable != null and breakable.is_stump(cell):
			_put(ci, "stump", origin + Vector2(8, 13))
			return
		if k & K_TALL:
			return            # 수풀이 덮는다 (나무 층에서 그림)
		_draw_decor(ci, d, cell, origin)
	elif k & K_PIT:
		_draw_water_decor(ci, d, cell, origin)
	elif k & K_BLDG:
		if _bldg_anchor(d, cell):
			var r := _bldg_rect(cell)
			var name := _bldg_sprite(cell, r)
			if not name.is_empty():
				_put(ci, "lab_shadow" if name.begins_with("lab") else "house_shadow", Vector2(r.position * t), shadow)
	elif k & K_TREE:
		var parts := tree_parts(cell, 0)
		_put(ci, "shadow_tree", (parts[0] as Vector2) + art.tree_shadow_offset, shadow)
	elif k & K_BUSH:
		_put(ci, "shadow_bush", origin + Vector2(9, 15), shadow)
	elif k & K_ROCK and d.k(cell + Vector2i.DOWN) & K_WALL:
		# 바위 언덕 윗면의 돌덩이 (절벽 칸은 비움)
		_draw_pool(ci, cell, "rock", origin, Vector2i(10, 7), Vector2i(3, 3))


func _roll(cell: Vector2i, k: int, chance: float) -> int:
	var r := LevelBuilder.cell_hash(cell, 100 + k)
	return r if float(r % 1000) < chance * 1000.0 else -1


func _draw_pool(ci: CanvasItem, cell: Vector2i, decor: String, origin: Vector2, span: Vector2i, offset: Vector2i) -> void:
	var r := _roll(cell, 0, float(art.decor_chance.get(decor, 0.0)))
	if r < 0:
		return
	var pool: Array = _pools.get(decor, [])
	if pool.is_empty():
		return
	var at := origin + Vector2((r >> 8) % span.x + offset.x, (r >> 12) % span.y + offset.y)
	_put(ci, String(pool[(r >> 16) % pool.size()]), at)


func _draw_decor(ci: CanvasItem, d: ChunkData, cell: Vector2i, origin: Vector2) -> void:
	var decor := _decor_of(d, cell)
	if decor.is_empty():
		return
	var chance := float(art.decor_chance.get(decor, 0.0))
	var near_tree := false
	if decor == "grass":
		for o: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if d.k(cell + o) & K_TREE:
				near_tree = true
				break
	for roll in 2:
		var r := _roll(cell, roll, chance)
		if r < 0:
			continue
		var pool_name := decor
		if decor == "grass":
			if float((r >> 4) % 1000) < art.flower_ratio * 1000.0:
				pool_name = "flowers"
			elif near_tree and float((r >> 6) % 1000) < art.forest_edge_ratio * 1000.0:
				pool_name = "forest_edge"
		var pool: Array = _pools.get(pool_name, [])
		if pool.is_empty():
			continue
		var at := origin + Vector2((r >> 8) % 14 + 1, (r >> 12) % 13 + 3)
		_put(ci, String(pool[(r >> 16) % pool.size()]), at)


func _draw_water_decor(ci: CanvasItem, d: ChunkData, cell: Vector2i, origin: Vector2) -> void:
	if _decor_of(d, cell) != "water":
		return
	var shore := false
	for o: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if d.k(cell + o) & K_FLOOR:
			shore = true
			break
	if shore:
		var r := _roll(cell, 0, art.shore_chance)
		var pool: Array = _pools.get("shore", [])
		if r >= 0 and not pool.is_empty():
			_put(ci, String(pool[(r >> 16) % pool.size()]), origin + Vector2((r >> 8) % 10 + 3, (r >> 12) % 8 + 6))
	else:
		_draw_pool(ci, cell, "water", origin, Vector2i(8, 8), Vector2i(4, 5))


func _draw_tree_cell(ci: CanvasItem, d: ChunkData, cell: Vector2i, k: int) -> void:
	var t := LevelMap.TILE_SIZE
	if k & K_BLDG:
		var r := _bldg_rect(cell)
		var name := _bldg_sprite(cell, r)
		if name.is_empty():
			# 부서진 집 조각: 칸마다 부러진 벽 그루터기
			_put(ci, "ruin_%d" % (LevelBuilder.cell_hash(cell, 62) % 3), Vector2(cell.x * t + 8, cell.y * t + 15))
		elif _bldg_anchor(d, cell):
			# 온전한 건물: 왼쪽 아래 칸 차례에 한 채를 통째로 (위쪽 줄의 나무보다 앞에, 아래 줄의 나무보다 뒤에)
			_put(ci, name, Vector2(r.position * t))
		return
	if k & K_TREE:
		var parts := tree_parts(cell, _depth(d, cell))
		_put(ci, parts[1], parts[0])
		_put(ci, parts[2], parts[3])
	elif k & K_BUSH:
		_put(ci, "bush_%d" % (LevelBuilder.cell_hash(cell, 2) % 3), Vector2(cell.x * t + 8, cell.y * t + 15))
	elif k & K_FLOOR and k & K_TALL:
		var r := LevelBuilder.cell_hash(cell, 5)
		var at := Vector2(cell.x * t + 8 + (r >> 4) % 3 - 1, cell.y * t + 15)
		var breakable := level.breakable
		if breakable != null and breakable.is_cut(cell):
			_put(ci, "tallgrass_cut_%d" % (r % 2), at)
		else:
			_put(ci, "tallgrass_%d" % (r % 3), at)


## 베어 낸 나무가 쓰러지는 연출 (밑동을 축으로 옆으로 넘어가며 사라진다)
func spawn_falling_tree(cell: Vector2i, away: float) -> void:
	var parts := tree_parts(cell, 0)
	var base: Vector2 = parts[0]
	var pivot := Node2D.new()
	pivot.position = base
	pivot.z_index = 5
	for item: Array in [[parts[1], base], [parts[2], parts[3]]]:
		var s: Array = _sprites.get(String(item[0]), [])
		if s.is_empty():
			continue
		var atlas := AtlasTexture.new()
		atlas.atlas = _texture
		atlas.region = s[0]
		var sprite := Sprite2D.new()
		sprite.texture = atlas
		sprite.centered = false
		sprite.position = ((item[1] as Vector2) - (s[1] as Vector2)).round() - base
		pivot.add_child(sprite)
	level.effects.add_child(pivot)
	var tween := pivot.create_tween()
	tween.set_parallel(true)
	tween.tween_property(pivot, "rotation", away * PI * 0.5, DB.feel.tree_fall_seconds).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(pivot, "modulate:a", 0.0, DB.feel.tree_fall_seconds * 0.5).set_delay(DB.feel.tree_fall_seconds * 0.6)
	tween.chain().tween_callback(pivot.queue_free)
