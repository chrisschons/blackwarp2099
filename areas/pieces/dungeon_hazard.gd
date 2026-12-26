class_name DungeonHazard
extends Node2D
## A hazard set in the terrain (HazardDef; plans/dungeons.md, "Hazards"). Its up (−Y) is the way it
## fires. DungeonRoom puts them at a room's HAZARD spots. Whatever the kind, the same warning: the
## space it will fill lights up in WARNING, brighter and faster until it goes off.

const WARNING: Color = Color("#ff5a3d")
const FLAME: PackedScene = preload("res://areas/pieces/flame/stylized_flame.tscn")
## Its space is measured in this many strips side by side, each as long as the terrain lets it be: a
## pillar shelters you.
const STRIPS: int = 9
const TICK: float = 0.25
## Doesn't draw or play sounds further out of view than this.
const FAR: float = 200.0
const SPIKE_WAIT: float = 0.65
const SPIKE_FALL: float = 1900.0

var def: HazardDef
## Where it starts in its cycle, so they don't all go off together.
var offset: float = 0.0

var _t: float = 0.0
var _phase: HazardDef.Phase = HazardDef.Phase.IDLE
var _k: float = 0.0
var _strips: PackedFloat32Array = []
var _tick: float = 0.0
var _flame: Node2D
var _seen: bool = false
## The spike: 0 hanging, 1 shaking, 2 falling, 3 gone (growing back).
var _spike: int = 0
var _spike_t: float = 0.0
var _spike_y: float = 0.0


func _ready() -> void:
	z_index = -1  # (behind the terrain: its nozzle is set in it)
	_t = offset
	var solids: Solids = _solids()
	_strips = strips_for(def, solids, global_position, global_rotation)
	if def.kind == HazardDef.Kind.FLAME:
		_flame = FLAME.instantiate()
		_flame.set(&"flame_size", Vector2(def.width * 1.7, 100.0))
		_flame.set(&"speed", 1.6)
		_flame.visible = false
		add_child(_flame)
	elif def.kind == HazardDef.Kind.TENTACLES:
		_grow_arms.call_deferred()


func _solids() -> Solids:
	var room: Area = Area.current(self)
	return room.solids if room != null else null


