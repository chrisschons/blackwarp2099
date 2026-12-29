@tool
class_name BoneDragonBrain
extends BossBrain
## A giant dragon skull trailing a tail of bones. The skull is always side on, turned to face you: it
## flips over at once as you pass (its horns, jaw and tail swing round after) and only tips a little up and down.
## Each bone can be shot to pieces: that hurts the dragon as much, and leaves a small smoky ghost of it, which
## does nothing. With few bones left it doesn't come apart any more. By turns it breathes a sweep of fire,
## comes apart, every bone of the tail firing at you from where it has flown to, and lunges.

@export_range(1, 40, 1) var segments: int = 14
## Between bones, as a share of the skull's radius.
@export_range(0.2, 3, 0.05) var spacing: float = 0.78
## The most the skull tips up or down.
@export_range(0, 1.5, 0.05, "suffix:rad") var tilt_max: float = 0.6
@export_range(0, 2000, 10, "suffix:px") var keep: float = 560.0
## A bone's own health, as a share of the dragon's.
@export_range(0.001, 1, 0.005) var bone_health: float = 0.045
## It only comes apart with this many bones left.
@export_range(0, 40, 1) var bones_min: int = 3
@export_group("Breath")
@export var breath_shot: ProjectileDef
@export_range(0, 5, 0.05, "suffix:s") var breath_tell: float = 0.8
@export_range(0, 10, 0.05, "suffix:s") var breath_time: float = 1.7
@export_range(0.01, 1, 0.01, "suffix:s") var breath_every: float = 0.07
## The sweep's width.
@export_range(0, 3, 0.05, "suffix:rad") var breath_arc: float = 1.1
@export_range(0, 2000, 10, "suffix:px/s") var breath_speed: float = 520.0
@export_group("Coming apart")
@export var bone_shot: ProjectileDef
@export_range(0, 5, 0.05, "suffix:s") var spread_time: float = 1.0
## How far the bones fly: round you, or round the skull, by turns.
@export_range(0, 2000, 10, "suffix:px") var spread_reach: float = 540.0
## Each glows this long before it fires, one after another this far apart, this many times (one more
## below half health).
@export_range(0, 3, 0.05, "suffix:s") var bone_tell: float = 0.5
@export_range(0, 1, 0.01, "suffix:s") var bone_gap: float = 0.09
@export_range(1, 6, 1) var volleys: int = 2
@export_range(0, 2000, 10, "suffix:px/s") var bone_speed: float = 300.0
@export_group("Lunge")
@export_range(0, 5, 0.05, "suffix:s") var lunge_tell: float = 0.75
@export_range(0, 5, 0.05, "suffix:s") var lunge_time: float = 0.75
@export_range(0, 3000, 10, "suffix:px/s") var lunge_speed: float = 1050.0


func attacks() -> Array[StringName]:
	return [&"inhale", &"spread", &"coil", &"spread"]


func draw_reach() -> float:
	return 1500.0


func start(e: Enemy, combat: Combat) -> void:
	e.state.side = 1.0 if combat.player.position.x >= e.position.x else -1.0
	e.state.flip = e.state.side
	e.state.tilt = 0.0
	e.state.jaw = 0.1
	FoeKit.grow_body(e, segments, e.def.radius * spacing, Vector2(e.state.side, 0.0), e.def.radius * 0.52, e.def.radius * 0.24)
	e.state.sizes = e.part_radius.duplicate()
	var none: PackedFloat32Array = []  # (its bones are EnemyParts, hit apart from it)
	none.resize(segments)
	none.fill(-1000.0)
	e.part_radius = none
	var bones: Array = []
	for i: int in segments:
		var b: EnemyPart = EnemyPart.make(e, e.state.sizes[i], e.max_hp * bone_health, _on_bone_hit, _on_bone_broken)
		b.position = e.parts[i]
		bones.append(b)
	e.state.bones = bones


