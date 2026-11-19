class_name Bullets
extends Node2D
## Every projectile in one node: parallel arrays and one physics step (port of combat.js
## moveBullets). Plain shots draw through one MultiMesh; shots with a custom `look` polygon, and
## bombs, draw in _draw. Walls: the room's solid-cell grid. Enemies: a spatial hash rebuilt every
## step. A shot with a blast blows when it ends, touches an enemy or runs out of bounces; one
## carrying a FullChargeDef splits as it blows. Enemy shots (`enemy`) hurt the player instead of
## enemies; a punch or block can reflect them (`reflect`), turning them into the player's.

const OFFSCREEN: float = 30.0  ## world units past the screen edge before a shot is gone
const MAX_LIFE: float = 4.0  ## safety net for shots that never leave the screen
const HASH_CELL: float = 64.0
const HASH_MARGIN: float = 16.0  ## largest bullet radius the enemy hash allows for
const FLOATS: int = 12  ## per MultiMesh instance: 2D transform (8) + colour (4)
const REFLECT_COLOR: Color = Color("#35e0c0")
const REFLECT_SPEED: float = 720.0
const REFLECT_LIFE: float = 1.2
const REFLECT_KNOCK: float = 120.0

var _pos: PackedVector2Array = []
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

var _room: Room
var _mm: MultiMesh
var _buf: PackedFloat32Array = []
var _custom: int = 0  ## bullets with a `look` polygon (drawn in _draw)

## Last physics step and last draw, in microseconds (shown on the debug readout).
var step_usec: int = 0
var draw_usec: int = 0


func _ready() -> void:
	_room = Room.current(self)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	_mm.mesh = _circle_mesh(12)
	# Bounds for culling: setting `buffer` directly doesn't update them, so cover any room.
	_mm.custom_aabb = AABB(Vector3(-100000, -100000, 0), Vector3(200000, 200000, 0))
	var mmi: MultiMeshInstance2D = MultiMeshInstance2D.new()
	mmi.multimesh = _mm
	add_child(mmi)


func count() -> int:
	return _pos.size()


## Fire one projectile. vel already includes speed and direction.
## side: the weave's sign (flips across a group fired together).
func add(def: ProjectileDef, at: Vector2, vel: Vector2, split: FullChargeDef = null,
		source: HitSource = null, enemy: bool = false, side: float = 1.0) -> void:
	_pos.append(at)
	_vel.append(vel)
	_life.append(def.life + randf() * def.life_random if def.life > 0.0 else MAX_LIFE)
	_screen.append(0 if def.life > 0.0 else 1)
	_damage.append(def.damage if enemy else def.damage * Combat.damage_scale())
	_radius.append(def.radius)
	_gravity.append(def.gravity)
	_pierce.append(def.pierce)
	_bounces.append(def.bounces)
	_age.append(0.0)
	_def.append(def)
	_hit.append([] if def.pierce > 0 else null)
	_split.append(split if split != null and split.split_count > 0 and split.split_into != null else null)
	_src.append(source)
	_enemy.append(1 if enemy else 0)
	_color.append(def.color)
	_knock.append(def.knock)
	_wave.append(def.wave * side)
	_back.append(def.returns_after)
	_returned.append(0)


func clear() -> void:
	_resize(0)


func _physics_process(_delta: float) -> void:
	if Combat.frozen():
		return
	var t0: int = Time.get_ticks_usec()
	_step(get_physics_process_delta_time())
	_fill_multimesh()
	step_usec = Time.get_ticks_usec() - t0
	queue_redraw()


func _step(delta: float) -> void:
	var combat: Combat = Combat.current
	var view: Rect2 = _view_rect().grow(OFFSCREEN)
	var solids: Solids = _room.solids if _room != null else null
	var hash: Dictionary = _enemy_hash(combat)
	var i: int = 0
	while i < _pos.size():
		var life: float = _life[i] - delta
		_life[i] = life
		_age[i] += delta
		var v: Vector2 = _vel[i]
		var g: float = _gravity[i]
		if g > 0.0:
			v.y += g * delta
			_vel[i] = v
		if _back[i] > 0.0 and _age[i] > _back[i] and _boomerang(i, delta, combat):
			continue
		var p: Vector2
		if _wave[i] != 0.0:
			var w: float = cos(_age[i] * 14.0) * _wave[i] * 14.0 * delta
			var d0: float = maxf(v.length(), 0.001)
			p = _pos[i] + v * delta + Vector2(-v.y, v.x) / d0 * w
			_pos[i] = p
		elif _bounces[i] > 0:
			p = _move_bouncing(i, v, delta, solids)
		else:
			p = _pos[i] + v * delta
			_pos[i] = p
		if life <= 0.0 or (_screen[i] == 1 and not view.has_point(p)):
			_end(i, combat, false)
			continue
		if solids != null and solids.has_point_fast(p):
			_end(i, combat, true)
			continue
		if _enemy[i] == 1:
			if _hit_player(i, p, combat):
				_remove(i)
				continue
			i += 1
			continue
		var key: int = _hash_key(p.x, p.y)
		if hash.has(key) and _hit_enemies(i, p, hash[key], combat):
			_end(i, combat, false)
			continue
		i += 1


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
	if solids != null and solids.has_point_fast(p) and _bounces[i] > 0:
		p.x -= v.x * delta
		v.x *= -0.5
		_bounces[i] -= 1
	p.y += v.y * delta
	if solids != null and solids.has_point_fast(p) and _bounces[i] > 0:
		p.y -= v.y * delta
		v.y *= -0.45
		v.x *= 0.8
		_bounces[i] -= 1
	_pos[i] = p
	_vel[i] = v
	return p


