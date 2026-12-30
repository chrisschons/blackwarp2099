@tool
class_name Enemy
extends Node2D
## One enemy, driven by its EnemyDef's brain (port of enemies/enemies.js + motions.js).
## Home is where it's placed; it respawns there. One that doesn't respawn (the midboss's
## summons, a wave's) is freed when it dies. One placed with `once` stays dead: its room remembers
## it (Progress.cleared, by node name) and it isn't there next time.

@export var def: EnemyDef:
	set(v):
		def = v
		queue_redraw()
## Stays dead once killed (remembered per room, and saved).
@export var once: bool = false

var hp: float = 0.0
## Its full health: the def's × `health` × the dungeon's (deeper dungeons are tougher).
var max_hp: float = 1.0
## Its own share of the def's health (a dungeon's boss).
var health: float = 1.0
var vel: Vector2 = Vector2.ZERO
var flash: float = 0.0
## Which of its parts the last hit was on (-1: its head), if a shot made it: a long body can flash there only.
var flash_part: int = FLASH_ALL
const FLASH_ALL: int = -2
var wobble: float = 0.0
## Seconds until it comes back; > 0 while dead.
var dead: float = 0.0
var _room: Area
var _wet: float = 0.0  ## how far under water it is (0..1)
var home: Vector2
## Its own clock (hover path, wing flaps); starts random.
var clock: float = 0.0
## The brain's own memory.
var state: Dictionary = {}
## A warning building up before it acts, 0 to 1 (drawn as a flash).
var tell: float = 0.0
## Which way it's aiming (darter, turret).
var aim: Vector2 = Vector2.RIGHT
## Its shot timer (brains that shoot).
var fire: float = 0.0
## Comes back home after dying (off: freed when it dies). The midboss's summons and a wave's don't.
var respawns: bool = true
## Drops ink, scrap and relics when killed (the midboss's summons don't).
var drops: bool = true
## Hunts the player (a wave's): its home follows the player, staying within HUNT_LEASH, so brains
## that "go home" when they can't see you come for you instead.
var hunts: bool = false
## A wave's elite (its kill sounds bigger).
var elite: bool = false
## Extra body points that can be hit, and their radius (the crawler's parts).
var parts: PackedVector2Array = []
var part_radius: PackedFloat32Array = []
## Its rig, if its def has one (drawn instead of its look).
var rig: Rig
## Its eye, if its def has one (plans/eyeballs.md EY3; drawn instead of its look, no rig).
var eye: Eye
var _was_flash: float = 0.0
var _aura: Dictionary = {}
var _was_tell: float = 0.0

## A hunter's home stays this close to the player (under every brain's sight), moving at HUNT_SPEED.
const HUNT_LEASH: float = 360.0
const HUNT_SPEED: float = 260.0

## Seconds left of a Warden's shield on it: hits (but a Beast attack's) do WARD_TAKES of their damage.
var ward: float = 0.0
const WARD_TAKES: float = 0.2
const WARD_COLOR: Color = Color("#7fe3ff")
## Moving further than this in one tick (4800 px/s) is a jump: it isn't smoothed, or it would be drawn
## for a frame somewhere between the two places.
const JUMP: float = 40.0
## Enemies this far outside the view aren't redrawn.
const OFF_VIEW: float = 160.0
static var _view: Rect2
static var _view_step: int = -1


func _ready() -> void:
	home = position
	if Engine.is_editor_hint() or def == null:
		return
	if once and cleared(self):
		queue_free()
		return
	if Area.peaceful(self):  # nothing spawns in a peaceful room
		queue_free()
		return
	_spawn()
	z_index = def.layer
	if def.rig != null and def.eye == null:
		rig = def.rig.instantiate()
		rig.rig_color = def.color
		add_child(rig)
	if Combat.current != null:
		Combat.current.enemies.append(self)
	_wear_aura.call_deferred()
	add_child(Occludable.make(Occludable.Kind.ENEMY))


func _exit_tree() -> void:
	if Combat.current != null:
		Combat.current.enemies.erase(self)


