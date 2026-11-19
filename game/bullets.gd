class_name Bullets
extends Node2D
## Every projectile in one node: parallel arrays and one physics step (port of combat.js
## moveBullets). Plain shots draw through one MultiMesh; shots with a custom `look` polygon draw
## in _draw. Walls: the room's solid-cell grid. Enemies: a spatial hash rebuilt every step.

const OFFSCREEN: float = 30.0  ## world units past the screen edge before a shot is gone
const MAX_LIFE: float = 4.0  ## safety net for shots that never leave the screen
const HASH_CELL: float = 64.0
const HASH_MARGIN: float = 16.0  ## largest bullet radius the enemy hash allows for
const FLOATS: int = 12  ## per MultiMesh instance: 2D transform (8) + colour (4)

var _pos: PackedVector2Array = []
var _vel: PackedVector2Array = []
var _life: PackedFloat32Array = []
var _damage: PackedFloat32Array = []
var _radius: PackedFloat32Array = []
var _gravity: PackedFloat32Array = []
var _pierce: PackedInt32Array = []
var _screen: PackedByteArray = []  ## 1: ends when it leaves the screen
var _def: Array[ProjectileDef] = []
var _hit: Array = []  ## per bullet: null, or the Enemies it already hit (for pierce)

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
func add(def: ProjectileDef, at: Vector2, vel: Vector2) -> void:
	_pos.append(at)
	_vel.append(vel)
	_life.append(def.life + randf() * def.life_random if def.life > 0.0 else MAX_LIFE)
	_screen.append(0 if def.life > 0.0 else 1)
	_damage.append(def.damage * Tune.damage)
	_radius.append(def.radius)
	_gravity.append(def.gravity)
	_pierce.append(def.pierce)
	_def.append(def)
	_hit.append([] if def.pierce > 0 else null)


func clear() -> void:
	_resize(0)


func _physics_process(_delta: float) -> void:
	if Combat.frozen():
		return
	var t0: int = Time.get_ticks_usec()
	_step(get_physics_process_delta_time())
	_fill_multimesh()
	step_usec = Time.get_ticks_usec() - t0
	if _custom > 0 or draw_usec > 0:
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
		var v: Vector2 = _vel[i]
		var g: float = _gravity[i]
		if g > 0.0:
			v.y += g * delta
			_vel[i] = v
		var p: Vector2 = _pos[i] + v * delta
		_pos[i] = p
		if life <= 0.0 or (_screen[i] == 1 and not view.has_point(p)):
			_remove(i)
			continue
		if solids != null and solids.has_point_fast(p):
			combat.fx.sparks(p, _def[i].color, 4, 0.6)
			_remove(i)
			continue
		var key: int = _hash_key(p.x, p.y)
		if hash.has(key) and _hit_enemies(i, p, hash[key], combat):
			_remove(i)
			continue
		i += 1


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
		combat.damage_enemy(e, _damage[i], _vel[i].normalized(), def.knock, def.shake, def.hitstop)
		if hits == null or (hits as Array).size() > _pierce[i]:
			return true
	return false


func _remove(i: int) -> void:
	var last: int = _pos.size() - 1
	_pos[i] = _pos[last]; _vel[i] = _vel[last]; _life[i] = _life[last]; _damage[i] = _damage[last]
	_radius[i] = _radius[last]; _gravity[i] = _gravity[last]; _pierce[i] = _pierce[last]
	_screen[i] = _screen[last]; _def[i] = _def[last]; _hit[i] = _hit[last]
	_resize(last)


## (Packed arrays are values: each one has to be resized by name.)
func _resize(n: int) -> void:
	_pos.resize(n); _vel.resize(n); _life.resize(n); _damage.resize(n); _radius.resize(n)
	_gravity.resize(n); _pierce.resize(n); _screen.resize(n); _def.resize(n); _hit.resize(n)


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
		if not def.look.is_empty():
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
		var col: Color = def.color
		_buf[o + 8] = col.r; _buf[o + 9] = col.g; _buf[o + 10] = col.b; _buf[o + 11] = col.a
		k += 1
	_mm.buffer = _buf
	_mm.visible_instance_count = k


## Shots with a custom look polygon.
func _draw() -> void:
	var t0: int = Time.get_ticks_usec()
	for i: int in _pos.size():
		var def: ProjectileDef = _def[i]
		if def.look.is_empty():
			continue
		draw_set_transform(_pos[i], _vel[i].angle())
		draw_colored_polygon(def.look, def.color)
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
