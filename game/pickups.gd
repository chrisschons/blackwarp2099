class_name Pickups
extends Node2D
## Ink and scrap drops: one node, packed arrays (port of theblackwarp game/progress.js
## dropLoot / updatePickups / drawPickups). They burst out of a kill, then are pulled in harder the
## closer they are; ink also creeps toward the player from anywhere and never fades, scrap fades
## after LIFETIME. Ink is experience (Progress.gain_ink), scrap the currency.

const INK: int = 0
const SCRAP: int = 1
const SURGE: int = 2  ## starts a Surge at once
const RELIC: int = 3  ## a relic (from elites)
const WEAPON: int = 4  ## a weapon or a summon (dungeon runs); comes to you like ink and never fades
const MAGNET: Array[float] = [300.0, 180.0, 220.0, 220.0, 260.0]  ## strong pull inside this range, per kind
const SURGE_COLOR: Color = Color("#ff3f7f")
const INK_DRIFT: float = 70.0
## Top speed per kind (px/s): the pull eases them in instead of zooming.
const MAX_SPEED: Array[float] = [420.0, 600.0, 520.0, 520.0, 460.0]
## How hard the magnet pulls: (this near, this far) px/s², ink gentler than the rest.
const PULL: Array[Vector2] = [Vector2(1100.0, 300.0), Vector2(2600.0, 600.0), Vector2(2600.0, 600.0), Vector2(2600.0, 600.0),
	Vector2(1100.0, 300.0)]
const LIFETIME: float = 14.0
const SCRAP_COLOR: Color = Color("#c4582f")
const INK_RIM: Color = Color(0.925, 0.894, 0.816, 0.55)
const SCRAP_SHAPE: PackedVector2Array = [Vector2(-5, -3), Vector2(4, -4), Vector2(5, 3), Vector2(-3, 4)]

var _kind: PackedByteArray = []
var _pos: PackedVector2Array = []
var _vel: PackedVector2Array = []
var _t: PackedFloat32Array = []
var _spin: PackedFloat32Array = []
var _weapon: Dictionary = {}  ## a WEAPON's number in the arrays → its WeaponDef


func count() -> int:
	return _pos.size()


func drop(at: Vector2, ink: int, scrap: int) -> void:
	for i: int in ink + scrap:
		_kind.append(INK if i < ink else SCRAP)
		_pos.append(at)
		_vel.append(Vector2.from_angle(randf() * TAU) * (120.0 + randf() * 220.0))
		_t.append(0.0)
		_spin.append(randf() * 6.0)


## A relic pickup (elites drop them): picking it up adds a random relic to the run.
func drop_relic(at: Vector2) -> void:
	_kind.append(RELIC)
	_pos.append(at)
	_vel.append(Vector2.UP * 160.0)
	_t.append(0.0)
	_spin.append(0.0)


## A weapon or a summon: picking it up adds it to the run.
func drop_weapon(at: Vector2, w: WeaponDef) -> void:
	_weapon[_pos.size()] = w
	_kind.append(WEAPON)
	_pos.append(at)
	_vel.append(Vector2.UP * 200.0)
	_t.append(0.0)
	_spin.append(0.0)


## Weapons lying about.
func weapons() -> Array[WeaponDef]:
	var out: Array[WeaponDef] = []
	out.assign(_weapon.values())
	return out


## A surge pickup: a rare drop that starts a Surge at once.
func drop_surge(at: Vector2) -> void:
	_kind.append(SURGE)
	_pos.append(at)
	_vel.append(Vector2.from_angle(randf() * TAU) * 150.0)
	_t.append(0.0)
	_spin.append(0.0)


func _enter_tree() -> void:
	add_to_group(Area.LOOP_SHIFT)


## A looping area wrapped the player by `step`: the pickups shift with it.
func loop_shift(step: Vector2) -> void:
	for i: int in _pos.size():
		_pos[i] += step


