@tool
class_name Enemy
extends Node2D
## One enemy, driven by its EnemyDef's brain (port of enemies/enemies.js + motions.js).
## Home is where it's placed; it respawns there.

@export var def: EnemyDef:
	set(v):
		def = v
		queue_redraw()

var hp: float = 0.0
var vel: Vector2 = Vector2.ZERO
var flash: float = 0.0
var wobble: float = 0.0
## Seconds until it comes back; > 0 while dead.
var dead: float = 0.0
var home: Vector2
var _t: float = 0.0  ## its own clock (hover path, wing flaps), starts random


func _ready() -> void:
	home = position
	if Engine.is_editor_hint() or def == null:
		return
	_spawn()
	if Combat.current != null:
		Combat.current.enemies.append(self)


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
		var moving: bool = vel.length() > s.moving_above
		var dmg: float = s.dps * statuses[id].stacks * 0.25 * (s.moving_multiplier if moving else 1.0)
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
			if o == self or not o.alive():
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


func die() -> void:
	var combat: Combat = Combat.current
	for id: StringName in statuses:  # inked: leaves a blob behind
		var s: StatusDef = StatusDef.find(id)
		if has_status(id) and s.leaves_reach > 0.0 and combat != null:
			combat.zones.add({ "kind": &"ink", "at": position, "reach": s.leaves_reach + def.radius, "life": s.leaves_life })
	statuses.clear()
	dead = def.respawn if def.respawn > 0.0 else INF
	visible = false


func _spawn() -> void:
	hp = def.hp
	position = home
	vel = Vector2.ZERO
	flash = 0.0
	wobble = 0.0
	dead = 0.0
	_t = randf() * 10.0
	visible = true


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
	_t += delta
	flash = maxf(0.0, flash - delta)
	wobble *= exp(-delta * 14.0)
	match def.brain:
		EnemyDef.Brain.HOVER:
			_hover(delta)
		EnemyDef.Brain.SWARM:
			_swarm(delta)
	if def.mass > 0.0:
		vel *= exp(-delta * 3.0)
		position += vel * delta
		var room: Room = Room.current(self)
		if room != null:
			position = room.solids.push_out(position, def.radius)
	queue_redraw()


## Drift round home on a looping path (a figure-eight when y's rate is twice x's).
func _hover(delta: float) -> void:
	var target: Vector2 = home + Vector2(sin(_t * def.hover_rate.x) * def.hover_size.x,
		sin(_t * def.hover_rate.y) * def.hover_size.y)
	vel += (target - position) * def.hover_pull * delta


## Seek the player when seen, else go home; buzz about; keep apart from the pack; cap the speed.
func _swarm(delta: float) -> void:
	var combat: Combat = Combat.current
	var to: Vector2 = combat.player.position - position
	var d: float = maxf(to.length(), 0.001)
	var confused_now: bool = confused()
	if d < def.sight and not confused_now:
		vel += to / d * def.speed * def.seek_push * delta
	else:
		var h: Vector2 = home - position
		if h.length() > 20.0:
			vel += h.normalized() * def.speed * 2.0 * delta
	vel += Vector2(randf() - 0.5, randf() - 0.5) * def.jitter * delta
	for o: Enemy in combat.enemies:
		if o == self or o.def != def or not o.alive():
			continue
		var away: Vector2 = position - o.position
		var od: float = away.length()
		if od > 0.0 and od < def.apart:
			vel += away / od * def.apart_push * delta
	var top: float = def.speed * def.speed_max
	if vel.length() > top:
		vel = vel.normalized() * top
	if def.touch_damage > 0.0 and not confused_now:
		_touch_player(combat, to, d)


## Hurts the player on contact and bounces off.
func _touch_player(combat: Combat, to: Vector2, d: float) -> void:
	var pr: float = (combat.player.get_node("Shape").shape as CircleShape2D).radius
	if d > def.radius + pr + 2.0:
		return
	combat.hurt_player(to / d, def.touch_damage)
	vel = -to / d * (def.speed if def.speed > 0.0 else 200.0) * 1.6


