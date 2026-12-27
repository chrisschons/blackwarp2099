class_name SuperAttack
extends Node2D
## Super attacks going on (plans/super-attacks.md): Surge fires them at a full meter, SuperRecipe says
## which. The bombing run drops the bombs you hold across the view; the giant drill crosses it at your
## height, grinding what it meets. Each takes on the other's effect when you hold both: bombs drill in
## before they blow, the drill leaves explosions behind it. With neither held, the crystal barrage
## bursts out round you and breaks shields.

const PROC: float = 0.2  ## a super hits a lot: each hit sets off relics this strongly
const TICK: float = 0.1
## A drill layer: how long a bomb grinds in an enemy or a wall before it blows, and how hard.
const DRILL_IN: float = 0.45
const DRILL_IN_GRIND: float = 1.2
## The giant drill slows to this while it chews an enemy, for up to CHEW s each.
const CHEW_SLOW: float = 0.35
const CHEW: float = 0.35
const DROP_SPEED: float = 260.0
const DROP_SLANT: float = 90.0
## Ink clouds and black holes stay a while, and one per bomb buried the view: only every so manyth
## bomb of that sort leaves one, the rest just blow.
const CLOUD_EVERY: int = 8
const MAX_TIME: float = 6.0  ## a drill that never gets out of the view (it moves with you) stops

## A bomb's outline when it drills in: a stubby bit, facing right.
const BIT: PackedVector2Array = [Vector2(16, 0), Vector2(3, 8), Vector2(-9, 6), Vector2(-9, -6), Vector2(3, -8)]

const CRYSTAL: ProjectileDef = preload("res://content/projectiles/super_crystal.tres")
## The crystals start this far out from you.
const CRYSTAL_FROM: float = 22.0

var _crystals: Array[Dictionary] = []  ## { t, angle, def, source }: crystals still to go
var _drops: Array[Dictionary] = []  ## { t, u, side, down, def, source }: bombs still to drop
var _drills: Array[Dictionary] = []  ## { wait, side, down, ... }: see _add_drill


func _enter_tree() -> void:
	add_to_group(Area.LOOP_SHIFT)
	add_to_group(&"glow")


func busy() -> bool:
	return not _drops.is_empty() or not _drills.is_empty() or not _crystals.is_empty()


func fire(r: SuperRecipe) -> void:
	var p: Player = Combat.current.player
	var down: Vector2 = Area.pull_at(1.0, p.position).normalized()
	if down == Vector2.ZERO:
		down = Vector2.DOWN
	var side: Vector2 = down.orthogonal()  # along the ground, the way you face
	if side.x * p.face < 0.0:
		side = -side
	match r.base:
		WeaponDef.Family.BOMB:
			_bombing(r, side, down)
		WeaponDef.Family.DRILL:
			_add_drill(r, side, down, 0.0)
			if r.size > 1:  # the second comes back the other way
				_add_drill(r, -side, down, 0.55)
		_:
			_barrage(r)


## The view's half width and height along `axis`.
static func reach_along(view: Vector2, axis: Vector2) -> float:
	return (absf(axis.x) * view.x + absf(axis.y) * view.y) / 2.0


## Where a bomb starts: straight up from `row` as far as `up`, but under any ceiling. With `row` in
## the ground, the first open spot from the top down. INF: no room in this column.
static func drop_point(row: Vector2, down: Vector2, up: float, solid: Callable, step: float = 16.0) -> Vector2:
	var steps: int = maxi(1, ceili(up / step))
	if not solid.call(row):
		var at: Vector2 = row
		for i: int in steps:
			var next: Vector2 = at - down * step
			if solid.call(next):
				break
			at = next
		return at
	for i: int in steps:
		var q: Vector2 = row - down * (up - i * step)
		if not solid.call(q):
			return q
	return Vector2.INF


## The held shot as this super uses it: harder, and with the layers' effects on it.
static func bomb_def(w: WeaponDef, power: float, drills_in: bool) -> ProjectileDef:
	var d: ProjectileDef = w.on_fire[0].duplicate()
	d.blast_damage *= power
	d.damage *= power
	d.jitter = 0.0
	if d.on_blow != null:
		d.on_blow = d.on_blow.duplicate()
		for key: StringName in [&"chain_damage", &"beam_damage", &"dps", &"pop_damage"]:
			d.on_blow.set(key, float(d.on_blow.get(key)) * power)
	if d.ground_run != null:
		d.ground_run = d.ground_run.duplicate()
		d.ground_run.damage *= power
	if drills_in:
		d.look = BIT
		d.bounces = 0
		d.stick_time = DRILL_IN
		d.stick_wall_time = DRILL_IN
		d.stick_grind = DRILL_IN_GRIND * power
	return d


static func _source(w: WeaponDef) -> HitSource:
	var s: HitSource = HitSource.of_weapon(w)
	s.proc = PROC
	s.from_super = true
	return s


## True for a shot that leaves something lying about where it blows.
static func leaves_cloud(d: ProjectileDef) -> bool:
	return d.on_blow != null and d.on_blow.kind in [OnBlowDef.Kind.INK, OnBlowDef.Kind.HOLE]