func _physics_process(delta: float) -> void:
	var combat: Combat = Combat.current
	if combat == null or Combat.frozen():
		return
	var player: Player = combat.player
	var reach: float = player.radius() + 8.0
	var drag: float = exp(-delta * 4.0)
	var i: int = 0
	while i < _pos.size():
		_t[i] += delta
		_spin[i] += delta * 5.0
		var t: float = _t[i]
		var to: Vector2 = player.position - _pos[i]
		var d: float = maxf(to.length(), 0.001)
		var dir: Vector2 = to / d
		var v: Vector2 = _vel[i]
		var magnet: float = MAGNET[_kind[i]]
		if t > 0.35 and d < magnet:  # pulled harder the closer it gets
			v += dir * (PULL[_kind[i]].x * (1.0 - d / magnet) + PULL[_kind[i]].y) * delta
			var side: Vector2 = v - dir * v.dot(dir)  # sideways speed bleeds off, so it can't orbit
			v -= side * (1.0 - exp(-delta * 8.0))
		v *= drag
		if (_kind[i] == INK or _kind[i] == WEAPON) and t > 0.35:  # a slow creep toward the player from anywhere
			var along: float = v.dot(dir)
			if along < INK_DRIFT:
				v += dir * (INK_DRIFT - along) * minf(1.0, delta * 6.0)
		if t > 0.35:  # (the kill's burst can start them faster)
			v = v.limit_length(MAX_SPEED[_kind[i]])
		_vel[i] = v
		var step: Vector2 = v * delta
		# (caught if this step passes through reach too, so a fast one can't overshoot back and forth)
		var passed: float = Geometry2D.get_closest_point_to_segment(player.position, _pos[i], _pos[i] + step).distance_to(player.position)
		_pos[i] += step
		if minf(d, passed) < reach and t > 0.2 and not player.dead:
			if _kind[i] == WEAPON:
				DungeonRun.take_weapon(_weapon[i])
			else:
				_collect(_kind[i])
			_remove(i)
			continue
		if _kind[i] != INK and _kind[i] != WEAPON and t >= LIFETIME:
			_remove(i)
			continue
		i += 1
	queue_redraw()


func _collect(kind: int) -> void:
	if kind == SCRAP:
		Sfx.play(&"scrap")
		Run.scrap += 1
		Progress.scrap += 1
	elif kind == SURGE:
		Combat.current.surge.start()
	elif kind == RELIC:
		var ids: PackedStringArray = []
		for f: String in DirAccess.get_files_at(RelicDef.DIR):
			if f.ends_with(".tres"):
				ids.append(f.get_basename())
		if not ids.is_empty():
			Run.add_relic(StringName(ids[randi() % ids.size()]))
	else:
		Sfx.play(&"ink")
		Run.ink += 1
		Progress.gain_ink(1)
		Combat.current.surge.fill(Tune.surge_fill_ink)


func _remove(i: int) -> void:
	var last: int = _pos.size() - 1
	_weapon.erase(i)
	if _weapon.has(last):  # the last one moves into its place
		_weapon[i] = _weapon[last]
		_weapon.erase(last)
	_kind[i] = _kind[last]; _pos[i] = _pos[last]; _vel[i] = _vel[last]; _t[i] = _t[last]; _spin[i] = _spin[last]
	_kind.resize(last); _pos.resize(last); _vel.resize(last); _t.resize(last); _spin.resize(last)


func _draw() -> void:
	for i: int in _pos.size():
		if _kind[i] == RELIC:  # a spinning gold square
			draw_set_transform(_pos[i], _t[i] * 2.0)
			draw_rect(Rect2(-6, -6, 12, 12), Color("#ffd447"))
			draw_rect(Rect2(-6, -6, 12, 12), Fx.INK, false, 1.5)
			draw_set_transform(Vector2.ZERO)
			continue
		if _kind[i] == WEAPON:  # its colour in a frame: a square one for a weapon, a round one for a summon
			var w: WeaponDef = _weapon[i]
			var beat: float = 1.0 + sin(_t[i] * 6.0) * 0.12
			draw_circle(_pos[i], 20.0 * beat, Color(w.main_color(), 0.22))
			if w.slot == WeaponDef.Slot.PRIMARY:
				draw_rect(Rect2(_pos[i] - Vector2(11, 11), Vector2(22, 22)), Fx.INK)
				draw_rect(Rect2(_pos[i] - Vector2(9, 9), Vector2(18, 18)), Color("#ece4d0"), false, 2.0)
			else:
				draw_circle(_pos[i], 12.5, Fx.INK)
				draw_arc(_pos[i], 10.0, 0.0, TAU, 24, Color("#ece4d0"), 2.0)
			draw_circle(_pos[i], 5.0 * beat, w.main_color())
			continue
		if _kind[i] == SURGE:  # a pulsing star
			var k: float = 1.0 + sin(_t[i] * 10.0) * 0.2
			var star: PackedVector2Array = []
			for s: int in 10:
				star.append(_pos[i] + Vector2.from_angle(TAU * s / 10.0 - PI / 2.0) * (9.0 if s % 2 == 0 else 4.0) * k)
			draw_colored_polygon(star, SURGE_COLOR)
			continue
		if _kind[i] == INK:  # a drop of solid black ink, with a faint rim so it shows on dark rooms
			draw_circle(_pos[i], 4.0, Color.BLACK)
			draw_circle(_pos[i], 4.5, INK_RIM, false, 1.0)
			continue
		var fade: float = clampf((LIFETIME - _t[i]) / 2.0, 0.0, 1.0)
		draw_set_transform(_pos[i], _spin[i])
		draw_colored_polygon(SCRAP_SHAPE, Color(SCRAP_COLOR, fade))
		var outline: PackedVector2Array = SCRAP_SHAPE.duplicate()
		outline.append(SCRAP_SHAPE[0])
		draw_polyline(outline, Color(Fx.INK, fade), 1.2)
	draw_set_transform(Vector2.ZERO)
