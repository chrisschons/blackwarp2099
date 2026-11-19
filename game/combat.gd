class_name Combat
extends Node
## Damage and the feedback that makes it feel good: hit flash, knockback, ink, shake, hitstop
## (port of theblackwarp game/combat.js). One per room; reach it with Combat.current.
## Keep it above the player, enemies and bullets in the tree so it ticks first.

static var current: Combat

@export var player: Player
@export var bullets: Bullets
@export var fx: Fx
## Ink and scrap drops. Made at start if not set.
@export var pickups: Pickups

## Screen shake in world units. Decays 40 per second. Add to it with add_shake (capped).
var shake: float = 0.0
## Hitstop seconds left. While > 0, the player, enemies and bullets hold; effects keep going.
var stop: float = 0.0
## Seconds since the room started (for wobble and wing flaps).
var t: float = 0.0
var enemies: Array[Enemy] = []
var _events: Array[Dictionary] = []  ## { t, fn }: things to do later (a ground run's steps)


func _enter_tree() -> void:
	current = self


func _ready() -> void:
	if pickups == null:
		pickups = Pickups.new()
		pickups.name = "Pickups"
		get_parent().add_child.call_deferred(pickups)
	Progress.leveled.connect(_on_leveled)


## Every damage the player deals is scaled by this: the tune multiplier and the level's.
static func damage_scale() -> float:
	return Tune.damage * Progress.damage_for(Progress.level)


func _on_leveled(_level: int) -> void:
	add_shake(4.0)


## Add screen shake (× Tune.shake), never past Tune.shake_max, so shakes don't pile up.
func add_shake(amount: float) -> void:
	shake = minf(Tune.shake_max, shake + amount * Tune.shake)


func _exit_tree() -> void:
	if current == self:
		current = null


func _physics_process(delta: float) -> void:
	t += delta
	shake = maxf(0.0, shake - delta * 40.0)
	stop = maxf(0.0, stop - delta)
	if stop > 0.0 or _events.is_empty():
		return
	var due: Array[Dictionary] = []
	for ev: Dictionary in _events:
		ev.t -= delta
		if ev.t <= 0.0:
			due.append(ev)
	_events = _events.filter(func(ev: Dictionary) -> bool: return ev.t > 0.0)
	for ev: Dictionary in due:
		(ev.fn as Callable).call()


## Call fn after `seconds` (held during hitstop).
func after(seconds: float, fn: Callable) -> void:
	_events.append({ "t": seconds, "fn": fn })


## A run of explosions crawling along the terrain from `at` the way `dir` points (the Quake;
## actions/blast.js crawlRun). Longer with more charges.
func ground_run(at: Vector2, dir: float, g: GroundRunDef, charges: int, color: Color, source: HitSource) -> void:
	var room: Room = get_parent() as Room
	if room == null:
		return
	var solids: Solids = room.solids
	var n: int = maxi(g.steps_min, roundi(g.steps * (1.0 + g.steps_per_charge * charges)))
	var edge: Dictionary = solids.nearest_edge(at, g.search)
	var run: Dictionary = { "stopped": false, "edge": edge, "way": solids.pick_way(edge, dir) if not edge.is_empty() else 1 }
	for i: int in n:
		after(i * g.every + 0.0001, func() -> void:
			if run.stopped:
				return
			var k: float = minf(1.0, float(i) / maxf(1.0, g.steps - 1))
			var p: Vector2
			if run.edge.is_empty():  # no surface near: along at its own height, until a wall
				p = Vector2(at.x + dir * g.gap * i, at.y)
				if i > 0 and solids.has_point(p):
					run.stopped = true
					return
			else:
				if i > 0:
					solids.crawl(run.edge, g.gap, run.way)
				p = solids.edge_point(run.edge).point
			explode(p, lerpf(g.radius_min, g.radius_max, k), g.damage * Combat.damage_scale(), color, source)
			fx.sparks(p, color, 5, 0.5))


## True while hitstop holds everything.
static func frozen() -> bool:
	return current != null and current.stop > 0.0


## Hurt an enemy. n: hit direction (unit). quiet: no ink burst.
## Every hit goes through here: damage → knockback, flash, ink, shake, hitstop → Events.hit →
## kill check → Events.kill.
func damage_enemy(e: Enemy, dmg: float, n: Vector2, knock: float, hit_shake: float = 0.0,
		hitstop: float = 0.0, quiet: bool = false, source: HitSource = null) -> void:
	if not e.alive():
		return
	e.hp -= dmg
	e.flash = 0.07
	if knock > 0.0:
		if e.def.mass > 0.0:
			e.vel += n * knock / e.def.mass
		else:
			e.wobble = minf(8.0, e.wobble + knock / 40.0)
	if not quiet:
		fx.ink(e.position - n * e.def.radius * 0.5, n, e.def.color, 3 + roundi(dmg))
	add_shake(hit_shake)
	if hitstop > 0.0:
		stop = maxf(stop, hitstop * Tune.hitstop)
	Events.hit.emit(source, e, { "damage": dmg, "dir": n, "status": false })
	if e.hp <= 0.0:
		_kill(e, n, source)


func _kill(e: Enemy, n: Vector2, source: HitSource) -> void:
	e.die()
	if pickups != null:
		pickups.drop(e.position, e.def.ink, e.def.scrap)
	Events.kill.emit(source, e)
	fx.ink(e.position, n, e.def.color, 16, 1.6)
	fx.ink(e.position, n, Fx.INK, 10, 1.3)
	add_shake(5.0)


## Blast at p: damage falls off to half at the edge, knock 300 at the centre. Big blasts shake more.
func explode(p: Vector2, radius: float, dmg: float, color: Color, source: HitSource = null) -> void:
	for e: Enemy in enemies:
		if not e.alive():
			continue
		var to: Vector2 = e.position - p
		var reach: float = radius + e.def.radius
		var d: float = to.length()
		if d > reach:
			continue
		var k: float = 1.0 - d / reach * 0.5
		damage_enemy(e, dmg * k, to / d if d > 0.0 else Vector2.ZERO, 300.0 * k, 0.0, 0.0, true, source)
	fx.ring(p, radius, color)
	fx.ink(p, Vector2.UP, color, roundi(radius / 8.0), radius / 70.0)
	add_shake(radius / 16.0)


## The player gets hit: loses `damage` health, knocked back, a second of blinking invulnerability.
## (Port of combat.js hurtPlayer.)
func hurt_player(n: Vector2, damage: float = 1.0) -> void:
	if player.hurt > 0.0 or player.dead:
		return
	player.hurt = 1.0
	player.position += n * 26.0
	add_shake(9.0)
	fx.ink(player.position, n, Color("#35e0c0"), 10, 1.2)
	player.take_damage(maxi(1, roundi(damage)))


func nearest_enemy(p: Vector2, max_d: float = INF) -> Enemy:
	var best: Enemy = null
	for e: Enemy in enemies:
		if not e.alive():
			continue
		var d: float = p.distance_to(e.position) - e.def.radius
		if d < max_d:
			max_d = d
			best = e
	return best
