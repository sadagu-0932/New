class_name Mutant
extends Enemy
## 변이체 (챕터 1 보스, 제2연구소 맨 안쪽 · 맵 글자 'M'). 마석 이식에 실패해 몸에서 붉은 결정이 돋아난 실험체.
## 골렘과 달리 몸통에 일반 공격이 그대로 들어가고, 몸이 빠르게 움직인다.
##  1페이즈: 정해진 순서로 돈다 (랜덤 없음) — 돌진(예고 → 빠른 돌진, 지나간 자리에 탄) → 조준 부채꼴 → 돌진 → 원형 고리
##  2페이즈(체력 phase2_hp_ratio 아래): 결정 장막이 돋는다. 장막이 있는 동안 일반 탄·근접은 막히고
##    **튕겨낸 탄(반사탄)** 만 장막을 깎는다 → shield_hits 번 맞으면 장막이 깨져 비틀거림(큰 피해) → 다시 돋는다.
##    패턴은 더 빠르고 나선이 더해진다
##  체력 0 → 무너짐 → 기록(drop_item)과 수집품을 떨어뜨리고 잔해로 남는다 (cleared_flag)
## 수치는 MutantData (data/bosses/mutant.tres)

enum Mode { DORMANT, INTRO, FIGHT, STAGGER, COLLAPSE, WRECK }
enum Pattern { DASH, FAN, RING, SPIRAL }

const SEQUENCE_1: Array[int] = [Pattern.DASH, Pattern.FAN, Pattern.DASH, Pattern.RING]
const SEQUENCE_2: Array[int] = [Pattern.DASH, Pattern.SPIRAL, Pattern.FAN, Pattern.DASH, Pattern.RING]

var mode: Mode = Mode.DORMANT
var phase: int = 1
var pattern: int = -1
## 패턴 기록 (테스트용)
var history: Array[int] = []
## 결정 장막이 있는지 · 남은 장막 (반사탄 수)
var shielded: bool = false
var shield_left: int = 0

var _step: int = 0
var _timer: int = 0
var _rest: int = 0
var _count: int = 0
var _angle: float = 0.0
## 돌진 단계: 0 예고 · 1 돌진 · 2 멈칫
var _dash_stage: int = 0
var _dash_dir: Vector2 = Vector2.RIGHT
var _regrow: int = 0
var _shield_flash: int = 0


func md() -> MutantData:
	return data as MutantData


func boss_name() -> String:
	return md().display_name


func _on_ready() -> void:
	if Game.is_story_mode() and not md().cleared_flag.is_empty() and Story.has_flag(md().cleared_flag):
		_become_wreck()


## 싸우는 중인지 (전투 중 판정)
func is_fighting() -> bool:
	return mode == Mode.INTRO or mode == Mode.FIGHT or mode == Mode.STAGGER or mode == Mode.COLLAPSE


func is_groggy() -> bool:
	return mode == Mode.STAGGER


func wake() -> void:
	if mode != Mode.DORMANT:
		return
	mode = Mode.INTRO
	_timer = md().intro_ticks
	has_target = true
	Events.boss_started.emit(self)
	Events.boss_hp_changed.emit(hp, md().max_hp)


func _speed() -> float:
	return md().phase2_speed if phase == 2 else 1.0


func _ticks(t: int) -> int:
	return maxi(roundi(t / _speed()), 1)


func _tick_ai() -> void:
	velocity = Vector2.ZERO
	var player := get_player()
	if player != null and not player.is_dead() and sees_player:
		target_pos = player.global_position
	match mode:
		Mode.DORMANT:
			if md().wake_radius > 0.0 and player != null and not player.is_dead() \
					and player.global_position.distance_to(global_position) <= md().wake_radius:
				target_pos = player.global_position
				wake()
		Mode.INTRO:
			_timer -= 1
			if _timer <= 0:
				mode = Mode.FIGHT
				_rest = md().rest_ticks
		Mode.FIGHT:
			_tick_fight()
		Mode.STAGGER:
			_timer -= 1
			if _timer <= 0:
				mode = Mode.FIGHT
				_regrow = md().shield_regrow_ticks
				_rest = _ticks(md().rest_ticks)
		Mode.COLLAPSE:
			_timer -= 1
			if _timer <= 0:
				_finish_collapse()
	# 장막이 깨진 뒤 다시 돋기까지
	if phase == 2 and not shielded and mode == Mode.FIGHT and _regrow > 0:
		_regrow -= 1
		if _regrow <= 0:
			_raise_shield()


