class_name Bullets
extends Node2D
## Every projectile in one node: parallel arrays and one physics step (port of combat.js
## moveBullets). Plain shots draw through one MultiMesh; shots with a custom `look` polygon, and
## blast shots without one, draw in _draw. Walls: the room's solid-cell grid. Enemies: a spatial hash rebuilt every
## step. A shot with a blast blows when it ends, touches an enemy or runs out of bounces; one
## carrying a FullChargeDef splits as it blows. Enemy shots (`enemy`) hurt the player instead of
## enemies; a punch or block can reflect them (`reflect`), turning them into the player's.

const OFFSCREEN: float = 30.0  ## world units past the screen edge before a shot is gone
const MAX_LIFE: float = 4.0  ## safety net for shots that never leave the screen
const HASH_CELL: float = 64.0
const HASH_MARGIN: float = 16.0  ## largest bullet radius the enemy hash allows for
const FLOATS: int = 12  ## per MultiMesh instance: 2D transform (8) + colour (4)
## Every enemy shot has a dark edge this wide, outside any `outline` of its own, so it shows on any backdrop.
const FOE_RIM: float = 3.0
const REFLECT_COLOR: Color = Color("#35e0c0")
const REFLECT_SPEED: float = 720.0
const REFLECT_LIFE: float = 1.2
const REFLECT_KNOCK: float = 120.0

var _pos: PackedVector2Array = []
var _was: PackedVector2Array = []  ## where it was a tick ago (drawn between the two: shown_at)
var _vel: PackedVector2Array = []
var _life: PackedFloat32Array = []
var _damage: PackedFloat32Array = []
var _radius: PackedFloat32Array = []
var _gravity: PackedFloat32Array = []
var _pierce: PackedInt32Array = []
var _bounces: PackedInt32Array = []
var _age: PackedFloat32Array = []
var _screen: PackedByteArray = []  ## 1: ends when it leaves the screen
var _def: Array[ProjectileDef] = []
var _hit: Array = []  ## per bullet: null, or the Enemies it already hit (for pierce)
var _split: Array = []  ## per bullet: null, or the FullChargeDef it splits by when it blows
var _src: Array = []  ## per bullet: its HitSource (or null)
var _enemy: PackedByteArray = []  ## 1: an enemy's shot (hurts the player)
var _color: PackedColorArray = []  ## its colour (the def's, until reflected)
var _knock: PackedFloat32Array = []
var _wave: PackedFloat32Array = []  ## signed weave amplitude
var _back: PackedFloat32Array = []  ## returns to the player after this long (0: never)
var _returned: PackedByteArray = []  ## 1 once it has turned back (its hits were cleared once)
var _charges: PackedInt32Array = []  ## the release's charges it carries (split count, ground run)
var _curl: PackedFloat32Array = []  ## signed curl before homing
var _darted: PackedByteArray = []  ## 1 once a dart has picked its line
var _stick: Array = []  ## per bullet: null, or { t, tick, ang, enemy, off } while stuck (no enemy: a wall)
var _scale: PackedFloat32Array = []  ## its look's size (its radius / the def's)
var _dir: PackedFloat32Array = []  ## which way it was thrown (+1 right, -1 left): a ground run's way
var _ricochet: PackedInt32Array = []  ## bounces off walls at full speed this many more times (a relic)
var _trail: Array = []  ## per bullet: null, or its tail (PackedVector2Array, newest last)
var _smoke_t: PackedFloat32Array = []
var _bore: Array = []  ## per bullet: null, or { t, tick, enemy } while grinding through an enemy
var _bore_len: PackedFloat32Array = []  ## how long it bores through each enemy
var _grind: PackedFloat32Array = []  ## its bore damage every 0.1 s
var _on_hit: Array = []  ## per bullet: null, or called with (enemy, where, its velocity) as it hits one
var _plain: PackedByteArray = []  ## 1: an enemy's shot that just flies straight on (most of them)
var _tails: int = 0  ## bullets with tails (drawn in _draw)

var _room: Area
var _wet: PackedFloat32Array = []  ## -1: out of water; else seconds to its next bubbles
## _water_step's answers.
const WATER_DRY: int = 0
const WATER_IN: int = 1
const WATER_GONE: int = 2
## Under water: a shot slower than this (px/s) is spent; bubbles every this many seconds (falling
## shots and blasts more often; the water's budget has the last word).
const WATER_STOP: float = 50.0
const WATER_BUBBLES: float = 0.12
const WATER_BUBBLES_BIG: float = 0.05
var _mm: MultiMesh
var _buf: PackedFloat32Array = []
var _custom: int = 0  ## bullets with a `look` polygon (drawn in _draw)

## Enemy shots chip the wall this often (they come in rings of dozens).
const FOE_CHIPS: float = 0.25

## Last physics step and last draw, in microseconds (shown on the debug readout).
var step_usec: int = 0
var draw_usec: int = 0