## Statuses on it: id → { t, stacks } (port of effects/status.js).
var statuses: Dictionary = {}
var _status_tick: float = 0.0
var _ice_guard: float = 0.0
var _shock_cool: float = 0.0


## Put a status on it: refreshes the time, or adds a stack (up to its max). Ice can't refreeze while
## frozen or just after thawing.
func add_status(id: StringName) -> void:
	var s: StatusDef = StatusDef.find(id)
	if s == null or not alive():
		return
	if s.freezes and (_ice_guard > 0.0 or has_status(id)):
		return
	var stacks: int = statuses[id].stacks if has_status(id) else 0
	statuses[id] = { "t": s.time, "stacks": mini(s.max_stacks, stacks + 1) }


func has_status(id: StringName) -> bool:
	return statuses.has(id) and statuses[id].t > 0.0


## Damage it takes is multiplied by this (weakened: more).
func damage_taken() -> float:
	var k: float = 1.0
	for id: StringName in statuses:
		if has_status(id):
			k *= StatusDef.find(id).takes
	return k


## Its time runs at this rate: 0 frozen, less while inked.
func time_scale() -> float:
	var k: float = 1.0
	for id: StringName in statuses:
		if has_status(id):
			var s: StatusDef = StatusDef.find(id)
			if s.freezes:
				return 0.0
			k *= s.slow
	return k


## Frozen solid (a status that freezes is on it).
func frozen() -> bool:
	for id: StringName in statuses:
		if has_status(id) and StatusDef.find(id).freezes:
			return true
	return false


func confused() -> bool:
	for id: StringName in statuses:
		if has_status(id) and StatusDef.find(id).confuses:
			return true
	return false


## Statuses tick in real time (so ice doesn't slow its own thaw). Damage over time lands four times
## a second, as status damage (it can't set off relics); burn catches on anything close.
func _tick_statuses(delta: float, combat: Combat) -> void:
	_ice_guard = maxf(0.0, _ice_guard - delta)
	_shock_cool = maxf(0.0, _shock_cool - delta)
	if statuses.is_empty():
		_status_tick -= delta
		if _status_tick <= 0.0:
			_status_tick = 0.25
		return
	for id: StringName in statuses.keys():
		var st: Dictionary = statuses[id]
		var was: bool = st.t > 0.0
		st.t -= delta
		if was and st.t <= 0.0 and StatusDef.find(id).freezes:
			_ice_guard = StatusDef.find(id).freeze_guard  # thawed
		if st.t <= 0.0:
			statuses.erase(id)
	_status_tick -= delta
	if _status_tick > 0.0:
		return
	_status_tick = 0.25
	for id: StringName in statuses.keys():
		var s: StatusDef = StatusDef.find(id)
		if s.dps <= 0.0 or not alive():
			continue
		var dmg: float = s.tick_damage(statuses[id].stacks, vel.length())
		combat.damage_enemy(self, dmg, Vector2.ZERO, 0.0, 0.0, 0.0, true, null, true)
		if s.spread_within > 0.0:
			for o: Enemy in combat.enemies:
				if o != self and o.alive() and not o.has_status(id) \
						and o.position.distance_to(position) < s.spread_within + o.def.radius + def.radius:
					o.add_status(id)


## Shocked: a hit on it arcs on to one enemy nearby. (combat.js shockArc.)
func arc_hit(dmg: float, combat: Combat) -> void:
	if _shock_cool > 0.0:
		return
	for id: StringName in statuses:
		var s: StatusDef = StatusDef.find(id)
		if not has_status(id) or s.arc_reach <= 0.0:
			continue
		_shock_cool = s.arc_cooldown
		var best: Enemy = null
		var bd: float = s.arc_reach
		for o: Enemy in combat.enemies:
			if o == self or not o.alive() or o is Breakable:
				continue
			var d: float = o.position.distance_to(position) - o.def.radius
			if d < bd:
				bd = d
				best = o
		if best != null:
			combat.zones.add({ "kind": &"bolt", "pts": PackedVector2Array([position, best.position]), "life": 0.15,
				"color": s.color, "seed": randf() * 100.0 })
			combat.damage_enemy(best, maxf(0.5, dmg * s.arc_share), Vector2.ZERO, 40.0, 0.0, 0.0, true, null, true)
		return


