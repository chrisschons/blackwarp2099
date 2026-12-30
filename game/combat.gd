class_name Combat
extends Node
## Damage and the feedback that makes it feel good: hit flash, knockback, ink, shake, hitstop
## (port of theblackwarp game/combat.js). One per room; reach it with Combat.current.
## Keep it above the player, enemies and bullets in the tree so it ticks first.

static var current: Combat

## A blast went off (explode): scenery and snow give way.
signal blasted(at: Vector2, radius: float)

@export var player: Player
@export var bullets: Bullets
@export var fx: Fx
## Ink and scrap drops. Made at start if not set.
@export var pickups: Pickups
## Lingering zones and lines. Made at start if not set.
@export var zones: Zones
## Runs the relics carried. Made at start if not set.
@export var relics: RelicRunner
## The Surge meter and the Surge itself. Made at start if not set.
@export var surge: Surge
## Who's hidden behind front art (plans/complete/occlusion.md). Made at start if not set.
@export var occlusion: Occlusion

## Screen shake in world units. Decays 40 per second. Add to it with add_shake (capped).
var shake: float = 0.0
## Hitstop seconds left. While > 0, the player, enemies and bullets hold; effects keep going.
var stop: float = 0.0
## Seconds since the room started (for wobble and wing flaps).
var t: float = 0.0
var enemies: Array[Enemy] = []
## Things in the room (switches, hazards, NPCs with rigs).
var things: Array[Thing] = []
var _events: Array[Dictionary] = []  ## { t, fn }: things to do later (a ground run's steps)


func _enter_tree() -> void:
	current = self


func _ready() -> void:
	if pickups == null:
		pickups = Pickups.new()
		pickups.name = "Pickups"
		get_parent().add_child.call_deferred(pickups)
	if zones == null:
		zones = Zones.new()
		zones.name = "Zones"
		get_parent().add_child.call_deferred(zones)
	if relics == null:
		relics = RelicRunner.new()
		relics.name = "Relics"
		get_parent().add_child.call_deferred(relics)
	if surge == null:
		surge = Surge.new()
		surge.name = "Surge"
		add_child(surge)
	if occlusion == null:
		occlusion = Occlusion.new()
		occlusion.name = "Occlusion"
		add_child(occlusion)
	Progress.leveled.connect(_on_leveled)


## Every damage the player deals is scaled by this: the tune multiplier, the level's, and the stat
## relics'.
static func damage_scale() -> float:
	return Tune.damage * Progress.damage_for(Progress.level) * (1.0 + Run.stat(&"damage"))


## Fire rate, shot speed and charge time, with the stat relics.
static func fire_rate() -> float:
	return Tune.fire_rate * (1.0 + Run.stat(&"fire_rate"))


static func bullet_speed() -> float:
	return Tune.bullet_speed * (1.0 + Run.stat(&"bullet_speed"))


static func charge_time() -> float:
	return Tune.charge_time / (1.0 + Run.stat(&"charge_speed"))


## A weapon's time between shots now: its surge numbers while surging, ÷ the fire rate.
static func cooldown_of(w: WeaponDef, base: float = -1.0) -> float:
	var c: float = w.cooldown if base < 0.0 else base
	if Run.surging:
		c = w.surge_cooldown if w.surge_cooldown > 0.0 else c / Tune.surge_fire_rate
	if w.slot == WeaponDef.Slot.PRIMARY:
		c /= Run.stack_rate(w)
	return c / fire_rate()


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
func ground_run(at: Vector2, dir: float, g: GroundRunDef, charges: int, color: Color, source: HitSource,
		dust: bool = true, debris: float = 1.0) -> void:
	var room: Area = Area.current(self)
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
			var normal: Vector2 = Vector2.UP
			if not run.edge.is_empty():
				if i > 0:
					solids.crawl(run.edge, g.gap, run.way)
				var ep: Dictionary = solids.edge_point(run.edge)
				p = ep.point
				normal = ep.normal
			if g.column_height > 0.0:  # a column of fire out of the surface (the Flare)
				zones.add({ "kind": &"column", "at": p, "normal": normal, "h": g.column_height,
					"w": g.column_width, "life": g.column_life, "damage": g.damage * Combat.damage_scale(),
					"hit": [], "source": source })
				fx.sparks(p + normal * 10.0, Color("#ffcf6a"), 4, 0.6)
				if Tune.blast_shake:
					add_shake(0.6)
			else:
				explode(p, lerpf(g.radius_min, g.radius_max, k), g.damage * Combat.damage_scale(), color, source,
					dust, debris)
				fx.sparks(p, color, 5, 0.5))