func _ready() -> void:
	_room = Area.current(self)
	add_to_group(Area.LOOP_SHIFT)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	_mm.mesh = _circle_mesh(12)
	# Bounds for culling: setting `buffer` directly doesn't update them, so cover any room.
	_mm.custom_aabb = AABB(Vector3(-100000, -100000, 0), Vector3(200000, 200000, 0))
	var mmi: MultiMeshInstance2D = MultiMeshInstance2D.new()
	mmi.multimesh = _mm
	# The engine would smooth each draw slot from its last place, but a slot is another shot's once one
	# is gone: dots showed up between the two. We place the shots between ticks ourselves.
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mmi)


func count() -> int:
	return _pos.size()


## The shots inside `r` now (snow they fly through).
func inside(r: Rect2) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for p: Vector2 in _pos:
		if r.has_point(p):
			out.append(p)
	return out


## Fire one projectile. vel already includes speed and direction.
## side: the weave's and curl's sign (flips across a group fired together). charges: the release's
## charges it carries. over: per-shot "radius", "damage", "knock", "bore_time", "bore_grind" in place
## of the def's, and "on_hit", a Callable (see _on_hit).
func add(def: ProjectileDef, at: Vector2, vel: Vector2, split: FullChargeDef = null,
		source: HitSource = null, enemy: bool = false, side: float = 1.0, charges: int = 0,
		over: Dictionary = {}) -> void:
	_pos.append(at)
	_was.append(at)
	_vel.append(vel)
	_life.append(def.life + randf() * def.life_random if def.life > 0.0 else MAX_LIFE)
	_screen.append(0 if def.life > 0.0 else 1)
	var dmg: float = over.get("damage", def.damage)
	var r: float = over.get("radius", def.radius)
	_damage.append(dmg if enemy else dmg * Combat.damage_scale())
	_radius.append(r)
	_gravity.append(def.gravity)
	_pierce.append(def.pierce)
	_bounces.append(def.bounces)
	_age.append(0.0)
	_def.append(def)
	_hit.append([] if def.pierce > 0 or def.bore_time > 0.0 else null)
	_split.append(split if split != null and split.split_count > 0 and split.split_into != null else null)
	_src.append(source)
	_enemy.append(1 if enemy else 0)
	_color.append(def.color)
	_knock.append(over.get("knock", def.knock))
	_wave.append(def.wave * side)
	_back.append(def.returns_after)
	_returned.append(0)
	_charges.append(charges)
	_curl.append((def.curl + randf() * def.curl_random) * signf(side))
	_darted.append(0)
	_stick.append(null)
	_scale.append(r / def.radius if def.radius > 0.0 else 1.0)
	_dir.append(1.0 if vel.x >= 0.0 else -1.0)
	var rico: int = 0  # (the player's own shots only; not ones that bounce or stick anyway)
	if not enemy and source != null and not source.from_relic and def.bounces == 0 and def.stick_wall_time == 0.0:
		rico = Run.ricochet()
	_ricochet.append(rico)
	_trail.append(PackedVector2Array() if def.tail_length > 0 else null)
	_smoke_t.append(0.0)
	_wet.append(-1.0 if _room == null or _room.water_at(at.x) == null or not _room.water_at(at.x).is_below(at) else 0.0)
	_bore.append(null)
	_bore_len.append(over.get("bore_time", def.bore_time))
	var grind: float = over.get("bore_grind", def.bore_grind)
	_grind.append(grind if enemy else grind * Combat.damage_scale())
	_on_hit.append(over.get("on_hit"))
	_plain.append(1 if enemy and is_plain(def) else 0)


## Does a shot of this kind only fly straight on until it hits something: no pull, tail, turns, bounces or
## sticking? An enemy's then skips all of that in _step.
static func is_plain(def: ProjectileDef) -> bool:
	return def.gravity == 0.0 and def.tail_length == 0 and def.smoke_every == 0.0 and def.dart_after == 0.0 \
		and def.home_rate == 0.0 and def.returns_after == 0.0 and def.wave == 0.0 and def.bounces == 0 \
		and def.dig == 0.0 and def.stick_wall_time == 0.0 and def.bore_time == 0.0


func clear() -> void:
	_resize(0)


func _physics_process(_delta: float) -> void:
	if Combat.frozen():
		_was = _pos.duplicate()  # (held still)
		return
	var t0: int = Time.get_ticks_usec()
	_step(get_physics_process_delta_time())
	step_usec = Time.get_ticks_usec() - t0


func _process(_delta: float) -> void:
	_fill_multimesh()  # (once per drawn frame, not per tick)
	queue_redraw()