func alive() -> bool:
	return dead <= 0.0


## An enemy in its own right: not a thing to break, a hazard's tentacle or a piece of another enemy.
func is_foe() -> bool:
	return true


func die() -> void:
	var combat: Combat = Combat.current
	if eye != null:  # the eye plays its death apart from us (EyeDeath); a new one comes on respawn
		var holder: Node = Area.current(self)
		EyeDeath.start(eye, holder if holder != null else get_parent())
		eye = null
	for id: StringName in statuses:  # inked: leaves a blob behind
		var s: StatusDef = StatusDef.find(id)
		if has_status(id) and s.leaves_reach > 0.0 and combat != null:
			combat.zones.add({ "kind": &"ink", "at": position, "reach": s.leaves_reach + def.radius, "life": s.leaves_life })
	statuses.clear()
	dead = INF  # (dead from now, not from when it's freed: more hits this frame mustn't kill it again)
	if def.brain != null and combat != null:
		def.brain.died(self, combat)
	if not respawns:
		queue_free()
		return
	if once:  # stays dead: remembered, and gone
		_remember()
		queue_free()
		return
	dead = def.respawn if def.respawn > 0.0 else INF
	visible = false


## A boss whose bar the HUD shows now: alive, and you're within its sight (or it's hurt and you're
## within twice that).
func shows_boss_bar(player_pos: Vector2) -> bool:
	if def == null or not def.boss_bar or not alive():
		return false
	var sight: float = def.brain.sight if def.brain != null and def.brain.sight > 0.0 else 900.0
	var d: float = player_pos.distance_to(global_position)
	return d <= sight or (hp < max_hp and d <= sight * 2.0)


## Where its boss bar gets notches (hp fractions): a boss eye's retina thresholds.
func boss_notches() -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	if def == null or def.eye == null:
		return out
	var n: int = Eye.specs_of(def.eye).size()
	for i: int in n - 1:
		out.append(def.eye.thresholds[i] if i < def.eye.thresholds.size() else float(n - 1 - i) / n)
	return out


## Gives it an Eye from its def (fed by us each step), drawn at its radius: the eye def's radius
## only sets its proportions, the enemy's `radius` sets its size.
func make_eye() -> void:
	eye = Eye.new()
	eye.def = def.eye
	eye.fed = true
	eye.scale = Vector2.ONE * def.radius / maxf(def.eye.radius, 1.0)
	add_child(eye)


## Its silhouette for effects that emit from it (HostOutline): its body circle (a rig's sprites are
## traced instead).
func outline() -> Array[PackedVector2Array]:
	return [HostOutline.circle(def.radius if def != null else 10.0)]


## Plays its def's aura on it (Fx stops it when it dies; _spawn plays it again).
func _wear_aura() -> void:
	var combat: Combat = Combat.current
	if def == null or def.aura == null or combat == null or combat.fx == null or not alive() or not is_inside_tree():
		return
	if not _aura.is_empty() and not _aura.get("stopped", true):
		return
	_aura = combat.fx.play(def.aura, { "host": self, "color": def.color })


## Was this `once` enemy killed before (in its room, by its node name)?
static func cleared(e: Enemy) -> bool:
	var room: Area = Area.current(e)
	return room != null and (Progress.cleared.get(String(room.id), []) as Array).has(String(e.name))


func _remember() -> void:
	var room: Area = Area.current(self)
	if room == null:
		return
	var list: Array[String] = []
	list.assign(Progress.cleared.get(String(room.id), []))
	if not list.has(String(name)):
		list.append(String(name))
	Progress.cleared[String(room.id)] = list