## The def for the `nth` bomb of one sort (from 0): `plain` is the same shot without its cloud.
static func nth_def(d: ProjectileDef, plain: ProjectileDef, nth: int) -> ProjectileDef:
	return d if nth % CLOUD_EVERY == 0 else plain


## Each kind held → [its def, its source, its def without the cloud], made once per super.
func _shots(r: SuperRecipe, drills_in: bool) -> Array[Array]:
	var made: Dictionary = {}
	var out: Array[Array] = []
	for w: WeaponDef in r.kinds[WeaponDef.Family.BOMB]:
		if not made.has(w):
			var d: ProjectileDef = bomb_def(w, r.power(), drills_in)
			var plain: ProjectileDef = d
			if leaves_cloud(d):
				plain = d.duplicate()
				plain.on_blow = null
			made[w] = [d, _source(w), plain]
		out.append(made[w])
	return out


# ---------------- the bombing run ----------------

func _bombing(r: SuperRecipe, side: Vector2, down: Vector2) -> void:
	var shots: Array[Array] = _shots(r, r.has_layer(WeaponDef.Family.DRILL))
	var n: int = Tune.super_bombs_big if r.size > 1 else Tune.super_bombs
	for go: int in r.size:
		var way: Vector2 = side if go % 2 == 0 else -side
		for i: int in n:
			var k: int = go * n + i
			var shot: Array = shots[k % shots.size()]
			_drops.append({ "t": k * Tune.super_bomb_every, "side": way, "down": down,
				"u": (i + 0.5) / n * 2.0 - 1.0, "source": shot[1],
				"def": nth_def(shot[0], shot[2], floori(float(k) / shots.size())) })


func _drop(d: Dictionary) -> void:
	var combat: Combat = Combat.current
	var view: Rect2 = combat.bullets._view_rect()
	var side: Vector2 = d.side
	var down: Vector2 = d.down
	var c: Vector2 = view.get_center()
	var row: Vector2 = c + side * (float(d.u) * reach_along(view.size, side)) \
		+ down * (combat.player.position - c).dot(down)
	var up: float = (row - c).dot(down) + reach_along(view.size, down)
	var at: Vector2 = drop_point(row, down, up, _solid())
	if at != Vector2.INF:
		combat.bullets.add(d.def, at, down * DROP_SPEED + side * DROP_SLANT, null, d.source)


func _solid() -> Callable:
	var room: Area = Area.current(self)
	if room == null or room.solids == null:
		return func(_p: Vector2) -> bool: return false
	return room.solids.has_point_fast


# ---------------- the crystal barrage ----------------

## The crystal at this summon level: each level makes it bigger and last longer.
static func crystal_def(level: int, power: float) -> ProjectileDef:
	var d: ProjectileDef = CRYSTAL.duplicate()
	var more: int = clampi(level, 1, Tune.super_crystal_level_max) - 1
	d.radius = Tune.super_crystal_radius + Tune.super_crystal_radius_per_level * more
	d.life = Tune.super_crystal_life + Tune.super_crystal_life_per_level * more
	d.damage = Tune.super_crystal_damage * power
	var k: float = d.radius / CRYSTAL.radius  # (its outline is drawn for the file's radius)
	d.look = Transform2D.IDENTITY.scaled(Vector2(k, k)) * CRYSTAL.look
	return d


## A ring of them, one after another, the first at the nearest enemy (or the way you face).
func _barrage(r: SuperRecipe) -> void:
	var p: Player = Combat.current.player
	var def: ProjectileDef = crystal_def(r.level, r.power())
	var source: HitSource = _source(null)
	source.heavy = true  # (it breaks shields)
	var near: Enemy = Combat.current.nearest_target(p.position, def.speed * def.life + CRYSTAL_FROM)
	var first: float = (near.position - p.position).angle() if near != null else (0.0 if p.face > 0.0 else PI)
	for i: int in Tune.super_crystals:
		_crystals.append({ "t": i * Tune.super_crystal_every, "def": def, "source": source,
			"angle": first + TAU * i / Tune.super_crystals })


func _send_crystal(d: Dictionary) -> void:
	var out: Vector2 = Vector2.from_angle(d.angle)
	var def: ProjectileDef = d.def
	Combat.current.bullets.add(def, Combat.current.player.position + out * CRYSTAL_FROM, out * def.speed,
		null, d.source)


# ---------------- the giant drill ----------------

func _add_drill(r: SuperRecipe, side: Vector2, down: Vector2, wait: float) -> void:
	var w: WeaponDef = r.kinds[WeaponDef.Family.DRILL][0]
	_drills.append({ "wait": wait, "side": side, "down": down, "on": false, "at": Vector2.ZERO, "t": 0.0,
		"tick": 0.0, "since": 0.0, "n": 0, "chewed": {}, "power": r.power(), "source": _source(w),
		"color": w.main_color(),
		"bombs": _shots(r, false) if r.has_layer(WeaponDef.Family.BOMB) else ([] as Array[Array]) })