func _tick_fight() -> void:
	if pattern < 0:
		# 쉬는 동안 천천히 다가온다
		var to := target_pos - global_position
		if to.length() > 40.0:
			velocity = to.normalized() * data.move_speed
		_rest -= 1
		if _rest <= 0:
			var seq := SEQUENCE_2 if phase == 2 else SEQUENCE_1
			pattern = seq[_step % seq.size()]
			_step += 1
			history.append(pattern)
			_timer = 0
			_count = 0
			_dash_stage = 0
			_angle = 0.0
			if pattern == Pattern.DASH:
				_timer = _ticks(md().dash_windup_ticks)
		return
	match pattern:
		Pattern.DASH:
			_tick_dash()
		Pattern.FAN:
			_timer -= 1
			if _timer > 0:
				return
			var n := maxi(md().fan_bullets, 1)
			var spread := deg_to_rad(md().fan_spread_deg)
			var base := dir_to_target()
			for i in n:
				var t := 0.0 if n == 1 else float(i) / (n - 1) - 0.5
				fire(base.rotated(spread * t))
			_count += 1
			_timer = _ticks(md().fan_interval_ticks)
			if _count >= md().fan_volleys:
				_finish()
		Pattern.RING:
			_timer -= 1
			if _timer > 0:
				return
			var n := maxi(md().ring_bullets, 1)
			for i in n:
				fire(Vector2.RIGHT.rotated(TAU * i / n + _angle))
			_angle += deg_to_rad(md().ring_rotation_deg)
			_count += 1
			_timer = _ticks(md().ring_interval_ticks)
			if _count >= md().ring_volleys:
				_finish()
		Pattern.SPIRAL:
			_count += 1
			if _count % maxi(md().spiral_interval_ticks, 1) == 0:
				var arms := maxi(md().spiral_arms, 1)
				for i in arms:
					fire(Vector2.RIGHT.rotated(_angle + TAU * i / arms))
				_angle += deg_to_rad(md().spiral_rotation_deg)
			if _count >= md().spiral_ticks:
				_finish()


## 돌진: 웅크려 예고 → 그 순간의 플레이어 쪽으로 빠르게 → 멈칫
func _tick_dash() -> void:
	_timer -= 1
	match _dash_stage:
		0:
			_dash_dir = dir_to_target()
			if _timer <= 0:
				_dash_stage = 1
				_timer = md().dash_ticks
				_count = 0
		1:
			velocity = _dash_dir * md().dash_speed * _speed()
			_count += 1
			if md().dash_trail_interval_ticks > 0 and _count % md().dash_trail_interval_ticks == 0:
				fire(_dash_dir.orthogonal())
				fire(-_dash_dir.orthogonal())
			if _timer <= 0 or (get_slide_collision_count() > 0 and _count > 3):
				_dash_stage = 2
				_timer = md().dash_recover_ticks
		2:
			if _timer <= 0:
				_finish()


func _finish() -> void:
	pattern = -1
	_rest = _ticks(md().rest_ticks)


func fire(dir: Vector2) -> void:
	var container := get_tree().get_first_node_in_group(Level.GROUP_PROJECTILES)
	if container:
		Projectile.spawn(container, Team.ENEMY, global_position + dir * md().muzzle_offset, dir, md().projectile)


## 돌진 중에는 밀리지 않는다
func apply_knockback(knock_velocity: Vector2, ticks: int) -> void:
	if mode == Mode.FIGHT and pattern != Pattern.DASH:
		super.apply_knockback(knock_velocity * 0.3, ticks)