## Put a status on an enemy.
func apply_status(e: Enemy, id: StringName) -> void:
	e.add_status(id)


## The shot's extra on blowing (the bomb types).
func on_blow(b: OnBlowDef, at: Vector2, color: Color, source: HitSource) -> void:
	match b.kind:
		OnBlowDef.Kind.CHAIN:
			chain_from(at, b.chain_reach, b.chain_hops, b.chain_damage * Combat.damage_scale(), Color("#d8f0ff"), source)
		OnBlowDef.Kind.BEAMS:
			var targets: Array[Enemy] = enemies.filter(func(e: Enemy) -> bool:
				return e.alive() and e.position.distance_to(at) < b.beam_within)
			if targets.any(func(e: Enemy) -> bool: return not e is Breakable):  # (enemies first)
				targets = targets.filter(func(e: Enemy) -> bool: return not e is Breakable)
			targets.sort_custom(func(p: Enemy, q: Enemy) -> bool: return p.position.distance_to(at) < q.position.distance_to(at))
			var dirs: Array[float] = []
			for e: Enemy in targets.slice(0, b.beam_count):
				dirs.append((e.position - at).angle())
			if dirs.is_empty():
				dirs = [0.0, PI]
			for a: float in dirs:
				laser_line(at, Vector2.from_angle(a), b.beam_reach, b.beam_damage * Combat.damage_scale(), source)
		OnBlowDef.Kind.HOLE:
			zones.add({ "kind": &"hole", "at": at, "reach": b.reach, "life": b.life, "dps": b.dps,
				"pop_r": b.pop_radius, "pop_d": b.pop_damage, "source": source })
		OnBlowDef.Kind.INK:
			zones.add({ "kind": &"ink", "at": at, "reach": b.reach, "life": b.life, "dps": b.dps, "source": source })
			fx.ink(at, Vector2.ZERO, Fx.INK, 14, 1.4)


## Lightning from `at` to the nearest enemy in reach, then hopping on (230 reach, ×0.8 damage),
## leaving each shocked. Returns how many it hit. (weapons/bomb.js chainFrom.)
func chain_from(at: Vector2, reach: float, hops: int, dmg: float, color: Color, source: HitSource) -> int:
	var pts: PackedVector2Array = [at]
	var hit: Array[Enemy] = []
	var from: Vector2 = at
	var r: float = reach
	for i: int in hops + 1:
		var best: Enemy = nearest_target(from, r, hit)
		if best == null:
			break
		hit.append(best)
		pts.append(best.position)
		damage_enemy(best, dmg, (best.position - from) / r, 80.0, 1.5, 0.0, false, source)
		apply_status(best, &"shock")
		from = best.position
		r = 230.0
		dmg *= 0.8
	if pts.size() > 1:
		zones.add({ "kind": &"bolt", "pts": pts, "life": 0.18, "color": color, "seed": randf() * 100.0 })
	return hit.size()


## An instant laser line from `at` along `dir`, stopped by walls; hits everything on it.
## (weapons/bomb.js laserLine.)
func laser_line(at: Vector2, dir: Vector2, reach: float, dmg: float, source: HitSource, width: float = 6.0) -> float:
	var room: Area = Area.current(self)
	var length: float = reach
	if room != null:
		var t: float = 0.0
		while t < reach:
			if room.solids.has_point_fast(at + dir * t):
				length = t
				break
			t += 8.0
	for e: Enemy in enemies:
		if not e.alive():
			continue
		var d: Vector2 = e.position - at
		var along: float = d.dot(dir)
		if along < -e.def.radius or along > length + e.def.radius or absf(d.cross(dir)) > e.def.radius + width:
			continue
		damage_enemy(e, dmg, dir, 160.0, 2.0, 0.0, false, source)
	bullets.cut_enemy_shots(func(q: Vector2, _r: float) -> bool:
		var d: Vector2 = q - at
		return d.dot(dir) > 0.0 and d.dot(dir) < length and absf(d.cross(dir)) < 10.0, Color("#9ef0ff"))
	zones.add({ "kind": &"ray", "at": at, "b": at + dir * length, "life": 0.22 })
	return length


