class_name WaveSpawner
extends Node2D
## Plays a WaveDef in its room: after the wave's `start_delay`, enemies come out of Warp tears just
## outside the camera's view, keeping the alive count on the wave's curve; elites arrive at their
## times. A tear shows first as a mark on the screen edge facing it (and at the spot itself, for
## when the camera catches it), then the enemy comes in. Wave enemies don't respawn, do drop, and
## hunt the player. Stragglers (off screen a while, and far) are recycled: removed without a kill,
## so the count refills near the view. Elites never are. Reused later by the wreck heart's swarm phase (listen for `finished`).
## Starts when the room starts (or on `start()`, with `autostart` off); `restart()` starts it over.

## The wave began (after its start delay).
signal started
## An enemy came out of a tear.
signal spawned(enemy: Enemy)
## The wave's `duration` ran out (never, for an endless wave). Its enemies may still be alive.
signal finished
## After `finished`, the last of the wave's enemies (elites too) is dead or gone.
signal cleared

## Tries round the view's edge for one tear; none fit: that tear is skipped.
const TRIES: int = 12
## The edge mark sits this far in from the screen edge (screen pixels).
const EDGE_INSET: float = 22.0
const CREAM: Color = Color("#ece4d0")
const WARP: Color = Color("#ff3f7f")

@export var wave: WaveDef
## On: the wave starts when the room does. Off: it waits for `start()` (a trigger, a boss phase).
@export var autostart: bool = true
## When no spot outside the view fits (a room hardly bigger than the screen), tears open in view.
@export var in_view: bool = false
## Counts every enemy in the room toward the wave's number (ones already there, pieces, broods), not
## only its own.
@export var count_all: bool = false

## Seconds into the wave (from the end of its start delay).
var time: float = 0.0
## True while it spawns (between `started` and `finished`).
var running: bool = false
## True once `finished` has fired.
var done: bool = false
## True once `cleared` has fired.
var all_clear: bool = false
## True until `start()`, when `autostart` is off.
var waiting: bool = false
## How many should be alive now.
var target: int = 0
## Wave enemies killed.
var kills: int = 0
## Stragglers removed (off screen too long, too far).
var recycled: int = 0
## Tears skipped: no spot round the view fitted.
var skipped: int = 0

var _delay: float = 0.0
var _gap: float = 0.0
var _elites_due: Array[WaveElite] = []
## Tears opening: { defs: Array[EnemyDef], at: Vector2, t: float, seed: float }.
var _tears: Array[Dictionary] = []
var _mine: Array[Enemy] = []
## Seconds each regular wave enemy has been off screen (elites aren't in it: never recycled).
var _away: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _edge: Node2D  ## draws the edge marks, in screen space


func _ready() -> void:
	_rng.randomize()
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 2  # with the HUD
	add_child(layer)
	_edge = Node2D.new()
	_edge.draw.connect(_draw_edge)
	layer.add_child(_edge)
	Events.kill.connect(_on_kill)
	restart()
	waiting = not autostart


## Start the wave now (from the top), for a spawner with `autostart` off.
func start() -> void:
	restart()
	waiting = false


## No more come, and tears still opening close again. What's out stays.
func stop() -> void:
	waiting = true
	_tears.clear()
	Redraw.once(self)
	Redraw.once(_edge)


## Start the wave over: its enemies and tears gone, the clock at 0, the start delay again.
func restart() -> void:
	for e: Enemy in _mine:
		if is_instance_valid(e):
			e.queue_free()
	_mine.clear()
	_away.clear()
	_tears.clear()
	time = 0.0
	kills = 0
	recycled = 0
	skipped = 0
	target = 0
	running = false
	done = false
	all_clear = false
	_delay = wave.start_delay if wave != null else 0.0
	_gap = 0.0
	_elites_due.clear()
	if wave != null:
		for el: WaveElite in wave.elites:
			if el != null and el.enemy != null:
				_elites_due.append(el)
		_elites_due.sort_custom(func(a: WaveElite, b: WaveElite) -> bool: return a.at < b.at)


## Wave enemies alive now.
func alive_count() -> int:
	var n: int = 0
	for e: Enemy in _mine:
		if is_instance_valid(e) and e.alive():
			n += 1
	return n