func _draw() -> void:
	if def == null:
		return
	var r: float = def.radius
	var col: Color = Color.WHITE if flash > 0.0 else _tinted(def.color)
	var ink: Color = Color("#0b0a12")
	var t: float = Combat.current.t if Combat.current != null else 0.0
	draw_set_transform(Vector2(sin(t * 60.0) * wobble, 0.0))
	match def.brain:
		EnemyDef.Brain.STILL:  # dummy: an egg with target rings
			draw_set_transform(Vector2(sin(t * 60.0) * wobble, 0.0), 0.0, Vector2(0.8, 1.25))
			draw_circle(Vector2.ZERO, r, col)
			draw_circle(Vector2.ZERO, r, ink, false, 2.0)
			draw_set_transform(Vector2(sin(t * 60.0) * wobble, 0.0))
			var ring: Color = Color("#ff3f7f") if flash > 0.0 else ink
			draw_circle(Vector2.ZERO, r * 0.55, ring, false, 2.0)
			draw_circle(Vector2.ZERO, r * 0.25, ring, false, 2.0)
		EnemyDef.Brain.HOVER:  # drifter: a diamond
			var pts: PackedVector2Array = [Vector2(0, -r), Vector2(r * 0.8, 0), Vector2(0, r), Vector2(-r * 0.8, 0)]
			draw_colored_polygon(pts, col)
			pts.append(pts[0])
			draw_polyline(pts, ink, 2.0)
		EnemyDef.Brain.SWARM:  # swarmer: a dot with buzzing wings
			draw_circle(Vector2.ZERO, r, col)
			draw_circle(Vector2.ZERO, r, ink, false, 2.0)
			var f: float = sin(t * 80.0 + _t) * 3.0
			var wing: Color = Color(1, 1, 1, 0.6)
			draw_set_transform(Vector2(-2, -r - f * 0.3), 0.4, Vector2(1.0, 0.5))
			draw_circle(Vector2.ZERO, 3.0, wing)
			draw_set_transform(Vector2(2, -r + f * 0.3), -0.4, Vector2(1.0, 0.5))
			draw_circle(Vector2.ZERO, 3.0, wing)
	draw_set_transform(Vector2.ZERO)
	_draw_statuses(t)
	if hp < def.hp:  # health bar once it's been hurt
		var w: float = maxf(24.0, r * 2.0)
		draw_rect(Rect2(-w / 2.0, -r - 14.0, w, 4.5), Color(0.043, 0.04, 0.07, 0.8))
		draw_rect(Rect2(-w / 2.0, -r - 14.0, w * maxf(0.0, hp) / def.hp, 4.5), def.color)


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
	if has_status(&"burn"):  # flickering flames
		for i: int in 4:
			var fx: float = (i - 1.5) * r * 0.45
			var h: float = r * (0.5 + 0.4 * absf(sin(t * 17.0 + i * 1.9)))
			draw_colored_polygon([Vector2(fx - 3, -r * 0.4), Vector2(fx, -r * 0.4 - h), Vector2(fx + 3, -r * 0.4)],
				Color("#ffcf6a") if i % 2 == 1 else Color("#f0603c"))
	if has_status(&"weak"):  # a purple down-chevron over its head
		var y: float = -r - 22.0
		draw_polyline([Vector2(-5, y - 3), Vector2(0, y + 2), Vector2(5, y - 3)], Color("#c38bff"), 2.5)
	if has_status(&"confuse"):  # little stars circling its head
		for i: int in 3:
			var a: float = t * 5.0 + i * TAU / 3.0
			draw_circle(Vector2(cos(a) * r * 0.9, -r - 6.0 + sin(a) * 3.0), 2.2, Color("#ffe36a"))