## True while hitstop holds everything.
static func frozen() -> bool:
	return current != null and current.stop > 0.0


## Hurt an enemy. n: hit direction (unit). quiet: no ink burst.
## Every hit goes through here: damage → knockback, flash, ink, shake, hitstop → Events.hit →
## kill check → Events.kill.
## status: damage from a status (it doesn't arc, and Events.hit says so: relics ignore it).
func damage_enemy(e: Enemy, dmg: float, n: Vector2, knock: float, hit_shake: float = 0.0,
		hitstop: float = 0.0, quiet: bool = false, source: HitSource = null, status: bool = false) -> void:
	if not e.alive():
		return
	if e.def.brain != null:
		dmg = e.def.brain.guard(e, dmg, n, source, status)
	if e.ward > 0.0 and dmg > 0.0 and (source == null or not source.breaks_shields):  # a Warden's shield on it
		dmg *= Enemy.WARD_TAKES
		fx.sparks(e.position - n * e.def.radius, Enemy.WARD_COLOR, 1, 0.4)
	if dmg <= 0.0:
		return
	dmg *= e.damage_taken()
	e.hp -= dmg
	e.flash = 0.07
	e.flash_part = Enemy.FLASH_ALL
	_knock(e, n, knock)
	if not quiet:
		fx.ink(e.position - n * e.def.radius * 0.5, n, e.def.color, 3 + mini(roundi(dmg), 20))  # (a 400-damage hit was 403 drops)
	add_shake(hit_shake)
	if hitstop > 0.0:
		stop = maxf(stop, hitstop * Tune.hitstop)
	Events.hit.emit(source, e, { "damage": dmg, "dir": n, "status": status })
	if not status:
		e.arc_hit(dmg, self)
	if e.hp <= 0.0:
		_kill(e, n, source)


## The scrap a kill drops: ×the weapon's scrap_multiplier when its own hit (not a relic's) did it.
static func scrap_of(scrap: int, source: HitSource) -> int:
	if source == null or source.from_relic or source.weapon == null:
		return scrap
	return scrap * maxi(1, source.weapon.scrap_multiplier)


## A hit that does no damage (the Scythe's icicles): it pushes and sparkles, but doesn't flash the
## enemy, emit Events.hit (no relic procs, Surge fill or DPS) or count as a hit at all.
func push_enemy(e: Enemy, n: Vector2, knock: float, color: Color) -> void:
	if not e.alive():
		return
	_knock(e, n, knock)
	fx.sparks(e.position - n * e.def.radius * 0.5, color, 4, 0.5)


func _knock(e: Enemy, n: Vector2, knock: float) -> void:
	if knock <= 0.0:
		return
	if e.def.mass > 0.0:
		e.vel += n * knock / e.def.mass
	else:
		e.wobble = minf(8.0, e.wobble + knock / 40.0)


func _kill(e: Enemy, n: Vector2, source: HitSource) -> void:
	if e is Breakable:  # not an enemy: no kill, no relics
		(e as Breakable).smash(n, source)
		return
	if e.frozen():  # frozen solid: it shatters (the Frost Scepter's doubled scrap comes out of this)
		shatter(e)
	e.die()
	if pickups != null and e.drops:
		pickups.drop(e.position, e.def.ink, scrap_of(e.def.scrap, source) if Tune.scrap_drops else 0)
		if randf() < e.def.relic_chance:
			pickups.drop_relic(e.position)
		if randf() < Tune.surge_drop:
			pickups.drop_surge(e.position)
	Events.kill.emit(source, e)
	fx.ink(e.position, n, e.def.color, 16, 1.6)
	fx.ink(e.position, n, Fx.INK, 10, 1.3)
	add_shake(5.0)


## An enemy dying frozen: a burst of ice shards and a glassy break.
func shatter(e: Enemy) -> void:
	var ice: Color = Color("#d8f0ff")
	fx.sparks(e.position, ice, 14, 1.4)
	fx.sparks(e.position, Color("#8fd4ff"), 8, 0.9)
	fx.ink(e.position, Vector2.UP, ice, 10, 1.2)
	Sfx.play(&"ice_shatter", e.position)