func _physics_process(delta: float) -> void:
	var combat: Combat = Combat.current
	if wave == null or combat == null or combat.player == null or Combat.frozen() or combat.player.dead:
		return
	if Area.peaceful(self):  # a peaceful room: the wave never starts
		return
	if waiting:
		return
	Redraw.once(self)
	Redraw.once(_edge)
	if done:
		if not all_clear and alive_count() == 0:
			all_clear = true
			cleared.emit()
		return
	if not running:
		_delay -= delta
		if _delay <= 0.0:
			running = true
			started.emit()
		return
	time += delta
	_open_tears(delta)
	_recycle(delta)
	while not _elites_due.is_empty() and _elites_due[0].at <= time:
		var one: Array[EnemyDef] = [_elites_due.pop_front().enemy]
		_tear(one, true)
	target = wave.target(time)
	_gap -= delta
	var here: int = combat.enemies.filter(func(e: Enemy) -> bool: return e.alive() and not e is Breakable).size() if count_all else alive_count()
	var coming: int = here + _tears_holding()
	if _gap <= 0.0 and coming < target:
		_gap = _rng.randf_range(wave.tear_gap_min, maxf(wave.tear_gap_min, wave.tear_gap_max))
		var entry: WaveEntry = wave.pick(time, _rng.randf())
		if entry != null:
			var size: Vector2i = wave.per_tear(entry)
			var n: int = mini(_rng.randi_range(size.x, size.y), target - coming)
			var defs: Array[EnemyDef] = []
			for i: int in n:
				defs.append(entry.enemy)
			_tear(defs)
	if wave.length() > 0.0 and time >= wave.length():
		running = false
		done = true
		_tears.clear()
		finished.emit()


func _tears_holding() -> int:
	var n: int = 0
	for t: Dictionary in _tears:
		n += (t.defs as Array).size()
	return n


## Open a tear for these enemies (all one kind) at a spot that fits; skipped if none does.
func _tear(defs: Array[EnemyDef], elite: bool = false) -> void:
	var room: Area = Area.current(self)
	if room == null or defs.is_empty():
		return
	var at: Variant = _find_spot(room, defs[0])
	if at == null:
		skipped += 1
		return
	_tears.append({ "defs": defs, "at": at, "t": Tune.wave_tell, "seed": _rng.randf() * 100.0, "elite": elite })
	var fx: Fx = Combat.current.fx
	fx.ink(at, Vector2.ZERO, Fx.INK, 6, 0.8)
	Sfx.play(&"tear", at)  # from off screen: heard from the side it's on
	var ct: Transform2D = get_viewport().get_canvas_transform()
	var mark: Dictionary = edge_mark(ct * (at as Vector2), get_viewport().get_visible_rect().size, EDGE_INSET)
	if not mark.is_empty():  # a spray where the mark is, thrown inward
		fx.ink(ct.affine_inverse() * (mark.at as Vector2), -(mark.out as Vector2), Fx.INK, 8, 0.9)


func _open_tears(delta: float) -> void:
	for t: Dictionary in _tears.duplicate():
		t.t -= delta
		if t.t <= 0.0:
			_tears.erase(t)
			_come_out(t)


## The tear opens: its enemies come in, spread round the spot.
func _come_out(tear: Dictionary) -> void:
	var room: Area = Area.current(self)
	var combat: Combat = Combat.current
	var at: Vector2 = tear.at
	var defs: Array = tear.defs
	for i: int in defs.size():
		var def: EnemyDef = defs[i]
		var e: Enemy = Enemy.new()
		e.def = def
		e.respawns = false
		e.drops = true
		e.hunts = true
		e.elite = tear.get("elite", false)
		var p: Vector2 = _spread(room, at, def, i)
		e.position = p
		_mine.append(e)
		if not tear.get("elite", false):
			_away[e] = 0.0
		e.tree_exiting.connect(func() -> void:
			_mine.erase(e)
			_away.erase(e))
		add_child(e)
		e.vel = (combat.player.position - p).normalized() * 120.0  # out of the tear, toward you
		spawned.emit(e)
	combat.fx.play(EffectDef.find(&"dissolve-burst"), { "at": at, "color": (defs[0] as EnemyDef).color })
	combat.fx.ink(at, Vector2.ZERO, Fx.INK, 14, 1.3)