## It's done: a blast if it has one (and its split), else sparks if it hit a wall.
func _end(i: int, combat: Combat, wall: bool) -> void:
	var def: ProjectileDef = _def[i]
	var p: Vector2 = _pos[i]
	var split: FullChargeDef = _split[i]
	var source: HitSource = _src[i]
	_remove(i)
	if def.blast_radius > 0.0:
		combat.explode(p, def.blast_radius, def.blast_damage * Combat.damage_scale(), def.color, source)
		if split != null:
			for k: int in split.split_count:
				var a: float = -PI / 2.0 + (float(k) / maxf(1.0, split.split_count - 1) - 0.5) * split.split_arc
				add(split.split_into, p, Vector2.from_angle(a) * split.split_speed, null, source)
	elif wall:
		combat.fx.sparks(p, def.color, 4, 0.6)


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
		var r: float = e.def.radius + HASH_MARGIN
		for cy: int in range(floori((e.position.y - r) / HASH_CELL), floori((e.position.y + r) / HASH_CELL) + 1):
			for cx: int in range(floori((e.position.x - r) / HASH_CELL), floori((e.position.x + r) / HASH_CELL) + 1):
				var key: int = (cy + 1024) * 4096 + cx + 1024
				if not hash.has(key):
					hash[key] = []
				hash[key].append(e)
	return hash


func _hash_key(x: float, y: float) -> int:
	return (floori(y / HASH_CELL) + 1024) * 4096 + floori(x / HASH_CELL) + 1024


## Returns true if the bullet is used up.
func _hit_enemies(i: int, p: Vector2, near: Array, combat: Combat) -> bool:
	for e: Enemy in near:
		if not e.alive():
			continue
		var reach: float = _radius[i] + e.def.radius
		if p.distance_squared_to(e.position) > reach * reach:
			continue
		var hits: Variant = _hit[i]
		if hits != null:
			if (hits as Array).has(e):
				continue
			(hits as Array).append(e)
		var def: ProjectileDef = _def[i]
		if def.blast_radius > 0.0:
			return true  # a bomb blows on contact instead of hitting
		combat.damage_enemy(e, _damage[i], _vel[i].normalized(), _knock[i], def.shake, def.hitstop, false, _src[i])
		if hits == null or (hits as Array).size() > _pierce[i]:
			return true
	return false


func _remove(i: int) -> void:
	var last: int = _pos.size() - 1
	_pos[i] = _pos[last]; _vel[i] = _vel[last]; _life[i] = _life[last]; _damage[i] = _damage[last]
	_radius[i] = _radius[last]; _gravity[i] = _gravity[last]; _pierce[i] = _pierce[last]
	_bounces[i] = _bounces[last]; _age[i] = _age[last]
	_screen[i] = _screen[last]; _def[i] = _def[last]; _hit[i] = _hit[last]; _split[i] = _split[last]
	_src[i] = _src[last]; _enemy[i] = _enemy[last]; _color[i] = _color[last]; _knock[i] = _knock[last]
	_wave[i] = _wave[last]; _back[i] = _back[last]; _returned[i] = _returned[last]
	_resize(last)


## (Packed arrays are values: each one has to be resized by name.)
func _resize(n: int) -> void:
	_pos.resize(n); _vel.resize(n); _life.resize(n); _damage.resize(n); _radius.resize(n)
	_gravity.resize(n); _pierce.resize(n); _bounces.resize(n); _age.resize(n)
	_screen.resize(n); _def.resize(n); _hit.resize(n); _split.resize(n); _src.resize(n)
	_enemy.resize(n); _color.resize(n); _knock.resize(n); _wave.resize(n); _back.resize(n); _returned.resize(n)


func _view_rect() -> Rect2:
	var vp: Viewport = get_viewport()
	return vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()


## Plain shots: a dot stretched along its speed (the JS default shot), one MultiMesh instance each.
func _fill_multimesh() -> void:
	var n: int = _pos.size()
	if _mm.instance_count < n:
		_mm.instance_count = maxi(maxi(n, _mm.instance_count * 2), 256)
		_buf.resize(_mm.instance_count * FLOATS)
	var k: int = 0
	_custom = 0
	for i: int in n:
		var def: ProjectileDef = _def[i]
		if not def.look.is_empty() or def.blast_radius > 0.0:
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
		var rx: float = r + stretch * 0.5
		var p: Vector2 = _pos[i]
		var o: int = k * FLOATS
		_buf[o] = c * rx; _buf[o + 1] = -s * r; _buf[o + 2] = 0.0; _buf[o + 3] = p.x - c * stretch * 0.5
		_buf[o + 4] = s * rx; _buf[o + 5] = c * r; _buf[o + 6] = 0.0; _buf[o + 7] = p.y - s * stretch * 0.5
		var col: Color = _color[i]
		_buf[o + 8] = col.r; _buf[o + 9] = col.g; _buf[o + 10] = col.b; _buf[o + 11] = col.a
		k += 1
	_mm.buffer = _buf
	_mm.visible_instance_count = k


## Shots with a custom look polygon, and bombs.
func _draw() -> void:
	var t0: int = Time.get_ticks_usec()
	if _custom == 0:
		draw_usec = 0
		return
	for i: int in _pos.size():
		var def: ProjectileDef = _def[i]
		if not def.look.is_empty():
			draw_set_transform(_pos[i], _age[i] * def.spin if def.spin != 0.0 else _vel[i].angle())
			draw_colored_polygon(def.look, _color[i])
		elif def.blast_radius > 0.0:  # a bomb: its colour, with a blinking core
			draw_set_transform(Vector2.ZERO)
			draw_circle(_pos[i], def.radius, _color[i])
			var core: Color = Color("#ff3f7f") if int(_age[i] * 10.0) % 2 == 1 else Fx.INK
			draw_circle(_pos[i], def.radius * 0.4, core)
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