## How far each strip of its space reaches before terrain stops it.
static func strips_for(d: HazardDef, solids: Solids, at: Vector2, turn: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = []
	var up: Vector2 = Vector2.UP.rotated(turn)
	for i: int in STRIPS:
		var x: float = ((i + 0.5) / STRIPS - 0.5) * d.width
		var from: Vector2 = at + Vector2(x, -22.0).rotated(turn)
		var skip: float = 0.0
		while solids != null and skip < 60.0 and solids.has_point_fast(from + up * skip):
			skip += 6.0  # (uneven ground: starts at its surface)
		out.append(skip + FoeKit.beam_length(solids, from + up * skip, up, d.length) + 22.0)
	return out


## Would it do anything here: terrain of the right kind, with room in front of it?
static func fits(d: HazardDef, solids: Solids, at: Vector2, turn: float) -> bool:
	if not d.takes(Vector2.UP.rotated(turn)):
		return false
	var room: float = FoeKit.beam_length(solids, at + Vector2(0, -24).rotated(turn), Vector2.UP.rotated(turn), maxf(d.length, d.length_min) + 40.0)
	if d.kind == HazardDef.Kind.ARC:  # it needs an end to reach, too
		return room >= d.length_min and room < d.length
	return room >= d.length_min


## Is a point (its own space) in the space it fills?
func covers(p: Vector2, slack: float = 0.0) -> bool:
	if absf(p.x) > def.width * 0.5 + slack or p.y > slack:
		return false
	var i: int = clampi(floori((p.x / def.width + 0.5) * STRIPS), 0, STRIPS - 1)
	return -p.y < _strips[i] + slack


func _physics_process(delta: float) -> void:
	var combat: Combat = Combat.current
	if combat == null or Combat.frozen():
		return
	_t += delta
	_tick -= delta
	var view: Rect2 = get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()
	_seen = view.grow(FAR).intersects(global_transform * Rect2(-def.width * 0.5 - 60.0, -def.length, def.width + 120.0, def.length + 40.0))
	if def.kind == HazardDef.Kind.SPIKE:
		_step_spike(combat, delta)
	elif def.kind != HazardDef.Kind.TENTACLES:
		var now: Dictionary = def.phase_at(_t)
		if now.phase != _phase:
			_phase = now.phase
			_changed(combat)
		_k = now.k
		if _phase == HazardDef.Phase.ACTIVE:
			_burn(combat, delta)
		_effects(combat, delta)
	if _seen:
		queue_redraw()


func _changed(combat: Combat) -> void:
	if not _seen:
		return
	match _phase:
		HazardDef.Phase.WARN:
			Sfx.play(&"enemy_tell", global_position, 0.7)
		HazardDef.Phase.ACTIVE:
			Sfx.play(&"heavy_shockwave" if def.kind != HazardDef.Kind.ARC else &"block", global_position)
			combat.add_shake(10.0 if def.kind == HazardDef.Kind.ENGINE else 3.0)


## How much of its length it fills now: it shoots out fast and dies down at the end.
func _out() -> float:
	if _phase != HazardDef.Phase.ACTIVE:
		return 0.0
	return minf(1.0, _k * def.active / 0.18) * minf(1.0, (1.0 - _k) * def.active / 0.25)


func _burn(combat: Combat, delta: float) -> void:
	if _out() < 0.6:
		return
	var up: Vector2 = Vector2.UP.rotated(global_rotation)
	var p: Player = combat.player
	var at: Vector2 = to_local(p.global_position)
	if covers(at, p.radius() * 0.5):
		if def.push > 0.0:
			var along: float = p.velocity.dot(up)
			if along < def.push:
				p.velocity += up * minf(def.push - along, def.push * 6.0 * delta)
		if def.damage > 0.0:
			combat.hurt_player(Vector2(signf(at.x) if at.x != 0.0 else 1.0, 0).rotated(global_rotation), def.damage)
	if _tick > 0.0 or def.enemy_damage <= 0.0:
		return
	_tick = TICK
	for e: Enemy in combat.enemies.duplicate():
		if e.alive() and not e is TentacleTarget and covers(to_local(e.global_position), e.def.radius * 0.5):
			combat.damage_enemy(e, def.enemy_damage, up, 20.0, 0.0, 0.0, true, null, true)


func _effects(combat: Combat, delta: float) -> void:
	if _flame != null:
		var out: float = _out()
		_flame.visible = out > 0.02
		_flame.scale = Vector2(0.6 + 0.4 * out, maxf(0.05, out * _strips[STRIPS / 2] * 1.15 / 100.0))
	if not _seen:
		return
	var up: Vector2 = Vector2.UP.rotated(global_rotation)
	var often: float = 0.0
	if _phase == HazardDef.Phase.WARN:
		often = 6.0 + 14.0 * _k
	elif _phase == HazardDef.Phase.ACTIVE:
		often = 16.0
	if randf() >= often * delta:
		return
	var x: Vector2 = Vector2(randf_range(-0.5, 0.5) * def.width, -10.0).rotated(global_rotation)
	match def.kind:
		HazardDef.Kind.GEYSER:
			combat.fx.play(EffectDef.find(&"splash"), { "at": global_position + x, "dir": up, "power": 0.5 + 0.5 * _k })
			if _phase == HazardDef.Phase.ACTIVE:
				combat.fx.play(EffectDef.find(&"spray"), { "at": global_position + x + up * _strips[STRIPS / 2] * 0.92, "dir": -up, "power": 1.0 })
		HazardDef.Kind.ARC:
			var end: float = _strips[STRIPS / 2] if randf() < 0.5 else 0.0
			combat.fx.sparks(global_position + up * end, def.color, 2, 0.7)
		_:
			combat.fx.sparks(global_position + x + up * randf() * (_strips[STRIPS / 2] * 0.6 if _phase == HazardDef.Phase.ACTIVE else 20.0), def.color, 2, 0.8)


# ---------------- the spike ----------------

func _step_spike(combat: Combat, delta: float) -> void:
	_spike_t += delta
	var at: Vector2 = to_local(combat.player.global_position)
	match _spike:
		0:
			if absf(at.x) < def.width * 0.9 and at.y < 0.0 and -at.y < _strips[STRIPS / 2]:
				_spike = 1
				_spike_t = 0.0
				Sfx.play(&"enemy_tell", global_position, 0.6)
		1:
			if randf() < delta * 12.0:
				combat.fx.play(EffectDef.find(&"debris"), { "at": global_position, "dir": Vector2.DOWN, "power": 0.4, "count": 1 })
			if _spike_t >= SPIKE_WAIT:
				_spike = 2
				_spike_t = 0.0
				_spike_y = 0.0
		2:
			_spike_y = 0.5 * SPIKE_FALL * _spike_t * _spike_t
			var tip: Vector2 = global_position + Vector2(0, _spike_y + _spike_long())
			var root: Vector2 = global_position + Vector2(0, _spike_y)
			FoeKit.hurt_line(combat, root, tip, def.width * 0.3, def.damage)
			if _tick <= 0.0:
				for e: Enemy in combat.enemies.duplicate():
					if e.alive() and not e is TentacleTarget and absf(e.position.x - root.x) < def.width * 0.4 + e.def.radius \
							and e.position.y > root.y - 40.0 and e.position.y < tip.y + e.def.radius:
						combat.damage_enemy(e, def.enemy_damage, Vector2.DOWN, 100.0, 0.0, 0.0, true, null, true)
						_tick = TICK
			if _spike_y + _spike_long() >= _strips[STRIPS / 2]:
				var floor_at: Vector2 = global_position + Vector2(0, _strips[STRIPS / 2])
				combat.fx.play(EffectDef.find(&"debris"), { "at": floor_at - Vector2(0, 8), "dir": Vector2.UP, "power": 1.6, "count": 14 })
				combat.fx.play(EffectDef.find(&"dust-cloud"), { "at": floor_at - Vector2(0, 8), "dir": Vector2.UP })
				combat.add_shake(6.0)
				Sfx.play(&"heavy_shockwave", floor_at)
				_spike = 3
				_spike_t = 0.0
		3:
			if _spike_t >= def.idle:
				_spike = 0


func _spike_long() -> float:
	return def.width * 1.9


# ---------------- the tentacles ----------------

func _grow_arms() -> void:
	for i: int in def.arms:
		var side: float = (i - (def.arms - 1) * 0.5)
		var arm: TentacleArm = TentacleArm.new()
		arm.def = def.tentacle
		arm.seed = 1 + i + int(offset * 100.0)
		arm.position = Vector2(side * def.width / maxf(1.0, def.arms), 14.0)
		arm.rotation = -PI / 2.0 + side * 0.35
		add_child(arm)


# ---------------- drawing ----------------

func _draw() -> void:
	if def == null:
		return
	var warn: float = _k if _phase == HazardDef.Phase.WARN else 0.0
	match def.kind:
		HazardDef.Kind.SPIKE:
			_draw_spike()
			return
		HazardDef.Kind.TENTACLES:
			_draw_nest()
			return
		HazardDef.Kind.ARC:
			_draw_arc(warn)
			return
	if warn > 0.0:
		_draw_warning(warn)
	match def.kind:
		HazardDef.Kind.FLAME:
			_draw_vent(warn)
		HazardDef.Kind.GEYSER:
			_draw_geyser(warn)
		HazardDef.Kind.ENGINE:
			_draw_engine(warn)


## The space it will fill: an outline that follows the terrain, filling up, with bars running out along it.
func _draw_warning(k: float) -> void:
	var beat: float = 0.5 + 0.5 * sin(k * k * 60.0)
	var step: float = def.width / STRIPS
	var x0: float = -def.width * 0.5
	for i: int in STRIPS:
		var long: float = _strips[i]
		draw_rect(Rect2(x0 + i * step, -long, step + 0.5, long), Color(WARNING, 0.07 + 0.1 * k + 0.08 * beat * k))
		var run: float = fposmod(_t * 420.0, 120.0)
		while run < long:  # chevrons
			var y0: float = absf(i - (STRIPS - 1) * 0.5) * step * 0.35
			var y: float = -run + y0
			if y < 0.0:
				draw_line(Vector2(x0 + i * step, y + (step * 0.35 if i < STRIPS / 2 else 0.0)), Vector2(x0 + (i + 1) * step, y + (step * 0.35 if i > STRIPS / 2 else 0.0)), Color(WARNING, 0.35 * k), 4.0)
			run += 120.0
	for s: int in [0, STRIPS - 1]:
		var x: float = x0 if s == 0 else -x0
		draw_dashed_line(Vector2(x, 0), Vector2(x, -_strips[s]), Color(WARNING, 0.4 + 0.6 * k), 3.0, 18.0)


func _draw_vent(warn: float) -> void:
	var w: float = def.width * 0.5
	var hot: float = maxf(warn, 1.0 if _phase == HazardDef.Phase.ACTIVE else 0.0)
	var body: PackedVector2Array = [Vector2(-w * 0.9, 30), Vector2(-w * 0.7, -14), Vector2(w * 0.7, -14), Vector2(w * 0.9, 30)]
	draw_colored_polygon(body, Color("#26242b"))
	body.append(body[0])
	draw_polyline(body, FoeKit.INK, 4.0)
	for i: int in 4:
		var x: float = lerpf(-w * 0.5, w * 0.5, i / 3.0)
		draw_line(Vector2(x, -13), Vector2(x, 4), Color("#55505c").lerp(def.color, hot), 6.0)
	if warn > 0.0:  # a pilot flame
		for i: int in 3:
			var h: float = (18.0 + 34.0 * warn) * (0.7 + 0.3 * sin(_t * 30.0 + i * 2.0))
			var x: float = (i - 1) * w * 0.45
			draw_colored_polygon([Vector2(x - 8, -14), Vector2(x + sin(_t * 17.0 + i) * 4.0, -14 - h), Vector2(x + 8, -14)], def.color)


func _draw_geyser(warn: float) -> void:
	var w: float = def.width * 0.5
	var rim: PackedVector2Array = [Vector2(-w * 1.5, 24), Vector2(-w, -16), Vector2(-w * 0.55, -22), Vector2(w * 0.55, -22), Vector2(w, -16), Vector2(w * 1.5, 24)]
	draw_colored_polygon(rim, Color("#4a4a52"))
	draw_polyline(rim, FoeKit.INK, 4.0)
	draw_line(Vector2(-w * 0.55, -20), Vector2(w * 0.55, -20), def.color.darkened(0.3), 7.0)
	if warn > 0.0:  # it bubbles up
		for i: int in 5:
			var k: float = fposmod(_t * 2.2 + i * 0.37, 1.0)
			draw_arc(Vector2((i - 2) * w * 0.25, -22 - k * 60.0 * warn), 5.0 + 7.0 * k, 0.0, TAU, 14, Color(def.color, 1.0 - k), 3.0)
	var out: float = _out()
	if out <= 0.0:
		return
	var long: float = _strips[STRIPS / 2] * out
	var left: PackedVector2Array = []
	var right: PackedVector2Array = []
	for i: int in 17:
		var k: float = i / 16.0
		var half: float = w * (0.6 + 0.25 * k + 0.12 * sin(k * 22.0 + _t * 26.0) + (0.35 * smoothstep(0.8, 1.0, k)))
		left.append(Vector2(-half, -20.0 - k * (long - 20.0)))
		right.append(Vector2(half * (1.0 + 0.1 * sin(k * 17.0 - _t * 21.0)), -20.0 - k * (long - 20.0)))
	var pts: PackedVector2Array = left.duplicate()
	right.reverse()
	pts.append_array(right)
	draw_colored_polygon(pts, Color(def.color, 0.85))
	right.reverse()
	draw_polyline(left, FoeKit.INK, 4.0)
	draw_polyline(right, FoeKit.INK, 4.0)
	for i: int in 6:  # streaks going up
		var k: float = fposmod(_t * 2.6 + i * 0.29, 1.0)
		var x: float = (i - 2.5) * w * 0.24
		draw_line(Vector2(x, -20.0 - k * long * 0.8), Vector2(x, -20.0 - minf(1.0, k * 0.8 + 0.14) * (long - 20.0)), Color(1, 1, 1, 0.75), 5.0)
	for i: int in 5:  # foam at the top
		draw_circle(Vector2((i - 2) * w * 0.5, -long + 8.0 * sin(_t * 19.0 + i * 1.7)), w * 0.34, Color.WHITE)


func _draw_engine(warn: float) -> void:
	var w: float = def.width * 0.5
	var out: float = _out()
	if out > 0.0:  # the plume, in three layers, each strip as long as the terrain lets it be
		for layer: Array in [[1.0, def.color], [0.72, Color("#ffd447")], [0.4, Color.WHITE]]:
			var share: float = layer[0]
			var c: Color = layer[1]
			var tip: Color = Color(c, 0.3 if share == 1.0 else 0.0)
			var pts: PackedVector2Array = [Vector2(-w * share, -40)]
			var cols: PackedColorArray = [Color(c, 0.95)]
			for i: int in STRIPS * 2 + 1:
				var x: float = (float(i) / (STRIPS * 2) - 0.5) * 2.0 * share
				var strip: float = _strips[clampi(floori((x * 0.5 + 0.5) * STRIPS), 0, STRIPS - 1)]
				var full: float = def.length * out * (0.4 + 0.6 * share) * sqrt(1.0 - pow(x / share, 2.0) * 0.75)
				pts.append(Vector2(x * w, -maxf(60.0, minf(strip, full * (1.0 + 0.04 * sin(_t * 47.0 + i * 1.9))))))
				cols.append(tip)
			pts.append(Vector2(w * share, -40))
			cols.append(Color(c, 0.95))
			draw_polygon(pts, cols)
		for i: int in 5:  # shock diamonds
			var y: float = -140.0 - i * 170.0 - 14.0 * sin(_t * 30.0)
			if -y < _strips[STRIPS / 2] and -y < def.length * out * 0.7:
				draw_colored_polygon([Vector2(0, y - 60), Vector2(w * 0.3, y), Vector2(0, y + 60), Vector2(-w * 0.3, y)], Color(1, 1, 1, 0.55))
	var bell: PackedVector2Array = [Vector2(-w * 0.62, 40), Vector2(-w * 0.66, 0), Vector2(-w * 1.04, -78), Vector2(w * 1.04, -78), Vector2(w * 0.66, 0), Vector2(w * 0.62, 40)]
	draw_colored_polygon(bell, Color("#2c2b33"))
	draw_polyline(bell, FoeKit.INK, 7.0)
	for i: int in 9:  # ribs, heating up
		var x: float = (i / 8.0 - 0.5) * 2.0
		draw_line(Vector2(x * w * 0.62, 0), Vector2(x * w, -74), Color("#4b4955").lerp(def.color, maxf(warn, out)), 5.0)
	draw_line(Vector2(-w * 1.04, -78), Vector2(w * 1.04, -78), Color("#8d98a8").lerp(Color.WHITE, out), 9.0)
	for s: float in [-1.0, 1.0]:  # warning lights
		var on: bool = warn > 0.0 and int(_t * 10.0) % 2 == 0
		draw_circle(Vector2(s * w * 1.12, -84), 13.0, FoeKit.INK)
		draw_circle(Vector2(s * w * 1.12, -84), 9.0, WARNING if on else Color("#55222a"))
	if warn > 0.0:
		draw_circle(Vector2(0, -60), w * 0.5 * warn, Color(def.color, 0.5 * warn))


func _draw_arc(warn: float) -> void:
	var end: Vector2 = Vector2(0, -_strips[STRIPS / 2])
	var start: Vector2 = Vector2(0, -30)
	end.y += 30.0
	if warn > 0.0:
		draw_line(start, end, Color(WARNING, 0.12 + 0.2 * warn), def.width)
		draw_dashed_line(start, end, Color(WARNING, 0.5 + 0.5 * warn), 3.0, 14.0)
	if _phase == HazardDef.Phase.ACTIVE:
		var n: int = maxi(4, int(start.distance_to(end) / 42.0))
		draw_line(start, end, Color(def.color, 0.25), def.width)
		for b: int in 3:
			var line: PackedVector2Array = [start]
			for i: int in range(1, n):
				line.append(start.lerp(end, float(i) / n) + Vector2(randf_range(-0.5, 0.5) * def.width, 0))
			line.append(end)
			draw_polyline(line, FoeKit.INK if b == 0 else def.color, 9.0 if b == 0 else 5.0)
			if b > 0:
				draw_polyline(line, Color.WHITE, 2.0)
	for q: Array in [[start, 1.0], [end, -1.0]]:  # an electrode at each end
		var at: Vector2 = q[0]
		var s: float = q[1]
		var base: PackedVector2Array = [at + Vector2(-26, 44 * s), at + Vector2(-16, 6 * s), at + Vector2(16, 6 * s), at + Vector2(26, 44 * s)]
		draw_colored_polygon(base, Color("#2c2b33"))
		draw_polyline(base, FoeKit.INK, 4.0)
		draw_circle(at, 15.0, FoeKit.INK)
		draw_circle(at, 11.0, def.color.lerp(Color.WHITE, 1.0 if _phase == HazardDef.Phase.ACTIVE else warn) if warn > 0.0 or _phase == HazardDef.Phase.ACTIVE else def.color.darkened(0.55))


func _draw_spike() -> void:
	var w: float = def.width * 0.5
	var grown: float = 1.0
	var at: Vector2 = Vector2.ZERO
	match _spike:
		1:
			at = Vector2(sin(_t * 70.0) * 4.0, 0)
			var k: float = _spike_t / SPIKE_WAIT
			var long: float = _strips[STRIPS / 2]
			draw_rect(Rect2(-w * 0.6, -long, w * 1.2, long), Color(WARNING, 0.12 + 0.16 * k))
			for s: float in [-1.0, 1.0]:
				draw_dashed_line(Vector2(s * w * 0.6, 0), Vector2(s * w * 0.6, -long), Color(WARNING, 0.5 + 0.5 * k), 3.0, 18.0)
		2:
			at = Vector2(0, -_spike_y)
		3:
			grown = smoothstep(0.6, 1.0, _spike_t / def.idle)
	if grown <= 0.0:
		return
	var tall: float = _spike_long() * grown
	var pts: PackedVector2Array = [at + Vector2(-w * grown, 16), at + Vector2(-w * 0.62 * grown, -tall * 0.35), at + Vector2(-w * 0.3 * grown, -tall * 0.6),
		at + Vector2(0, -tall), at + Vector2(w * 0.36 * grown, -tall * 0.5), at + Vector2(w * 0.7 * grown, -tall * 0.28), at + Vector2(w * grown, 16)]
	draw_colored_polygon(pts, def.color)
	draw_colored_polygon([pts[3], pts[4], pts[5], pts[6], at + Vector2(w * 0.2 * grown, 16)], def.color.darkened(0.35))
	draw_polyline(pts, FoeKit.INK, 4.0)
	if _spike < 2 and grown >= 1.0:  # cracks: this one's loose
		draw_polyline([at + Vector2(-w * 0.7, -6), at + Vector2(-w * 0.2, -16), at + Vector2(w * 0.15, -4), at + Vector2(w * 0.7, -14)], WARNING, 3.0)


func _draw_nest() -> void:
	var w: float = def.width * 0.5
	var rim: PackedVector2Array = []
	for i: int in 13:
		var a: float = PI + PI * i / 12.0
		rim.append(Vector2(cos(a) * w * 1.15, sin(a) * (24.0 + 6.0 * sin(i * 2.4)) + 14.0))
	draw_colored_polygon(rim, FoeKit.INK)
	for i: int in 6:  # wet lumps round the hole
		var a: float = PI + PI * (i + 0.5) / 6.0
		draw_circle(Vector2(cos(a) * w * 1.1, sin(a) * 26.0 + 14.0), 13.0 + 2.0 * sin(_t * 2.0 + i), def.color.darkened(0.45))