## Where the i-th of a group comes out: the first at the spot, the rest round it (hoppers side
## by side, crawlers further along the outline).
func _spread(room: Area, at: Vector2, def: EnemyDef, i: int) -> Vector2:
	if i == 0:
		return at
	var solids: Solids = room.solids
	var r: float = def.radius
	if def.brain is HopperBrain:
		var q: Vector2 = at + Vector2(ceili(i / 2.0) * (1.0 if i % 2 == 1 else -1.0) * r * 3.0, 0.0)
		return at if solids.has_point(q) else q
	if def.brain is CrawlerBrain:
		var edge: Dictionary = solids.nearest_edge(at, r * 3.0)
		if edge.is_empty():
			return at
		solids.crawl(edge, r * 1.45 * 7.0 * ceili(i / 2.0), 1 if i % 2 == 1 else -1)  # a body's length apart
		var e: Dictionary = solids.edge_point(edge)
		var q: Vector2 = (e.point as Vector2) + (e.normal as Vector2) * r * 0.8
		# (onto an edge buried in another shape, or out through a gap in the room's edge)
		return at if solids.has_point(q) or not Rect2(Vector2.ZERO, room.size).has_point(q) else q
	var p: Vector2 = at + Vector2.from_angle(_rng.randf() * TAU) * r * 2.5 * sqrt(float(i))
	return solids.push_out(p, r)


## Stragglers: a regular wave enemy off screen for Tune.wave_recycle_after and further than
## Tune.wave_recycle_distance from the player is removed (no kill, no drops).
func _recycle(delta: float) -> void:
	if Tune.wave_recycle_after <= 0.0 or _away.is_empty():
		return
	var room: Area = Area.current(self)
	if room == null:
		return
	var view: Rect2 = room.view_rect()
	var player: Vector2 = Combat.current.player.position
	for e: Enemy in _away.keys():
		if not is_instance_valid(e) or not e.alive():
			continue
		var off: bool = not view.grow(e.def.radius).has_point(e.position)
		_away[e] = (_away[e] as float) + delta if off else 0.0
		if should_recycle(_away[e], e.position.distance_to(player), Tune.wave_recycle_after, Tune.wave_recycle_distance):
			_away.erase(e)
			recycled += 1
			e.queue_free()


## Recycle one that's been off screen `away` seconds at `dist` from the player?
static func should_recycle(away: float, dist: float, after: float, far: float) -> bool:
	return after > 0.0 and away >= after and dist > far


func _on_kill(_source: HitSource, e: Enemy) -> void:
	if _mine.has(e):
		kills += 1


# ---------------- where they come from ----------------

## A spot for this enemy, or null: a crawler on the nearest terrain edge, a hopper above the view
## (else like the rest), anything else just outside the view.
func _find_spot(room: Area, def: EnemyDef) -> Variant:
	var view: Rect2 = room.view_rect()
	var player: Vector2 = Combat.current.player.position
	var r: float = def.radius
	var area: Rect2 = Rect2(Vector2.ZERO, room.size)
	var margin: float = Tune.wave_margin
	var near: float = Tune.wave_min_distance
	var solids: Solids = room.solids
	if def.brain is HopperBrain:  # drops in from above
		for i: int in TRIES / 2:
			var p: Vector2 = Vector2(_rng.randf_range(view.position.x, view.end.x),
				minf(view.position.y - margin - r - 1.0, player.y - near - 1.0))
			if not solids.has_point(p) and spot_ok(p, r, view, margin, area, player, near):
				return p
	for i: int in TRIES:
		var p: Vector2 = edge_point(view.grow(margin + r + 1.0), _rng.randf())
		if def.brain is CrawlerBrain:  # onto the nearest surface
			var at: Dictionary = solids.nearest_edge(p, 900.0)
			if at.is_empty():
				continue
			var q: Dictionary = solids.edge_point(at)
			p = (q.point as Vector2) + (q.normal as Vector2) * r * 0.8
			if solids.has_point_fast(p) or not spot_ok(p, r, view, margin, area, player, near):
				continue
			return p
		if solids.has_point(p):
			continue
		p = solids.push_out(p, r)
		if not solids.has_point(p) and spot_ok(p, r, view, margin, area, player, near):
			return p
	if in_view:
		for i: int in TRIES:
			var p: Vector2 = Vector2(_rng.randf(), _rng.randf()) * room.size
			if def.brain is CrawlerBrain:
				var at: Dictionary = solids.nearest_edge(p, 900.0)
				if at.is_empty():
					continue
				var q: Dictionary = solids.edge_point(at)
				p = (q.point as Vector2) + (q.normal as Vector2) * r * 0.8
			elif solids.has_point(p) or not solids.nearest_edge(p, r * 2.0).is_empty():
				continue
			if area.grow(-r).has_point(p) and not solids.has_point_fast(p) and p.distance_to(player) >= near:
				return p
	return null