func _step(delta: float) -> void:
	_was = _pos.duplicate()
	var combat: Combat = Combat.current
	var view: Rect2 = _view_rect().grow(OFFSCREEN)
	var solids: Solids = _room.solids if _room != null else null
	var waters: Array[Water] = _room.waters if _room != null else ([] as Array[Water])
	var hash: Dictionary = _enemy_hash(combat) if _enemy.has(0) else {}  # (only your shots look for them)
	var open_air: bool = waters.is_empty() and (_room == null or _room.falls.is_empty())
	var i: int = 0
	while i < _pos.size():
		if _plain[i] == 1 and open_air:
			var left: float = _life[i] - delta
			var at: Vector2 = _pos[i] + _vel[i] * delta
			_life[i] = left
			_age[i] += delta
			_pos[i] = at
			if left <= 0.0 or (_screen[i] == 1 and not view.has_point(at)):
				_end(i, combat, false)
			elif solids != null and solids.has_point_fast(at):
				_end(i, combat, true)
			elif _hit_player(i, at, combat):
				_remove(i)
			else:
				i += 1
			continue
		if _stick[i] != null:
			if not _step_stuck(i, delta, combat):
				i += 1
			continue
		var life: float = _life[i] - delta
		_life[i] = life
		_age[i] += delta
		var def0: ProjectileDef = _def[i]
		if def0.tail_length > 0 or def0.smoke_every > 0.0:
			_trail_and_smoke(i, def0, delta, combat)
		if def0.dart_after > 0.0 or def0.home_rate > 0.0:
			_steer(i, def0, delta, combat)
		var v: Vector2 = _vel[i]
		var g: float = _gravity[i]
		if g > 0.0 and _wet[i] < 0.0:  # (under water it sinks at the water's pace instead)
			v += Area.pull_at(g, _pos[i]) * delta
			_vel[i] = v
		if _back[i] > 0.0 and _age[i] > _back[i] and _boomerang(i, delta, combat):
			continue
		var f: float = 1.0  # drills crawl inside terrain and while grinding through an enemy
		if def0.dig > 0.0 and solids != null and solids.has_point_fast(_pos[i]):
			f = def0.dig
			if randf() < delta * 30.0:
				combat.fx.sparks(_pos[i], _color[i], 1, 0.4)
		if _bore[i] != null:
			f = minf(f, _bore_step(i, delta, combat))
		var p: Vector2
		if _wave[i] != 0.0:
			var w: float = cos(_age[i] * 14.0) * _wave[i] * 14.0 * delta
			var d0: float = maxf(v.length(), 0.001)
			p = _pos[i] + v * f * delta + Vector2(-v.y, v.x) / d0 * w
			_pos[i] = p
		elif _bounces[i] > 0 or _ricochet[i] > 0:
			p = _move_bouncing(i, v, delta, solids)
		else:
			p = _pos[i] + v * f * delta
			_pos[i] = p
		if not waters.is_empty():  # in water: slowed, bombs sink; off screen there it just goes
			var gone: int = _water_step(i, p, delta, waters, combat)
			if gone == WATER_GONE or (gone == WATER_IN and not view.has_point(p)):
				_remove(i)
				continue
			if gone == WATER_IN:
				life = _life[i]
		if _room != null and not _room.falls.is_empty():  # through a waterfall: a little splash, it carries on
			var from: Vector2 = p - v * f * delta
			for wf: Waterfall in _room.falls:
				wf.shot_through(from, p)
		if life <= 0.0 or (_screen[i] == 1 and not view.has_point(p)):
			_end(i, combat, false)
			continue
		if def0.dig > 0.0:
			if _room != null and not _room.loop and not Rect2(Vector2.ZERO, _room.size).has_point(p):  # bored out of the room
				_end(i, combat, true)
				continue
		elif solids != null and solids.has_point_fast(p):
			if def0.stick_wall_time > 0.0:  # sticks in the wall, just the tip in
				var dir: Vector2 = _vel[i].normalized()
				_pos[i] = p - dir * 4.0
				_stick[i] = { "t": def0.stick_wall_time, "tick": 0.0, "ang": dir.angle(), "enemy": null }
				i += 1
				continue
			_end(i, combat, true)
			continue
		if _enemy[i] == 1:
			if _hit_player(i, p, combat):
				_remove(i)
				continue
			i += 1
			continue
		if not combat.things.is_empty() and _hit_things(i, p, combat):
			_end(i, combat, false)
			continue
		var key: int = _hash_key(p.x, p.y)
		if hash.has(key) and _hit_enemies(i, p, hash[key], combat):
			if _stick[i] == null:
				_end(i, combat, false)
				continue
		i += 1


## A tail through where it's been; puffs of smoke left behind (combat.js tail / smoke).
func _trail_and_smoke(i: int, def: ProjectileDef, delta: float, combat: Combat) -> void:
	if def.tail_length > 0:
		var tr: PackedVector2Array = _trail[i]
		tr.append(_pos[i])
		if tr.size() > def.tail_length:
			tr = tr.slice(tr.size() - def.tail_length)
		_trail[i] = tr
	if def.smoke_every > 0.0:
		_smoke_t[i] -= delta
		if _smoke_t[i] <= 0.0:
			_smoke_t[i] = def.smoke_every
			combat.fx.play(EffectDef.find(&"smoke-puff"), { "at": _pos[i], "color": def.smoke_color,
				"set": { "size": def.smoke_size, "grow": def.smoke_grow, "life": def.smoke_life } })