## The dragon feels what its bones do. (A blast over several counts once.)
func _on_bone_hit(part: EnemyPart, dmg: float, n: Vector2, source: HitSource, _status: bool) -> float:
	var e: Enemy = part.whole
	var tick: int = Engine.get_physics_frames()
	if tick != int(e.state.get("bone_tick", -1)) or e.state.bone_hit == part:
		e.state.bone_tick = tick
		e.state.bone_hit = part
		Combat.current.damage_enemy(e, dmg, n, 0.0, 0.0, 0.0, true, source, true)
	return dmg


func _on_bone_broken(part: EnemyPart) -> void:
	var combat: Combat = Combat.current
	combat.fx.sparks(part.position, part.def.color, 14, 1.5)
	combat.fx.ring(part.position, part.def.radius * 2.0, part.def.color)
	combat.add_shake(4.0)
	Sfx.play(&"ice_shatter", part.position)


## Is bone i still whole?
static func whole(e: Enemy, i: int) -> bool:
	var bones: Array = e.state.get("bones", [])
	return i < bones.size() and is_instance_valid(bones[i]) and (bones[i] as EnemyPart).dead <= 0.0


## The bones still whole.
func bones_left(e: Enemy) -> PackedInt32Array:
	var out: PackedInt32Array = []
	for i: int in segments:
		if whole(e, i):
			out.append(i)
	return out


## Keeps the bones on the tail; they hurt to touch.
func _place_bones(e: Enemy, combat: Combat) -> void:
	for i: int in bones_left(e):
		var b: EnemyPart = e.state.bones[i]
		b.position = e.parts[i]
		var to: Vector2 = combat.player.position - b.position
		if to.length() < b.def.radius + combat.player.radius() + 2.0 and not e.confused():
			combat.hurt_player(to.normalized() if to.length() > 0.5 else Vector2.UP, e.def.touch_damage)

func begin(e: Enemy, combat: Combat, attack: StringName) -> void:
	if attack == &"spread" and bones_left(e).size() < bones_min:
		attack = &"coil" if int(e.state.turn) % 4 == 1 else &"inhale"
	match attack:
		&"inhale":
			go(e, attack, breath_tell)
		&"coil":
			go(e, attack, lunge_tell)
		&"spread":
			go(e, attack, spread_time)
			e.state.round = not e.state.get("round", false)
			e.state.spots = _spots(e, combat.player.position if e.state.round else e.position)
			e.state.fired = 0
			e.state.order = bones_left(e)
			Sfx.play(&"enrage", e.position)