func _on_hurt(hit: HitInfo) -> Hurtbox.Result:
	if dead or mode == Mode.COLLAPSE or mode == Mode.WRECK:
		return Hurtbox.Result.IGNORED
	if mode == Mode.DORMANT:
		wake()
		return Hurtbox.Result.HIT
	if mode == Mode.INTRO:
		return Hurtbox.Result.HIT
	# 결정 장막: 튕겨낸 탄만 장막을 깎는다
	if shielded:
		if hit.kind == HitInfo.Kind.REFLECT:
			shield_left -= 1
			_shield_flash = HURT_FLASH_TICKS
			Effect.spawn(&"parry", global_position, 0.0, 2.0)
			if shield_left <= 0:
				_break_shield()
		else:
			_shield_flash = 3
		return Hurtbox.Result.HIT
	var damage := hit.damage
	if mode == Mode.STAGGER:
		damage = ceili(damage * md().stagger_damage_mult)
	if mark_left > 0:
		damage = ceili(damage * mark_mult)
	hp = maxi(hp - damage, 0)
	_hurt_flash = HURT_FLASH_TICKS
	Events.enemy_damaged.emit(self, hit)
	Events.boss_hp_changed.emit(hp, md().max_hp)
	if hp <= 0:
		_start_collapse()
	elif phase == 1 and float(hp) / md().max_hp <= md().phase2_hp_ratio:
		_enter_phase2()
	return Hurtbox.Result.HIT


func _enter_phase2() -> void:
	phase = 2
	_step = 0
	pattern = -1
	_rest = md().intro_ticks
	for node in get_tree().get_nodes_in_group(Projectile.GROUP_ENEMY):
		(node as Projectile).destroy(false)
	Events.boss_phase_changed.emit(2)
	_raise_shield()


func _raise_shield() -> void:
	shielded = true
	shield_left = md().shield_hits
	Effect.spawn(&"perfect", global_position, 0.0, 3.0)
	Audio.play("boss_start")


func _break_shield() -> void:
	shielded = false
	mode = Mode.STAGGER
	pattern = -1
	_timer = md().stagger_ticks
	Events.boss_groggy.emit()
	Effect.spawn(&"perfect", global_position, 0.0, 4.0)


func _start_collapse() -> void:
	mode = Mode.COLLAPSE
	shielded = false
	_timer = md().collapse_ticks
	for node in get_tree().get_nodes_in_group(Projectile.GROUP_ENEMY):
		(node as Projectile).destroy(false)
	Events.boss_defeated.emit(self)
	Effect.spawn(&"perfect", global_position, 0.0, 4.0)


func _finish_collapse() -> void:
	if not md().cleared_flag.is_empty():
		Story.set_flag(md().cleared_flag)
	Effect.spawn(&"enemy_death", global_position, 0.0, 3.0)
	if not md().drop_item.is_empty():
		var drop := ItemPickup.new()
		drop.item_id = md().drop_item
		drop.taken_flag = "drop:%s" % md().drop_item
		drop.position = position + Vector2(0, data.body_radius + LevelMap.TILE_SIZE)
		get_parent().add_child(drop)
	drop_loot()
	_become_wreck()
	Events.boss_collapsed.emit(self)


func _become_wreck() -> void:
	mode = Mode.WRECK
	dead = true
	shielded = false
	velocity = Vector2.ZERO
	if sprite != null:
		sprite.play(&"dead")
		sprite.modulate = Color(0.5, 0.45, 0.5)


func _anim() -> StringName:
	match mode:
		Mode.STAGGER:
			return &"stagger"
		Mode.COLLAPSE, Mode.WRECK:
			return &"dead"
		Mode.FIGHT:
			if pattern == Pattern.DASH:
				return &"windup" if _dash_stage == 0 else &"dash" if _dash_stage == 1 else &"idle"
			if pattern >= 0:
				return &"attack"
			return &"move" if velocity != Vector2.ZERO else &"idle"
	return &"idle"


func _update_visual() -> void:
	var anim := _anim()
	if _hurt_flash > 0:
		_hurt_flash -= 1
		anim = &"hurt"
	if sprite.animation != anim:
		sprite.play(anim)
	sprite.flip_h = target_pos.x < global_position.x
	# 결정 장막: 붉은 결정 빛 (맞으면 반짝)
	if _shield_flash > 0:
		_shield_flash -= 1
	sprite.self_modulate = Color(1.0, 0.55, 0.6) if shielded and _shield_flash > 0 else Color(1.0, 0.8, 0.85) if shielded else Color.WHITE
	queue_redraw()


func _draw() -> void:
	if not shielded:
		return
	# 결정 장막: 몸 둘레의 각진 붉은 고리 (남은 장막만큼 굵게)
	var r := data.body_radius + 6.0
	var c := Color(1.0, 0.35, 0.45, 0.35 + 0.15 * shield_left)
	var pts := PackedVector2Array()
	for i in 9:
		pts.append(Vector2.RIGHT.rotated(TAU * i / 8 + 0.4) * r)
	draw_polyline(pts, c, 1.0)