## A spot fits: the enemy's circle is outside the view plus margin, inside the room, and at least
## `near` from the player.
static func spot_ok(p: Vector2, r: float, view: Rect2, margin: float, room: Rect2, player: Vector2, near: float) -> bool:
	return not view.grow(margin + r).has_point(p) and room.grow(-r).has_point(p) and p.distance_to(player) >= near


## A point on rect's outline: `roll` in [0, 1) is how far round it (clockwise from the top left).
static func edge_point(rect: Rect2, roll: float) -> Vector2:
	var w: float = rect.size.x
	var h: float = rect.size.y
	var d: float = roll * 2.0 * (w + h)
	if d < w:
		return rect.position + Vector2(d, 0.0)
	d -= w
	if d < h:
		return rect.position + Vector2(w, d)
	d -= h
	if d < w:
		return rect.end - Vector2(d, 0.0)
	d -= w
	return Vector2(rect.position.x, rect.end.y - d)


## Where the edge mark goes for a spot at `screen` (screen pixels): on the screen edge facing it,
## `inset` in. { at, out (unit, toward the edge), along (unit, along the edge) }; empty if the spot
## is on screen.
static func edge_mark(screen: Vector2, vp: Vector2, inset: float) -> Dictionary:
	if Rect2(Vector2.ZERO, vp).has_point(screen):
		return {}
	var c: Vector2 = vp / 2.0
	var d: Vector2 = screen - c
	var kx: float = (c.x - inset) / absf(d.x) if d.x != 0.0 else INF
	var ky: float = (c.y - inset) / absf(d.y) if d.y != 0.0 else INF
	if kx <= ky:
		return { "at": c + d * kx, "out": Vector2(signf(d.x), 0.0), "along": Vector2.DOWN }
	return { "at": c + d * ky, "out": Vector2(0.0, signf(d.y)), "along": Vector2.RIGHT }


# ---------------- the tear mark ----------------

## The tear at its spot (world space), for when the camera catches it.
func _draw() -> void:
	for t: Dictionary in _tears:
		var u: float = 1.0 - t.t / maxf(0.001, Tune.wave_tell)
		_draw_tear(self, t.at, Vector2.DOWN, u, t.seed, 1.6)


## Edge marks for tears off screen.
func _draw_edge() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var ct: Transform2D = get_viewport().get_canvas_transform()
	for t: Dictionary in _tears:
		var mark: Dictionary = edge_mark(ct * (t.at as Vector2), vp, EDGE_INSET)
		if mark.is_empty():
			continue
		var u: float = 1.0 - t.t / maxf(0.001, Tune.wave_tell)
		_draw_tear(_edge, mark.at, mark.along, u, t.seed, 1.0)


## A jagged ink slit along `along`, opening as u goes 0 → 1, with a cream rim and a Warp-pink core.
static func _draw_tear(on: CanvasItem, at: Vector2, along: Vector2, u: float, seed: float, k: float) -> void:
	var open: float = ease(clampf(u, 0.0, 1.0), 0.4)
	var length: float = (12.0 + 22.0 * open) * k
	var width: float = (2.0 + 7.0 * open) * k
	var across: Vector2 = along.orthogonal()
	var side_a: PackedVector2Array = []
	var side_b: PackedVector2Array = []
	var n: int = 7
	for i: int in n + 1:
		var s: float = float(i) / n
		var bulge: float = maxf(0.1, sin(s * PI))
		var jag: float = 0.55 + 0.45 * absf(sin(seed + i * 2.7))
		var c: Vector2 = at + along * (s - 0.5) * length + across * sin(seed * 1.3 + i * 1.9) * 1.5 * k
		side_a.append(c + across * width * 0.5 * bulge * jag)
		side_b.append(c - across * width * 0.5 * bulge * (1.5 - jag))
	side_b.reverse()
	var poly: PackedVector2Array = side_a + side_b
	on.draw_colored_polygon(poly, Fx.INK)
	poly.append(poly[0])
	on.draw_polyline(poly, Color(CREAM, 0.5 + 0.5 * open), 1.5 * k)
	on.draw_line(at - along * length * 0.3, at + along * length * 0.3, Color(WARP, open), maxf(1.0, width * 0.2))