## Where the bones fly to: a ring round `mid`, or with it round the skull, two rings.
func _spots(e: Enemy, mid: Vector2) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for i: int in segments:
		var reach: float = spread_reach if e.state.round or i % 2 == 0 else spread_reach * 0.55
		out.append(open_point(e, mid + Vector2.from_angle(TAU * (i + 0.5) / segments) * reach, e.state.sizes[i]))
	return out


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	_face(e, combat, delta, 5.0)
	e.state.jaw = lerpf(e.state.jaw, 0.1 + 0.05 * sin(e.clock * 3.0), minf(1.0, delta * 6.0))
	var side: float = e.state.side
	glide(e, combat.player.position + Vector2(-side * keep, -110.0 + sin(e.clock * 1.3) * 120.0), delta)


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var left: float = e.state.t
	match mode:
		&"inhale":
			e.tell = clampf(1.0 - left / breath_tell, 0.001, 1.0)
			e.state.jaw = 0.1 + e.tell * 0.55
			_face(e, combat, delta, 5.0)
			glide(e, e.position, delta)
			if left <= 0.0:
				e.tell = 0.0
				e.state.aim = (combat.player.position - mouth(e)).angle()
				e.state.shot = 0.0
				e.state.up = 1.0 if randf() < 0.5 else -1.0
				go(e, &"breath", breath_time)
				Sfx.play(&"release", e.position)
		&"breath":
			e.state.shot -= delta
			var k: float = clampf(1.0 - left / breath_time, 0.0, 1.0)
			var a: float = float(e.state.aim) + (k - 0.5) * breath_arc * float(e.state.up)
			while e.state.shot <= 0.0:
				e.state.shot += breath_every
				e.shoot(breath_shot, Vector2.from_angle(a + randf_range(-0.05, 0.05)) * breath_speed, mouth(e) - e.position)
			glide(e, e.position - Vector2.from_angle(a) * 60.0, delta)
			if left <= 0.0:
				rest(e)
		&"spread":  # the bones fly out
			e.tell = 0.0
			_face(e, combat, delta, 5.0)
			glide(e, e.position, delta)
			_fly(e, 5.0, delta)
			if left <= 0.0:
				go(e, &"volley", 0.0)
				e.state.v = -bone_tell
		&"volley":
			_face(e, combat, delta, 5.0)
			glide(e, e.position, delta)
			_fly(e, 5.0, delta)
			e.state.v += delta
			_volley(e, combat)
			if e.state.fired >= (e.state.order as PackedInt32Array).size() * _volleys(e):
				go(e, &"gather", 1.4)
		&"gather":  # and back onto the tail
			_face(e, combat, delta, 5.0)
			glide(e, e.position, delta)
			if left <= 0.0:
				rest(e)
		&"coil":  # draws back, jaws wide
			e.tell = clampf(1.0 - left / lunge_tell, 0.001, 1.0)
			e.state.jaw = 0.1 + e.tell * 0.7
			var to: Vector2 = (combat.player.position - e.position).normalized()
			if e.tell < 0.75:  # (then it's committed)
				_face(e, combat, delta, 8.0)
				e.state.way = to
			shift(e, -(e.state.way as Vector2) * 130.0 * delta)
			if left <= 0.0:
				e.tell = 0.0
				go(e, &"lunge", lunge_time)
				Sfx.play(&"heavy_ram", e.position)
		&"lunge":
			var before: Vector2 = e.position
			shift(e, (e.state.way as Vector2) * lunge_speed * delta)
			e.state.jaw = 0.8 if left > 0.12 else 0.0
			if left <= 0.0 or e.position.distance_to(before) < lunge_speed * delta * 0.3:  # (or the room's edge)
				e.vel = (e.state.way as Vector2) * 200.0
				combat.add_shake(5.0)
				rest(e)


func _volleys(e: Enemy) -> int:
	return volleys + (1 if angry(e) else 0)


## The tail's bones at their places.
func _fly(e: Enemy, rate: float, delta: float) -> void:
	var pts: PackedVector2Array = e.parts
	for i: int in pts.size():
		pts[i] = toward(pts[i], (e.state.spots as PackedVector2Array)[i], rate, delta)
	e.parts = pts


## Seconds until bone i fires next (NAN: it won't again).
func fires_in(e: Enemy, i: int) -> float:
	if e.state.get("mode", &"") != &"volley":
		return NAN
	var order: PackedInt32Array = e.state.order
	var at: int = order.find(i)
	if at < 0 or not whole(e, i):
		return NAN
	var a_round: float = order.size() * bone_gap + bone_tell
	for v: int in _volleys(e):
		if v * order.size() + at >= int(e.state.fired):
			return v * a_round + at * bone_gap - float(e.state.v)
	return NAN


func _volley(e: Enemy, combat: Combat) -> void:
	var order: PackedInt32Array = e.state.order
	while e.state.fired < order.size() * _volleys(e):
		var i: int = order[int(e.state.fired) % order.size()]
		if not whole(e, i):  # (shot down since)
			e.state.fired += 1
			continue
		if fires_in(e, i) > 0.0:
			return
		var at: Vector2 = e.parts[i]
		var dir: Vector2 = (combat.player.position - at).normalized()
		if e.state.round:  # round you: one each, straight at you
			e.shoot(bone_shot, dir * bone_speed, at - e.position)
		else:
			FoeKit.fan(e, bone_shot, 3, 0.7, bone_speed, dir, at - e.position)
		e.state.fired += 1