## A dart hangs, slowing, then flies straight at the nearest enemy. A homing shot curls for a while,
## then turns toward the nearest enemy, keeping its speed.
func _steer(i: int, def: ProjectileDef, delta: float, combat: Combat) -> void:
	var v: Vector2 = _vel[i]
	if def.dart_after > 0.0 and _darted[i] == 0:
		if _age[i] < def.dart_after:
			v *= exp(-delta * def.dart_drag)
		else:
			var e: Enemy = combat.nearest_target(_pos[i], 700.0)
			var to: Vector2 = e.position - _pos[i] if e != null else v
			v = to.normalized() * def.dart_speed
			_darted[i] = 1
	elif def.home_rate > 0.0:
		if _age[i] < def.home_after:
			v = v.rotated(_curl[i] * delta)
		else:
			var e: Enemy = combat.nearest_target(_pos[i], 700.0)
			if e != null:
				var turn: float = wrapf((e.position - _pos[i]).angle() - v.angle(), -PI, PI)
				v = v.rotated(clampf(turn, -def.home_rate * delta, def.home_rate * delta))
	_vel[i] = v


## Stuck in an enemy (grinding it every 0.1 s) or a wall. When its time is up, or the enemy dies, it
## pops. Returns true if it's gone.
func _step_stuck(i: int, delta: float, combat: Combat) -> bool:
	var s: Dictionary = _stick[i]
	s.t -= delta
	var in_enemy: bool = s.has("off")  # (a wall stick has no enemy)
	if in_enemy and not is_instance_valid(s.enemy):  # its enemy was freed (room reload, death)
		_end(i, combat, false)
		return true
	var e: Enemy = s.enemy if in_enemy else null
	if e != null:
		if not e.alive():
			_end(i, combat, false)
			return true
		_pos[i] = e.position + s.off
		s.tick -= delta
		var def: ProjectileDef = _def[i]
		if def.stick_grind > 0.0 and s.tick <= 0.0:
			s.tick = 0.1
			var n: Vector2 = -(s.off as Vector2).normalized()
			combat.damage_enemy(e, def.stick_grind * Combat.damage_scale(), n, 20.0, 0.0, 0.0, true, _src[i])
			e.flash_at(_pos[i])
			combat.fx.sparks(_pos[i], _color[i], 2, 0.4)
	if s.t <= 0.0:
		_end(i, combat, false)
		return true
	return false


## A drill grinding through an enemy (every 0.1 s while it touches it), until its bore time is up
## or the enemy dies. Returns the speed factor: `bore_slow` while it grinds, else 1.
## (combat.js boreTick.)
func _bore_step(i: int, delta: float, combat: Combat) -> float:
	var b: Dictionary = _bore[i]
	b.t -= delta
	if b.t <= 0.0 or not is_instance_valid(b.enemy) or not (b.enemy as Enemy).alive():
		_bore[i] = null
		return 1.0
	var e: Enemy = b.enemy
	b.tick -= delta
	if b.tick <= 0.0 and e.touches(_pos[i], _radius[i]):
		b.tick = 0.1
		combat.damage_enemy(e, _grind[i], _vel[i].normalized(), 20.0, 0.0, 0.0, true, _src[i])
		e.flash_at(_pos[i])
		combat.fx.sparks(_pos[i], _color[i], 2, 0.4)
	return _def[i].bore_slow


## A boomerang on its way back: pulled hard toward the player (capped at 900), caught within 20.
## Its hits are cleared once as it turns, so it can hit each enemy once more. Returns true if caught.
## (combat.js `back`; the JS cleared hits every frame on the way back, hitting 120 times a second.)
func _boomerang(i: int, delta: float, combat: Combat) -> bool:
	var to: Vector2 = combat.player.position - _pos[i]
	var d: float = maxf(to.length(), 0.001)
	if d < 20.0:
		_remove(i)
		return true
	var v: Vector2 = _vel[i] + to / d * 2600.0 * delta
	_vel[i] = v.limit_length(900.0)
	if _returned[i] == 0 and _age[i] > _back[i] + 0.4:
		_returned[i] = 1
		if _hit[i] != null:
			_hit[i] = []
	return false


## Enemy shots within `reach` of `at` are pulled toward it by `dv` (a black hole).
func pull_enemy_shots(at: Vector2, reach: float, dv: float) -> void:
	for i: int in _pos.size():
		if _enemy[i] == 1:
			var to: Vector2 = at - _pos[i]
			var d: float = to.length()
			if d > 0.0 and d < reach:
				_vel[i] += to / d * (1.0 - d / reach) * dv


## How many of this source's shots are out (a weapon's `limit`).
func count_from(source: HitSource) -> int:
	var n: int = 0
	for s: Variant in _src:
		if s == source:
			n += 1
	return n