func _spawn() -> void:
	max_hp = def.hp * health * DungeonRun.enemy_health()
	hp = max_hp
	position = home
	if is_inside_tree():
		reset_physics_interpolation()
	vel = Vector2.ZERO
	flash = 0.0
	wobble = 0.0
	dead = 0.0
	clock = randf() * 10.0
	state = {}
	tell = 0.0
	parts = []
	part_radius = []
	fire = float(def.brain.get("every")) if def.brain != null and def.brain.get("every") != null else 0.0
	visible = true
	if def.eye != null and eye == null:
		make_eye()
	if is_inside_tree() and not _aura.is_empty():  # (came back: wears it again)
		_wear_aura.call_deferred()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or Combat.frozen() or def == null:
		return
	if dead > 0.0:
		dead -= delta
		if dead <= 0.0:
			_spawn()
		return
	_tick_statuses(delta, Combat.current)
	if not alive():
		return  # a status finished it
	delta *= time_scale()  # frozen solid, or slowed by ink
	clock += delta
	flash = maxf(0.0, flash - delta)
	wobble *= exp(-delta * 14.0)
	var combat: Combat = Combat.current
	if tell > 0.0 and _was_tell <= 0.0:  # a tell starts (a turret, crawler or darter winding up)
		Sfx.play(&"enemy_tell", position)
	_was_tell = tell
	if rig != null:  # the rig: looks at the player, flashes on a new hit, blinks on its tell
		rig.target = combat.player.position
		rig.has_target = true
		rig.tell = tell
		rig.heading = vel
		if flash > _was_flash + 0.0001:
			rig.hit()
		_was_flash = flash
	if eye != null:  # the eye: looks at the player, pupil snaps on a new hit, opens on its tell
		eye.target = combat.player.global_position
		eye.has_target = true
		eye.tell = tell
		if flash > _was_flash + 0.0001:
			eye.hit()
		_was_flash = flash
		var n: int = Eye.specs_of(def.eye).size()
		if n > 1:  # a boss eye: retinas go at its thresholds (the last goes with the death)
			eye.set_left(maxi(1, Eye.irises_left(hp / max_hp, n, def.eye.thresholds)))
	var brain: EnemyBrain = def.brain
	var before: Vector2 = position
	if hunts:
		home = home.move_toward(hunt_home(home, combat.player.position, HUNT_LEASH), HUNT_SPEED * delta)
		if brain == null:  # nothing to steer it (the heavy dummy): it glides in itself
			position = position.move_toward(home, HUNT_SPEED * delta)
	if brain != null:
		brain.think(self, combat, delta)
	if def.touch_damage > 0.0 and alive() and not confused():
		_contact(combat)
	if def.mass > 0.0 and (brain == null or not brain.moves_itself()):
		vel *= exp(-delta * 3.0)
		position += vel * delta
		var room: Area = Area.current(self)
		if room != null:
			position = room.solids.push_out(position, def.radius)
	_in_water(before)
	if jumped(before, position):
		reset_physics_interpolation()
	ward = maxf(0.0, ward - delta)
	if _in_view():
		Redraw.once(self)


## A shot hit it at p: the flash is on the part nearest there.
func flash_at(p: Vector2) -> void:
	flash_part = -1
	var best: float = p.distance_to(position) - (def.radius if def != null else 0.0)
	for i: int in parts.size():
		var d: float = p.distance_to(parts[i]) - part_radius[i]
		if d < best:
			best = d
			flash_part = i


static func jumped(from: Vector2, to: Vector2) -> bool:
	return from.distance_squared_to(to) > JUMP * JUMP


## Water (plans/complete/water.md SW3): non-swimmers move only `Tune.water_drag` as far under the surface
## (just the moving: shots and timers keep their pace), and are tinted toward the water.
func _in_water(before: Vector2) -> void:
	if _room == null:
		_room = Area.current(self)
	var wet: float = Water.submerged_in(_room, position, Tune.water_blend)
	if wet > 0.0 and not def.swims:
		position = before + (position - before) * lerpf(1.0, Tune.water_drag, wet)
	if wet != _wet:
		_wet = wet
		var w: Water = _room.water_at(position.x) if wet > 0.0 else null
		modulate = Color.WHITE.lerp(w.under_tint, wet) if w != null else Color.WHITE