## Turned to you: which side, and how far it tips.
func _face(e: Enemy, combat: Combat, delta: float, rate: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	if absf(to.x) > e.def.radius * 0.5:  # (not to and fro as you cross right over it)
		e.state.side = signf(to.x)
	var want: float = clampf(atan2(to.y, absf(to.x)), -tilt_max, tilt_max)
	e.state.tilt = lerpf(e.state.tilt, want, 1.0 - exp(-rate * delta))


## The middle of its open mouth.
static func mouth(e: Enemy) -> Vector2:
	var side: float = e.state.side
	return e.position + (Vector2(1.25 * side, 0.45) * e.def.radius).rotated(float(e.state.tilt) * side)


func always(e: Enemy, combat: Combat, delta: float) -> void:
	FoeKit.turn_to(e, e.state.side, delta)
	e.state.flip = clampf(FoeKit.trailing(e, 1.0), -1.1, 1.1)  # where the tail hangs from
	_tail(e, delta)
	_place_bones(e, combat)


func _tail(e: Enemy, delta: float) -> void:
	var mode: StringName = e.state.mode
	if mode == &"spread" or mode == &"volley":
		return
	# The tail: each bone keeps its distance behind the last, drifting out behind the skull and waving.
	var pts: PackedVector2Array = e.parts
	var gap: float = e.def.radius * spacing
	var before: Vector2 = e.position + Vector2(-float(e.state.flip) * e.def.radius * 0.45, 0.0)
	var fast: float = INF if mode != &"gather" else lerpf(3200.0, 500.0, clampf(e.state.t / 1.4, 0.0, 1.0)) * delta
	for i: int in pts.size():
		var p: Vector2 = pts[i]
		p += Vector2(-float(e.state.side) * maxf(120.0, 420.0 - i * 60.0), cos(e.clock * 2.6 - i * 0.55) * (40.0 + i * 9.0)) * delta
		var d: Vector2 = p - before
		var want: Vector2 = before + (d.normalized() if d.length() > 0.01 else Vector2.DOWN) * gap
		pts[i] = want if fast == INF else pts[i].move_toward(want, fast)
		before = pts[i]
	e.parts = pts


func died(e: Enemy, combat: Combat) -> void:
	for i: int in e.parts.size():
		combat.fx.sparks(e.parts[i], e.def.color, 6 if whole(e, i) else 2, 1.2)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	if not e.state.has("flip"):
		return true
	var r: float = e.def.radius
	var shade: Color = col.darkened(0.28)
	var hot: Color = Color("#ff7a2e")
	var apart: bool = e.state.mode == &"spread" or e.state.mode == &"volley" or e.state.mode == &"gather"
	for i: int in range(e.parts.size() - 1, -1, -1):
		var q: Vector2 = e.parts[i] - e.position
		var before: Vector2 = e.parts[i - 1] - e.position if i > 0 else Vector2.ZERO
		var a: float = (before - q).angle()
		if apart:
			a = lerp_angle(a, t * 2.0 + i, 0.5)
		if not whole(e, i):
			_ghost(e, q, a, float(e.state.sizes[i]) * 0.62, i, t)
			continue
		var soon: float = fires_in(e, i)
		var hurt: bool = (e.state.bones[i] as Enemy).flash > 0.0
		var glow: float = clampf(1.0 - soon / bone_tell, 0.0, 1.0) if not is_nan(soon) else 0.0
		_bone(e, q, a, e.state.sizes[i], i, Color.WHITE if hurt else col.lerp(hot, glow), shade.lerp(hot, glow * 0.6), glow)
	e.draw_set_transform(Vector2.ZERO)
	_skull(e, col, shade, hot, t)
	e.draw_set_transform(Vector2.ZERO)
	return true


## One bone of the tail, its front along +x: ribs on the first ones, a spade at the end.
func _bone(e: Enemy, q: Vector2, a: float, br: float, i: int, col: Color, shade: Color, glow: float) -> void:
	e.draw_set_transform(q, a)
	if i == segments - 1:
		FoeKit.poly(e, [Vector2(br, 0), Vector2(0, br * 1.5), Vector2(-br * 3.2, 0), Vector2(0, -br * 1.5)], col, 4.0)
		return
	for s: float in [-1.0, 1.0]:
		var far: float = 2.1 if i < 6 else 1.5
		var rib: PackedVector2Array = [Vector2(br * 0.35, s * br * 0.5), Vector2(br * 0.1, s * br * far * 0.75),
			Vector2(-br * 0.75, s * br * far), Vector2(-br * 0.3, s * br * far * 0.7), Vector2(-br * 0.25, s * br * 0.5)]
		FoeKit.poly(e, rib, shade, 3.5)
	FoeKit.poly(e, [Vector2(br * 0.95, -br * 0.45), Vector2(br * 0.95, br * 0.45), Vector2(br * 0.3, br * 0.62), Vector2(-br * 0.8, br * 0.8),
		Vector2(-br * 0.6, 0), Vector2(-br * 0.8, -br * 0.8), Vector2(br * 0.3, -br * 0.62)], col, 4.0)
	e.draw_circle(Vector2(br * 0.05, 0), br * 0.24, FoeKit.INK.lerp(Color.WHITE, glow))


## What's left of a broken bone: a small see-through one, smoking.
func _ghost(e: Enemy, q: Vector2, a: float, br: float, i: int, t: float) -> void:
	const SMOKE: Color = Color("#c9d6e6")
	e.draw_set_transform(q)
	for k: int in 4:
		var u: float = fposmod(t * 0.55 + k * 0.25 + i * 0.37, 1.0)
		var at: Vector2 = Vector2(sin(t * 2.0 + k * 2.1 + i) * br * 0.5, -u * br * 2.6)
		e.draw_circle(at, br * lerpf(0.45, 1.05, u), Color(SMOKE, 0.22 * (1.0 - u)))
	e.draw_set_transform(q + Vector2(0, sin(t * 3.0 + i) * 3.0), a)
	var body: PackedVector2Array = [Vector2(br * 0.95, -br * 0.45), Vector2(br * 0.95, br * 0.45), Vector2(br * 0.3, br * 0.62), Vector2(-br * 0.8, br * 0.8),
		Vector2(-br * 0.6, 0), Vector2(-br * 0.8, -br * 0.8), Vector2(br * 0.3, -br * 0.62)]
	e.draw_colored_polygon(body, Color(SMOKE, 0.3))
	body.append(body[0])
	e.draw_polyline(body, Color(SMOKE, 0.55), 3.0)
	for s: float in [-1.0, 1.0]:
		e.draw_line(Vector2(0, s * br * 0.6), Vector2(-br * 0.6, s * br * 1.6), Color(SMOKE, 0.35), 5.0)
	e.draw_circle(Vector2(br * 0.05, 0), br * 0.2, Color(FoeKit.INK, 0.35))


func _skull(e: Enemy, col: Color, shade: Color, hot: Color, t: float) -> void:
	var r: float = e.def.radius
	var flip: float = e.state.side
	# How far behind the skull its horns and jaw still are (0: caught up): they swing, and slide over a bit.
	var late: float = clampf((FoeKit.trailing(e, 0.35) - flip) * flip, -2.0, 0.4)
	var slide: Vector2 = Vector2(-late * flip * 0.16 * r, absf(late) * 0.05 * r)
	var sway: float = late * 0.3 * flip
	var rot: float = float(e.state.tilt) * signf(flip)
	var shake: Vector2 = Vector2(sin(t * 71.0), cos(t * 63.0)) * e.tell * r * 0.05
	var size: Vector2 = Vector2(flip, 1.0) * r
	var jaw: float = e.state.jaw
	# (every shape is in skull radii, facing +x; ink lines are scaled with it)
	var line: float = 4.5 / r
	# The horn on the far side.
	e.draw_set_transform(shake + slide + Vector2(0.0, -0.1 * r), rot + sway * 1.3, size)
	FoeKit.poly(e, [Vector2(-0.35, -0.6), Vector2(-0.9, -1.15), Vector2(-1.75, -1.25), Vector2(-1.0, -0.85), Vector2(-0.6, -0.35)], shade, line)
	# The lower jaw, hinged at the back.
	var hinge: Vector2 = Vector2(-0.35, 0.3)
	e.draw_set_transform(shake + slide * 0.6 + (hinge * size).rotated(rot), rot + (jaw - late * 0.18) * signf(flip), size)
	if jaw > 0.25:  # the throat
		e.draw_colored_polygon([Vector2(0.1, -0.2), Vector2(1.0, -0.35 * jaw), Vector2(1.1, 0.2), Vector2(0.1, 0.25)], Color(hot, minf(1.0, jaw * 1.4)))
	var low: PackedVector2Array = [Vector2(-0.15, -0.12), Vector2(0.35, 0.05)]
	for i: int in 5:
		low.append(Vector2(0.5 + i * 0.21, 0.07))
		low.append(Vector2(0.6 + i * 0.21, -0.13 - (0.12 if i == 4 else 0.0)))
	low.append_array(PackedVector2Array([Vector2(1.62, 0.1), Vector2(1.45, 0.34), Vector2(0.4, 0.4), Vector2(-0.15, 0.22)]))
	FoeKit.poly(e, low, shade, line)
	# The skull: brow, snout, teeth, cheek.
	e.draw_set_transform(shake, rot, size)
	var top: PackedVector2Array = [Vector2(-0.95, -0.15), Vector2(-0.8, -0.6), Vector2(-0.3, -0.82), Vector2(0.15, -0.72), Vector2(0.42, -0.42),
		Vector2(1.0, -0.36), Vector2(1.3, -0.5), Vector2(1.62, -0.3), Vector2(1.72, 0.02), Vector2(1.64, 0.36), Vector2(1.5, 0.08)]
	for i: int in 5:
		top.append(Vector2(1.36 - i * 0.24, 0.32 - i * 0.015))
		top.append(Vector2(1.24 - i * 0.24, 0.1 + i * 0.02))
	top.append_array(PackedVector2Array([Vector2(0.05, 0.2), Vector2(-0.1, 0.5), Vector2(-0.5, 0.52), Vector2(-0.62, 0.2)]))
	FoeKit.poly(e, top, col, line)
	e.draw_set_transform(shake + slide, rot + sway, size)
	FoeKit.poly(e, [Vector2(-0.2, -0.72), Vector2(-0.75, -1.4), Vector2(-1.8, -1.7), Vector2(-1.05, -1.0), Vector2(-0.62, -0.45)], col, line)
	for i: int in 3:  # rings on the horn
		var p: Vector2 = Vector2(-0.55 - i * 0.22, -0.78 - i * 0.2)
		e.draw_line(p + Vector2(-0.14, 0.12), p + Vector2(0.12, -0.14), FoeKit.INK, line * 0.8)
	e.draw_set_transform(shake, rot, size)
	FoeKit.poly(e, [Vector2(-0.75, -0.1), Vector2(-1.35, 0.02), Vector2(-0.7, 0.2)], shade, line)
	e.draw_colored_polygon([Vector2(-0.3, -0.36), Vector2(0.02, -0.5), Vector2(0.34, -0.22), Vector2(0.2, 0.02), Vector2(-0.18, 0.02)], FoeKit.INK)
	e.draw_colored_polygon([Vector2(1.32, -0.22), Vector2(1.54, -0.18), Vector2(1.4, -0.04)], FoeKit.INK)
	e.draw_line(Vector2(0.5, -0.22), Vector2(1.08, -0.16), FoeKit.INK, line * 0.8)
	e.draw_line(Vector2(-0.62, -0.42), Vector2(-0.45, -0.2), FoeKit.INK, line * 0.8)
	e.draw_circle(Vector2(0.06, -0.2), 0.1 + 0.05 * e.tell + 0.01 * sin(t * 9.0), hot.lerp(Color.WHITE, e.tell))