## Remove enemy shots for which hit(position, radius) is true, with a puff of sparks (the saw, the
## blades).
func cut_enemy_shots(hit: Callable, color: Color) -> void:
	var i: int = 0
	while i < _pos.size():
		if _enemy[i] == 1 and hit.call(_pos[i], _radius[i]):
			Combat.current.fx.sparks(_pos[i], color, 3, 0.5)
			_remove(i)
			continue
		i += 1


## Moves one axis at a time so it knows which way to bounce (like the JS). Returns where it is.
func _move_bouncing(i: int, v: Vector2, delta: float, solids: Solids) -> Vector2:
	var p: Vector2 = _pos[i]
	p.x += v.x * delta
	if solids != null and solids.has_point_fast(p) and (_bounces[i] > 0 or _ricochet[i] > 0):
		p.x -= v.x * delta
		if _ricochet[i] > 0:  # ricochet: full speed, and it can hit again
			v.x = -v.x
			_ricocheted(i, p)
		else:
			v.x *= -0.5
			_bounces[i] -= 1
	p.y += v.y * delta
	if solids != null and solids.has_point_fast(p) and (_bounces[i] > 0 or _ricochet[i] > 0):
		p.y -= v.y * delta
		if _ricochet[i] > 0:
			v.y = -v.y
			_ricocheted(i, p)
		else:
			v.y *= -0.45
			v.x *= 0.8
			_bounces[i] -= 1
	_pos[i] = p
	_vel[i] = v
	return p


func _ricocheted(i: int, p: Vector2) -> void:
	_ricochet[i] -= 1
	if _hit[i] != null:
		_hit[i] = []
	Combat.current.fx.sparks(p, _color[i], 2, 0.3)


## Water (plans/complete/water.md): a shot crossing the surface splashes; under it, it's slowed by
## `Water.shot_drag`, a falling one (a bomb) sinks toward `Water.sink_speed`, it trails bubbles,
## and a blast's life stops running out (it blows only when it hits something). Returns WATER_DRY,
## WATER_IN, or WATER_GONE (slowed to a stop: the caller removes it, no blast).
func _water_step(i: int, p: Vector2, delta: float, waters: Array[Water], _combat: Combat) -> int:
	var w: Water = null
	var over: Water = null
	for ww: Water in waters:
		var s: float = ww.surface_global(p.x)
		if is_nan(s):
			continue
		over = ww
		if p.y > s:
			w = ww
		break
	var def: ProjectileDef = _def[i]
	var big: bool = def.blast_radius > 0.0 or _gravity[i] > 0.0
	if (w != null) != (_wet[i] >= 0.0):  # through the surface, either way
		_wet[i] = 0.0 if w != null else -1.0
		if over != null:
			over.shot_cross(p, _vel[i], big)
	if w == null:
		return WATER_DRY
	var v: Vector2 = _vel[i]
	var k: float = exp(-delta * w.shot_drag)
	if _gravity[i] > 0.0:
		v = Vector2(v.x * k, lerpf(w.sink_speed, v.y, k * k))
	else:
		v *= k
		if v.length() < WATER_STOP:
			w.bubbles(p)
			return WATER_GONE
	_vel[i] = v
	if def.blast_radius > 0.0:
		_life[i] = maxf(_life[i], delta * 2.0)
	_wet[i] -= delta
	if _wet[i] <= 0.0:
		_wet[i] = WATER_BUBBLES_BIG if big else WATER_BUBBLES
		w.bubbles(p, 2 if big else 1)
	return WATER_IN


## It's done: a blast if it has one (and its split), else sparks if it hit a wall.
func _end(i: int, combat: Combat, wall: bool) -> void:
	var def: ProjectileDef = _def[i]
	var p: Vector2 = _pos[i]
	var split: FullChargeDef = _split[i]
	var source: HitSource = _src[i]
	var charges: int = _charges[i]
	var dir: float = _dir[i]
	var foe: bool = _enemy[i] == 1
	_remove(i)
	var mine: bool = def.on_blow != null and def.on_blow.kind == OnBlowDef.Kind.MINE
	if mine:  # settles, arms, and blows (its own blast) when something comes close
		combat.zones.add({ "kind": &"mine", "at": p, "arm": def.on_blow.arm, "reach": def.on_blow.reach,
			"life": def.on_blow.life, "blast_r": def.blast_radius,
			"blast_d": def.blast_damage * Combat.damage_scale(), "color": def.color, "source": source,
			"dust": def.blast_dust, "debris": def.blast_debris })
	elif def.blast_radius > 0.0:
		combat.explode(p, def.blast_radius, def.blast_damage * Combat.damage_scale(), def.color, source,
			def.blast_dust, def.blast_debris)
		if split != null:  # a full charge: it splits as it blows
			for k: int in split.split_count:
				var a: float = -PI / 2.0 + (float(k) / maxf(1.0, split.split_count - 1) - 0.5) * split.split_arc
				add(split.split_into, p, Vector2.from_angle(a) * split.split_speed, null, source)
	elif wall:
		combat.fx.sparks(p, def.outline_color if foe and def.outline > 0.0 else def.color, 2 if foe else 4, 0.6)
		if not foe or randf() < FOE_CHIPS:
			combat.terrain_hit(p, 16.0, 0.5, false, 2)  # a chip or two off the wall
	if def.on_blow != null and not mine:
		combat.on_blow(def.on_blow, p, def.color, source)
	if def.split_into != null:  # its own split: a fan upward, or a ring
		var n: int = def.split_count if def.split_count > 0 else maxi(1, charges)
		for k: int in n:
			var a: float
			if def.split_arc >= TAU - 0.01:
				a = TAU * k / n
			else:
				a = -PI / 2.0 + ((float(k) / (n - 1) - 0.5) * def.split_arc if n > 1 else 0.0)
			a += randf() * def.split_jitter
			add(def.split_into, p, Vector2.from_angle(a) * def.split_speed, null, source, false,
				1.0 if k % 2 == 0 else -1.0)
	if def.ground_run != null:
		combat.ground_run(p, dir, def.ground_run, charges, def.color, source, def.blast_dust, def.blast_debris)