## Moves one drill on. True once it has left the view.
func _step_drill(d: Dictionary, delta: float) -> bool:
	var combat: Combat = Combat.current
	var view: Rect2 = combat.bullets._view_rect()
	var side: Vector2 = d.side
	var down: Vector2 = d.down
	var c: Vector2 = view.get_center()
	var out: float = reach_along(view.size, side) + Tune.super_drill_radius * 2.0
	if not d.on:
		d.wait -= delta
		if d.wait > 0.0:
			return false
		d.on = true
		d.at = c - side * out + down * (combat.player.position - c).dot(down)
	d.t += delta
	var touching: Array[Enemy] = []
	var slow: bool = false
	for e: Enemy in combat.enemies:
		if not e.alive() or not e.touches(d.at, Tune.super_drill_radius):
			continue
		touching.append(e)
		var id: int = e.get_instance_id()
		if not d.chewed.has(id):  # the first touch
			d.chewed[id] = 0.0
			combat.damage_enemy(e, Tune.super_drill_hit * d.power * Combat.damage_scale(), side, 60.0, 2.0, 0.0,
				false, d.source)
		d.chewed[id] += delta
		slow = slow or d.chewed[id] < CHEW
	d.tick -= delta
	if d.tick <= 0.0:
		d.tick = TICK
		for e: Enemy in touching:
			combat.damage_enemy(e, Tune.super_drill_grind * d.power * Combat.damage_scale(), side, 30.0, 0.0, 0.0,
				true, d.source)
		if not touching.is_empty() or (_solid().call(d.at) as bool):
			combat.fx.sparks(d.at + side * Tune.super_drill_radius, d.color, 5, 0.9)
		combat.bullets.cut_enemy_shots(func(q: Vector2, rad: float) -> bool:
			return q.distance_to(d.at) < Tune.super_drill_radius + rad, d.color)
	var step: float = Tune.super_drill_speed * (CHEW_SLOW if slow else 1.0) * delta
	d.at += side * step
	d.since += step
	if not (d.bombs as Array).is_empty() and d.since >= Tune.super_drill_bomb_gap:
		d.since = 0.0
		_blow_behind(d)
	return (d.at - c).dot(side) > out or d.t > MAX_TIME


## One of the bombs held goes off where the drill has just been.
func _blow_behind(d: Dictionary) -> void:
	var sorts: int = (d.bombs as Array).size()
	var shot: Array = d.bombs[d.n % sorts]
	var def: ProjectileDef = nth_def(shot[0], shot[2], floori(float(d.n) / sorts))
	d.n += 1
	def.gravity = 0.0
	def.life = 0.12
	Combat.current.bullets.add(def, d.at - d.side * Tune.super_drill_radius, Vector2.ZERO, null, shot[1])


# ---------------- running and drawing ----------------

func _physics_process(delta: float) -> void:
	if not busy():
		return
	Redraw.once(self)
	if Combat.current == null or Combat.frozen():
		return
	if Combat.current.player.dead:
		_crystals.clear()
		_drops.clear()
		_drills.clear()
		return
	for d: Dictionary in _crystals:
		d.t -= delta
		if d.t <= 0.0:
			_send_crystal(d)
	_crystals = _crystals.filter(func(d: Dictionary) -> bool: return d.t > 0.0)
	for d: Dictionary in _drops:
		d.t -= delta
		if d.t <= 0.0:
			_drop(d)
	_drops = _drops.filter(func(d: Dictionary) -> bool: return d.t > 0.0)
	_drills = _drills.filter(func(d: Dictionary) -> bool: return not _step_drill(d, delta))


## A looping area wrapped the player by `step`.
func loop_shift(step: Vector2) -> void:
	for d: Dictionary in _drills:
		d.at += step


func _draw() -> void:
	for d: Dictionary in _drills:
		if d.on:
			_draw_drill(d)
	draw_set_transform(Vector2.ZERO)


## A cone with flutes winding along it, on a shank, in the held drill's colour with an ink edge.
func _draw_drill(d: Dictionary) -> void:
	var r: float = Tune.super_drill_radius
	var rattle: Vector2 = Vector2(0.0, sin(d.t * 90.0) * 1.5)
	draw_set_transform(d.at + rattle, (d.side as Vector2).angle(), Vector2(r, r))
	var col: Color = d.color
	var body: PackedVector2Array = [Vector2(1.9, 0), Vector2(-0.7, 1), Vector2(-1.0, 0.8), Vector2(-1.0, 0.42),
		Vector2(-1.9, 0.42), Vector2(-1.9, -0.42), Vector2(-1.0, -0.42), Vector2(-1.0, -0.8), Vector2(-0.7, -1)]
	draw_colored_polygon(body, col)
	for i: int in 5:  # the flutes slide toward the tip as it turns
		var k: float = fposmod(i / 5.0 + d.t * 3.0, 1.0)
		var x: float = lerpf(-0.7, 1.75, k)
		var h: float = (1.9 - x) / 2.6
		var x2: float = minf(1.9, x + 0.34)
		draw_line(Vector2(x, -h), Vector2(x2, (1.9 - x2) / 2.6), Fx.INK, 0.12)
	body.append(body[0])
	draw_polyline(body, Fx.INK, 0.09)