## Where a hunter's home wants to be: unchanged within `leash` of the player, else pulled in to
## `leash` from the player on the same side.
static func hunt_home(at: Vector2, player: Vector2, leash: float) -> Vector2:
	return player + (at - player).limit_length(leash)


## Hurts the player on contact and bounces off: a touch (its body against the player's), or a bite
## (from its centre with a little extra reach). (enemies.js touchPlayer / contact bite.)
func _contact(combat: Combat) -> void:
	var p: Player = combat.player
	var to: Vector2 = p.position - position
	var d: float = maxf(to.length(), 0.001)
	var reach: float = def.radius + p.radius() + (def.bite_reach if def.bite else 2.0)
	if not touches(p.position, p.radius() + (def.bite_reach if def.bite else 2.0)) and d > reach:
		return
	if p.hurt > 0.0 or p.dead:
		return
	combat.hurt_player(to / d, def.touch_damage)
	var sp: float = def.brain.speed if def.brain != null and def.brain.speed > 0.0 else 200.0
	vel = -to / d * sp * def.bounce
	if def.brain != null:
		def.brain.touched(self)


## Its body or whichever part is nearest p: (x, y, radius).
func nearest_part(p: Vector2) -> Vector3:
	var best: Vector3 = Vector3(position.x, position.y, def.radius)
	var best_d: float = p.distance_to(position) - def.radius
	for i: int in parts.size():
		var d: float = p.distance_to(parts[i]) - part_radius[i]
		if d < best_d:
			best_d = d
			best = Vector3(parts[i].x, parts[i].y, part_radius[i])
	return best


## Is any of it on screen (or nearly)? Off screen it isn't redrawn.
func _in_view() -> bool:
	if _view_step != Engine.get_physics_frames():
		_view_step = Engine.get_physics_frames()
		var vp: Viewport = get_viewport()
		_view = (vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()).grow(OFF_VIEW)
	return _view.grow(def.radius + (def.brain.draw_reach() if def.brain != null else 0.0)).has_point(global_position)


## Does a circle at p (radius r) touch it, or any of its parts?
func touches(p: Vector2, r: float) -> bool:
	if p.distance_to(position) <= r + def.radius:
		return true
	for i: int in parts.size():
		if p.distance_to(parts[i]) <= r + part_radius[i]:
			return true
	return false


## Fire an enemy shot: from its centre (+ `from`), at this velocity. It hurts the player.
func shoot(shot: ProjectileDef, vel_: Vector2, from: Vector2 = Vector2.ZERO) -> void:
	if shot != null and Combat.current != null:
		Combat.current.bullets.add(shot, position + from, vel_, null, null, true)
		Sfx.play(&"enemy_shot", position)


func _draw() -> void:
	if def == null:
		return
	var r: float = def.radius
	var col: Color = Color.WHITE if flash > 0.0 else _tinted(def.color)
	var ink: Color = Color("#0b0a12")
	var t: float = Combat.current.t if Combat.current != null else 0.0
	draw_set_transform(Vector2(sin(t * 60.0) * wobble, 0.0))
	if rig == null and eye == null and (def.brain == null or not def.brain.draw(self, col, ink, t)):
		EnemyLooks.draw(self, col, ink, t)
	draw_set_transform(Vector2.ZERO)
	if ward > 0.0:
		draw_arc(Vector2.ZERO, r * 1.45 + 4.0, 0.0, TAU, 28, Color(WARD_COLOR, minf(1.0, ward * 3.0) * 0.8), 2.5)
	draw_set_transform(Vector2.ZERO)
	_draw_statuses(t)
	if hp < max_hp and not def.boss_bar:  # health bar once it's been hurt (a boss's is the HUD's)
		var w: float = maxf(24.0, r * 2.0)
		draw_rect(Rect2(-w / 2.0, -r - 14.0, w, 4.5), Color(0.043, 0.04, 0.07, 0.8))
		draw_rect(Rect2(-w / 2.0, -r - 14.0, w * maxf(0.0, hp) / max_hp, 4.5), def.color)