## An enemy shot touching the player hurts them (radius × 0.7 + the player's, like the JS).
func _hit_player(i: int, p: Vector2, combat: Combat) -> bool:
	var player: Player = combat.player
	if p.distance_to(player.position) >= _radius[i] * 0.7 + player.radius():
		return false
	combat.hurt_player(_vel[i].normalized(), _damage[i])
	return true


## Enemy shots within `reach` in front of `at` (facing `face`) fly back as the player's: fast,
## in the reflect colour, hurting for `damage`. Returns true if any did. (Port of heavies.js
## reflect().)
func reflect(at: Vector2, face: float, reach: float, damage: float, source: HitSource) -> bool:
	var any: bool = false
	var combat: Combat = Combat.current
	for i: int in _pos.size():
		if _enemy[i] == 0:
			continue
		var d: Vector2 = _pos[i] - at
		if d.x * face < -6.0 or d.length() > reach:
			continue
		_enemy[i] = 0
		_plain[i] = 0
		_vel[i] = Vector2(face * REFLECT_SPEED, d.y * 2.0)
		_damage[i] = damage * Combat.damage_scale()
		_color[i] = REFLECT_COLOR
		_life[i] = REFLECT_LIFE
		_screen[i] = 0
		_knock[i] = REFLECT_KNOCK
		_src[i] = source
		if _hit[i] != null:
			_hit[i] = []
		combat.fx.sparks(_pos[i], REFLECT_COLOR, 5, 0.6)
		any = true
	return any


## Living enemies by hash cell (each in every cell its circle, plus a margin, overlaps).
func _enemy_hash(combat: Combat) -> Dictionary:
	var hash: Dictionary = {}
	for e: Enemy in combat.enemies:
		if not e.alive():
			continue
		_hash_circle(hash, e, e.position, e.def.radius + HASH_MARGIN)
		for k: int in e.parts.size():  # (the crawler's body parts)
			_hash_circle(hash, e, e.parts[k], e.part_radius[k] + HASH_MARGIN)
	return hash


func _hash_circle(hash: Dictionary, e: Enemy, at: Vector2, r: float) -> void:
	for cy: int in range(floori((at.y - r) / HASH_CELL), floori((at.y + r) / HASH_CELL) + 1):
		for cx: int in range(floori((at.x - r) / HASH_CELL), floori((at.x + r) / HASH_CELL) + 1):
			var key: int = (cy + 1024) * 4096 + cx + 1024
			if not hash.has(key):
				hash[key] = []
			if not (hash[key] as Array).has(e):
				hash[key].append(e)


func _hash_key(x: float, y: float) -> int:
	return (floori(y / HASH_CELL) + 1024) * 4096 + floori(x / HASH_CELL) + 1024


## Returns true if the bullet is used up.
func _hit_enemies(i: int, p: Vector2, near: Array, combat: Combat) -> bool:
	for e: Enemy in near:
		if not e.alive():
			continue
		if not e.touches(p, _radius[i]):
			continue
		var hits: Variant = _hit[i]
		if hits != null:
			if (hits as Array).has(e):
				continue
			(hits as Array).append(e)
		var def: ProjectileDef = _def[i]
		if def.on_blow != null and def.on_blow.kind == OnBlowDef.Kind.MINE:
			continue  # a mine bomb doesn't blow on contact: it settles where it ends up
		if _on_hit[i] != null:
			(_on_hit[i] as Callable).call(e, p, _vel[i])
		for id: StringName in def.inflicts:  # statuses the shot itself puts on
			combat.apply_status(e, id)
		if def.bore_time > 0.0:  # grinds through it (in _bore_step), then carries on
			_bore[i] = { "t": _bore_len[i], "tick": 0.0, "enemy": e }
			continue
		if _damage[i] > 0.0:  # (a blast shot with no damage just blows on contact)
			combat.damage_enemy(e, _damage[i], _vel[i].normalized(), _knock[i], def.shake, def.hitstop, false, _src[i])
			e.flash_at(p)
		elif def.blast_radius <= 0.0:  # harmless (the Scythe's icicles): a push and a sparkle
			combat.push_enemy(e, _vel[i].normalized(), _knock[i], _color[i])
		if def.hop > 0.0:  # bounces up off it (the teeth)
			var hv: Vector2 = _vel[i]
			hv.y = -def.hop
			_vel[i] = hv
		if def.stick_time > 0.0:  # sticks in, at the angle it went in, to grind it
			_stick[i] = { "t": def.stick_time, "tick": 0.0, "ang": _vel[i].angle(), "enemy": e,
				"off": (p - e.position) * 0.6 }
			return true
		if def.blast_radius > 0.0 or hits == null or (hits as Array).size() > _pierce[i]:
			return true
	return false