## Blast at p: damage falls off to half at the edge, knock 300 at the centre. Big blasts shake more.
func explode(p: Vector2, radius: float, dmg: float, color: Color, source: HitSource = null, dust: bool = false,
		debris: float = 1.0) -> void:
	for e: Enemy in enemies:
		if not e.alive():
			continue
		var part: Vector3 = e.nearest_part(p)
		var to: Vector2 = Vector2(part.x, part.y) - p
		var reach: float = radius + part.z
		var d: float = to.length()
		if d > reach:
			continue
		var k: float = 1.0 - d / reach * 0.5
		damage_enemy(e, dmg * k, to / d if d > 0.0 else Vector2.ZERO, 300.0 * k, 0.0, 0.0, true, source)
	fx.ring(p, radius, color)
	fx.ink(p, Vector2.UP, color, roundi(radius / 8.0), radius / 70.0)
	terrain_hit(p, radius * 0.75, clampf(radius / 60.0, 0.6, 2.0), dust, -1, debris)
	var room: Area = Area.current(self)
	var w: Water = room.water_at(p.x) if room != null else null
	if w != null:  # at or near a water surface: a big push and a big splash
		w.blast(p, radius)
	blasted.emit(p, radius)
	if Tune.blast_shake:
		add_shake(radius / 16.0)


## A blast this strong (terrain_hit's power: blast radius / 60) also throws a dust cloud.
const BIG_BLAST: float = 1.2

## Debris (and with `dust`, a dust puff) off the terrain nearest p, if any is within `reach`: thrown
## out along the surface's normal. Blasts and shots against walls call it. `debris`: the chance of
## the chips (the area's `debris` off: never).
func terrain_hit(p: Vector2, reach: float, power: float, dust: bool, count: int = -1,
		debris: float = 1.0) -> void:
	var room: Area = Area.current(self)
	if room == null:
		return
	var edge: Dictionary = room.solids.nearest_edge(p, reach)
	if edge.is_empty():
		return
	var at: Dictionary = room.solids.edge_point(edge)
	var n: Vector2 = at.normal
	var from: Vector2 = (at.point as Vector2) + n * 4.0
	if room.debris and randf() < debris:
		fx.play(EffectDef.find(&"debris"), { "at": from, "dir": n, "power": power, "count": count })
	if dust:
		fx.play(EffectDef.find(&"dust-puff"), { "at": from + n * 4.0, "dir": n, "power": power })
	if dust and power >= BIG_BLAST:  # a big one: a boiling cloud too
		fx.play(EffectDef.find(&"dust-cloud"), { "at": from + n * 10.0, "dir": n, "power": power * 0.7 })


## The player gets hit: loses `damage` health, knocked back, a second of blinking invulnerability.
## (Port of combat.js hurtPlayer.)
func hurt_player(n: Vector2, damage: float = 1.0) -> void:
	if player.hurt > 0.0 or player.dead:
		return
	player.hurt = 1.0
	player.move_and_collide(n * 26.0)  # (stops at terrain, never into it)
	add_shake(9.0)
	fx.ink(player.position, n, Color("#35e0c0"), 10, 1.2)
	if not player.take_damage(maxi(1, roundi(damage))) and not player.dead and not Tune.god:
		Events.player_hurt.emit()


func nearest_enemy(p: Vector2, max_d: float = INF) -> Enemy:
	var best: Enemy = null
	for e: Enemy in enemies:
		if not e.alive() or e is Breakable:
			continue
		var d: float = p.distance_to(e.position) - e.def.radius
		if d < max_d:
			max_d = d
			best = e
	return best


## The nearest enemy, or with none in reach the nearest breakable thing. Not one of `but`.
func nearest_target(p: Vector2, max_d: float = INF, but: Array[Enemy] = []) -> Enemy:
	var best: Enemy = null
	var best_d: float = max_d
	for e: Enemy in enemies:
		if not e.alive() or but.has(e):
			continue
		var d: float = p.distance_to(e.position) - e.def.radius
		if d >= max_d:
			continue
		var better: bool = d < best_d
		if best != null and (best is Breakable) != (e is Breakable):
			better = best is Breakable
		if better:
			best_d = d
			best = e
	return best