## Its colour, tinted by its statuses.
func _tinted(c: Color) -> Color:
	for id: StringName in statuses:
		var s: StatusDef = StatusDef.find(id)
		if has_status(id) and s.tint > 0.0:
			c = c.lerp(s.color, s.tint * 0.6)
	return c


## Little markers for each status (port of effects/status.js drawStatus).
func _draw_statuses(t: float) -> void:
	var r: float = def.radius
	if has_status(&"ink"):  # black spatters stuck on it, dripping
		var seed: float = statuses[&"ink"].get("seed", 0.0)
		if seed == 0.0:
			seed = randf() * 100.0
			statuses[&"ink"].seed = seed
		for i: int in 5:
			var a: float = seed + i * 2.4
			draw_circle(Vector2.from_angle(a) * r * (0.3 + fmod(seed * (i + 1), 1.0) * 0.5), 2.5 + i % 3, Fx.INK)
		var drip: float = fmod(t * 0.7, 1.0)
		draw_circle(Vector2(sin(seed) * r * 0.5, r + drip * 14.0), 2.0, Color(Fx.INK, 1.0 - drip))
	if has_status(&"ice"):  # frozen in a block of ice
		var w: float = r * 1.3
		var block: PackedVector2Array = [Vector2(-w, -w * 0.8), Vector2(w * 0.8, -w), Vector2(w, w * 0.7), Vector2(-w * 0.7, w)]
		draw_colored_polygon(block, Color(0.67, 0.88, 1.0, 0.45))
		block.append(block[0])
		draw_polyline(block, Color(0.86, 0.96, 1.0, 0.95), 2.0)
		draw_line(Vector2(-w * 0.5, -w * 0.5), Vector2(-w * 0.1, -w * 0.6), Color(0.86, 0.96, 1.0, 0.95), 2.0)
	if has_status(&"shock"):  # crackling
		for i: int in 2:
			var a: float = t * 13.0 + i * 3.1
			var p0: Vector2 = Vector2.from_angle(a) * r
			draw_polyline([p0, p0 + Vector2.from_angle(a + 1.0) * 6.0, p0 + Vector2.from_angle(a) * 9.0], Color("#fff27a"), 1.5)
	if has_status(&"poison"):  # green bubbles rising, more with more stacks
		var n: int = statuses[&"poison"].stacks
		for i: int in n:
			var k: float = fmod(t * 0.8 + float(i) / n, 1.0)
			draw_circle(Vector2(sin(i * 2.3 + t * 3.0) * r * 0.6, -r * k * 1.6), 2.5, Color("#8ef05a", 1.0 - k))
	if has_status(&"bleed"):  # red drops falling, more with more stacks
		var n: int = statuses[&"bleed"].stacks
		for i: int in n:
			var k: float = fmod(t * 1.2 + float(i) / n, 1.0)
			draw_circle(Vector2(sin(i * 1.7) * r * 0.5, r * 0.4 + k * 12.0), 2.0, Color("#d42a4a", 1.0 - k))
	for id: StringName in statuses:  # flickering flames (burn, green burn), in the status's colours
		var fs: StatusDef = StatusDef.find(id)
		if fs == null or not fs.flames or not has_status(id):
			continue
		for i: int in 4:
			var fx: float = (i - 1.5) * r * 0.45
			var h: float = r * (0.5 + 0.4 * absf(sin(t * 17.0 + i * 1.9)))
			draw_colored_polygon([Vector2(fx - 3, -r * 0.4), Vector2(fx, -r * 0.4 - h), Vector2(fx + 3, -r * 0.4)],
				fs.flame_tip if i % 2 == 1 else fs.color)
	if has_status(&"weak"):  # a purple down-chevron over its head
		var y: float = -r - 22.0
		draw_polyline([Vector2(-5, y - 3), Vector2(0, y + 2), Vector2(5, y - 3)], Color("#c38bff"), 2.5)
	if has_status(&"confuse"):  # little stars circling its head
		for i: int in 3:
			var a: float = t * 5.0 + i * TAU / 3.0
			draw_circle(Vector2(cos(a) * r * 0.9, -r - 6.0 + sin(a) * 3.0), 2.2, Color("#ffe36a"))