## Things with a "hit" trigger (a switch) stop your shots and react. Returns true if used up.
func _hit_things(i: int, p: Vector2, combat: Combat) -> bool:
	for t: Thing in combat.things:
		if not t.catches(p, _radius[i]):
			continue
		var hits: Variant = _hit[i]
		if hits != null:
			if (hits as Array).has(t):
				continue
			(hits as Array).append(t)
		t.shot()
		if hits == null or _pierce[i] <= 0:
			return true
	return false


func _remove(i: int) -> void:
	var last: int = _pos.size() - 1
	_pos[i] = _pos[last]; _was[i] = _was[last]; _vel[i] = _vel[last]; _life[i] = _life[last]; _damage[i] = _damage[last]
	_radius[i] = _radius[last]; _gravity[i] = _gravity[last]; _pierce[i] = _pierce[last]
	_bounces[i] = _bounces[last]; _age[i] = _age[last]
	_screen[i] = _screen[last]; _def[i] = _def[last]; _hit[i] = _hit[last]; _split[i] = _split[last]
	_src[i] = _src[last]; _enemy[i] = _enemy[last]; _color[i] = _color[last]; _knock[i] = _knock[last]
	_wave[i] = _wave[last]; _back[i] = _back[last]; _returned[i] = _returned[last]
	_charges[i] = _charges[last]; _curl[i] = _curl[last]; _darted[i] = _darted[last]; _stick[i] = _stick[last]
	_scale[i] = _scale[last]; _dir[i] = _dir[last]; _ricochet[i] = _ricochet[last]
	_trail[i] = _trail[last]; _smoke_t[i] = _smoke_t[last]; _wet[i] = _wet[last]
	_bore[i] = _bore[last]; _bore_len[i] = _bore_len[last]; _grind[i] = _grind[last]
	_plain[i] = _plain[last]; _on_hit[i] = _on_hit[last]
	_resize(last)


## (Packed arrays are values: each one has to be resized by name.)
func _resize(n: int) -> void:
	_pos.resize(n); _was.resize(n); _vel.resize(n); _life.resize(n); _damage.resize(n); _radius.resize(n)
	_gravity.resize(n); _pierce.resize(n); _bounces.resize(n); _age.resize(n)
	_screen.resize(n); _def.resize(n); _hit.resize(n); _split.resize(n); _src.resize(n)
	_enemy.resize(n); _color.resize(n); _knock.resize(n); _wave.resize(n); _back.resize(n); _returned.resize(n)
	_charges.resize(n); _curl.resize(n); _darted.resize(n); _stick.resize(n); _scale.resize(n); _dir.resize(n)
	_ricochet.resize(n); _trail.resize(n); _smoke_t.resize(n); _wet.resize(n)
	_bore.resize(n); _bore_len.resize(n); _grind.resize(n); _plain.resize(n); _on_hit.resize(n)


## A looping area wrapped the player by `step`: every shot (and its tail) shifts with it.
func loop_shift(step: Vector2) -> void:
	for i: int in _pos.size():
		_pos[i] += step
		_was[i] += step
		if _trail[i] != null:
			var tr: PackedVector2Array = _trail[i]
			for k: int in tr.size():
				tr[k] += step
			_trail[i] = tr


func _view_rect() -> Rect2:
	var vp: Viewport = get_viewport()
	return vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()


## Where shot i is drawn: `f` of the way (0 to 1) from its last tick's place to this one's.
func shown_at(i: int, f: float) -> Vector2:
	return _was[i].lerp(_pos[i], f)


## Plain shots: a dot stretched along its speed (the JS default shot), one MultiMesh instance each.
func _fill_multimesh() -> void:
	var n: int = _pos.size()
	if _mm.instance_count < n * 3:  # (up to three each: an enemy's has a dark edge and maybe an outline under it)
		_mm.instance_count = maxi(maxi(n * 3, _mm.instance_count * 2), 256)
		_buf.resize(_mm.instance_count * FLOATS)
	var f: float = Engine.get_physics_interpolation_fraction()
	var k: int = 0
	_custom = 0
	_tails = 0
	for i: int in n:
		var def: ProjectileDef = _def[i]
		if def.tail_length > 0:
			_tails += 1
		if not def.look.is_empty() or def.blast_radius > 0.0 or def.ring > 0.0:
			_custom += 1
			continue
		var v: Vector2 = _vel[i]
		var speed: float = v.length()
		var c: float = 1.0
		var s: float = 0.0
		if speed > 0.0:
			c = v.x / speed
			s = v.y / speed
		var r: float = _radius[i]
		var stretch: float = minf(18.0, speed * 0.018)
		var at: Vector2 = _was[i].lerp(_pos[i], f) - Vector2(c, s) * stretch * 0.5
		if _enemy[i] == 1:
			var rim: float = r + def.outline + FOE_RIM
			_put_dot(k, at, c, s, rim + stretch * 0.5, rim, Fx.INK)
			k += 1
		if def.outline > 0.0 and _enemy[i] == 1:
			_put_dot(k, at, c, s, r + def.outline + stretch * 0.5, r + def.outline, def.outline_color)
			k += 1
		_put_dot(k, at, c, s, r + stretch * 0.5, r, _color[i])
		k += 1
	_mm.buffer = _buf
	_mm.visible_instance_count = k


## MultiMesh instance k: a dot at `at`, `rx` long along (c, s) and `ry` across.
func _put_dot(k: int, at: Vector2, c: float, s: float, rx: float, ry: float, col: Color) -> void:
	var o: int = k * FLOATS
	_buf[o] = c * rx; _buf[o + 1] = -s * ry; _buf[o + 2] = 0.0; _buf[o + 3] = at.x
	_buf[o + 4] = s * rx; _buf[o + 5] = c * ry; _buf[o + 6] = 0.0; _buf[o + 7] = at.y
	_buf[o + 8] = col.r; _buf[o + 9] = col.g; _buf[o + 10] = col.b; _buf[o + 11] = col.a


## Shots with a custom look polygon, ring shots, and blast shots without one.
func _draw() -> void:
	var t0: int = Time.get_ticks_usec()
	if _custom == 0 and _tails == 0:
		draw_usec = 0
		return
	var f: float = Engine.get_physics_interpolation_fraction()
	for i: int in _pos.size():  # tails first, under the shots
		var tr: Variant = _trail[i]
		if tr == null or (tr as PackedVector2Array).size() < 2:
			continue
		var pts: PackedVector2Array = tr
		pts[-1] = shown_at(i, f)  # (a copy)
		var col: Color = (_def[i] as ProjectileDef).tail_color
		var r: float = _radius[i]
		for k: int in range(1, pts.size()):
			var t: float = float(k) / pts.size()
			draw_line(pts[k - 1], pts[k], Color(col, t * 0.7), maxf(1.0, r * 1.4 * t))
	for i: int in _pos.size():
		var def: ProjectileDef = _def[i]
		var at: Vector2 = shown_at(i, f)
		if def.ring > 0.0:  # a ring: ink edge under, its colour over, breathing a little
			draw_set_transform(Vector2.ZERO)
			var rr: float = _radius[i] * (1.0 + 0.06 * sin(_age[i] * 14.0)) - def.ring * 0.5
			draw_arc(at, rr, 0.0, TAU, 40, Fx.INK, def.ring + (FOE_RIM * 2.0 if _enemy[i] == 1 else 4.0), true)
			draw_arc(at, rr, 0.0, TAU, 40, _color[i], def.ring, true)
		elif not def.look.is_empty():
			var rot: float = _age[i] * def.spin if def.spin != 0.0 else _vel[i].angle()
			if _stick[i] != null:
				rot = _stick[i].ang
			draw_set_transform(at, rot, Vector2(_scale[i], _scale[i]))
			if _enemy[i] == 1:
				var edge: PackedVector2Array = def.look.duplicate()
				edge.append_array([def.look[0], def.look[1]])  # (closes the last corner too)
				draw_polyline(edge, Fx.INK, FOE_RIM * 2.0)
			draw_colored_polygon(def.look, _color[i])
		elif def.blast_radius > 0.0:  # a blast shot with no look of its own (the Bomb's): its colour, with a blinking core
			draw_set_transform(Vector2.ZERO)
			if _enemy[i] == 1:
				draw_circle(at, def.radius + FOE_RIM, Fx.INK)
			draw_circle(at, def.radius, _color[i])
			var core: Color = Color("#ff3f7f") if int(_age[i] * 10.0) % 2 == 1 else Fx.INK
			draw_circle(at, def.radius * 0.4, core)
	draw_set_transform(Vector2.ZERO)
	draw_usec = Time.get_ticks_usec() - t0


## A unit circle as a triangle mesh.
static func _circle_mesh(segments: int) -> ArrayMesh:
	var verts: PackedVector2Array = []
	for i: int in segments:
		var a0: float = TAU * i / segments
		var a1: float = TAU * (i + 1) / segments
		verts.append_array([Vector2.ZERO, Vector2.from_angle(a0), Vector2.from_angle(a1)])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
