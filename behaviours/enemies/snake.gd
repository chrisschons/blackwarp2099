@tool
class_name SnakeBrain
extends EnemyBrain
## A flying snake: roams the room on its own way, weaving, and every so often stops, takes aim and
## darts past where you are, then eases back into its own way. Hits anywhere on it count. A jumbo one (`breaks_into` set) loses its tail in pieces as
## it's hurt, each a small quick snake, and falls apart into the rest when it dies.

@export_range(1, 40, 1) var segments: int = 10
## Between body parts, as a share of its radius.
@export_range(0.2, 3, 0.05) var spacing: float = 1.15
@export_range(0, 10, 0.1, "suffix:rad/s") var turn: float = 2.4
@export_range(0, 3, 0.05) var weave: float = 0.7
@export_group("Dart")
@export_range(0, 20, 0.1, "suffix:s") var every: float = 4.0
@export_range(0, 3, 0.05, "suffix:s") var aim_time: float = 0.65
@export_range(0, 3, 0.05, "suffix:s") var dash_time: float = 0.6
## Goes this far past where you were.
@export_range(0, 2000, 10, "suffix:px") var overshoot: float = 150.0
## Takes this long after to turn as tightly as it does.
@export_range(0.05, 5, 0.05, "suffix:s") var recovers: float = 0.9
@export_range(0, 3000, 10, "suffix:px/s") var dash_speed: float = 820.0
@export_group("Breaking up")
## What its pieces are. None: it stays whole.
@export var breaks_into: EnemyDef
## Pieces of tail it loses on the way (evenly over its health), each this many snakes; and how many
## come out at the end.
@export_range(0, 10, 1) var pieces: int = 3
@export_range(1, 5, 1) var per_piece: int = 2
@export_range(0, 10, 1) var at_death: int = 3


func moves_itself() -> bool:
	return true


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	var r: float = e.def.radius
	if not e.state.has("heading"):
		e.state.heading = e.vel.angle() if e.vel.length() > 1.0 else randf() * TAU
		e.state.cool = every * (0.6 + randf() * 0.8)
		FoeKit.grow_body(e, segments, r * spacing, Vector2.from_angle(e.state.heading), r * 0.95, r * 0.45)
	if solids == null:
		return
	var to: Vector2 = combat.player.position - e.position
	var h: float = e.state.heading
	e.state.t = float(e.state.get("t", 0.0)) - delta
	match e.state.get("mode", &"roam"):
		&"roam":
			e.tell = 0.0
			h = _roam(e, combat, solids, h, delta)
			var after: float = clampf(float(e.state.get("after", 0.0)) - delta / recovers, 0.0, 1.0)
			e.state.after = after
			e.position += Vector2.from_angle(h) * speed * (1.0 + 0.6 * after * after) * delta
			e.state.cool -= delta
			if e.state.cool <= 0.0 and to.length() < sight and not e.confused():
				e.state.mode = &"aim"
				e.state.t = aim_time
		&"aim":  # nearly still, its head following you
			e.tell = 1.0 - maxf(0.0, e.state.t) / aim_time
			h = rotate_toward(h, to.angle(), turn * 4.0 * delta)
			e.position -= Vector2.from_angle(h) * speed * 0.35 * delta
			if e.state.t <= 0.0:
				e.state.mode = &"dash"
				e.state.left = dash_length(to.length())
				e.state.whole = e.state.left
				e.tell = 0.0
		&"dash":
			var step: float = maxf(speed * 1.6, dash_speed * dash_pace(1.0 - e.state.left / e.state.whole)) * delta
			e.position += Vector2.from_angle(h) * step
			e.state.left -= step
			if e.state.left <= 0.0 or solids.has_point_fast(e.position + Vector2.from_angle(h) * r):
				e.state.mode = &"roam"
				e.state.cool = every * (0.7 + randf() * 0.6)
				e.state.after = 1.0  # on the way it was going, then round
				e.state.goal = e.position + Vector2.from_angle(h + (0.7 if randf() < 0.5 else -0.7)) * 420.0
				e.state.goal_t = recovers * 1.4
	e.state.heading = h
	e.vel = Vector2.from_angle(h) * speed
	e.position = solids.push_out(e.position, r * 0.8)
	FoeKit.keep_in(e, r)
	FoeKit.follow(e, r * spacing)
	if breaks_into != null:
		_break_up(e, combat)


## How far it darts at you from `away`.
func dash_length(away: float) -> float:
	return clampf(away + overshoot, dash_speed * dash_time * 0.6, dash_speed * dash_time * 2.2)


## Its speed k (0 to 1) of the way along a dart: off at once, slowing down over the last of it.
static func dash_pace(k: float) -> float:
	return 1.0 - 0.75 * smoothstep(0.55, 1.0, k)


## Its way: toward a spot near you (mostly) or anywhere, swinging side to side, turning off walls.
func _roam(e: Enemy, combat: Combat, solids: Solids, h: float, delta: float) -> float:
	e.state.goal_t = float(e.state.get("goal_t", 0.0)) - delta
	if e.state.goal_t <= 0.0 or e.position.distance_to(e.state.get("goal", Vector2.INF)) < 90.0:
		var about: Vector2 = combat.player.position if randf() < 0.6 else e.position
		e.state.goal = about + Vector2.from_angle(randf() * TAU) * randf_range(220.0, 620.0)
		e.state.goal_t = randf_range(1.6, 3.6)
	var want: float = ((e.state.goal as Vector2) - e.position).angle() + sin(e.clock * 3.2) * weave
	var rate: float = turn * (1.0 - 0.8 * float(e.state.get("after", 0.0)))
	var ahead: Vector2 = e.position + Vector2.from_angle(h) * (e.def.radius + 80.0)
	if solids.has_point_fast(ahead):
		want = solids.normal_at(ahead, 200.0, -Vector2.from_angle(h)).angle()
		rate = turn * 2.5
	return rotate_toward(h, want, rate * delta)


func _break_up(e: Enemy, combat: Combat) -> void:
	var gone: int = int(e.state.get("gone", 0))
	if gone >= pieces or e.hp > e.max_hp * (1.0 - float(gone + 1) / (pieces + 1)):
		return
	e.state.gone = gone + 1
	var lose: int = maxi(1, segments / (pieces + 1))
	var pts: PackedVector2Array = e.parts
	var keep: int = maxi(2, pts.size() - lose)
	for i: int in per_piece:
		var at: Vector2 = pts[mini(pts.size() - 1, keep + i * maxi(1, lose / per_piece))]
		spawn(e, breaks_into, at, Vector2.from_angle(randf() * TAU) * 300.0)
		combat.fx.ink(at, Vector2.UP, e.def.color, 10, 1.4)
	combat.fx.ring(pts[keep - 1], e.def.radius * 2.0, e.def.color)
	combat.add_shake(6.0)
	Sfx.play(&"kill_elite", e.position)
	pts.resize(keep)
	var radii: PackedFloat32Array = e.part_radius
	radii.resize(keep)
	e.parts = pts
	e.part_radius = radii
	e.state.mode = &"roam"  # and it's angry: a dart soon
	e.state.cool = 0.8


func died(e: Enemy, combat: Combat) -> void:
	for i: int in e.parts.size():
		if i % 2 == 0:
			combat.fx.ink(e.parts[i], Vector2.UP, e.def.color, 4, 1.0)
	if breaks_into == null or e.parts.is_empty():
		return
	for i: int in at_death:
		spawn(e, breaks_into, e.parts[i * (e.parts.size() - 1) / maxi(1, at_death - 1)], Vector2.from_angle(TAU * i / at_death) * 300.0)


func draw_reach() -> float:
	return 900.0


func draw(e: Enemy, _col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var col: Color = e._tinted(e.def.color)  # (not white all over when it's hit: lit_of)
	var dark: Color = col.darkened(0.35)
	var before: Vector2 = e.position
	var dirs: PackedVector2Array = []
	for q: Vector2 in e.parts:
		dirs.append((before - q).normalized())
		before = q
	for i: int in range(e.parts.size() - 1, -1, -1):
		var q: Vector2 = e.parts[i] - e.position
		var qr: float = e.part_radius[i]
		var d: Vector2 = dirs[i]
		var side: Vector2 = d.orthogonal()
		if i % 2 == 0 or breaks_into != null:  # fins, or a jumbo's spikes
			var out: float = qr * (1.7 if breaks_into != null else 1.55)
			for s: float in [-1.0, 1.0]:
				e.draw_colored_polygon([q + side * s * qr * 0.6 + d * qr * 0.5, q + side * s * out - d * qr * 0.6,
					q + side * s * qr * 0.6 - d * qr * 0.4], FoeKit.INK)
		FoeKit.disc(e, q, qr, (col if i % 2 == 0 else dark).lerp(Color.WHITE, FoeKit.lit_of(e, i)), 3.0)
		if breaks_into != null:  # a plate down its back
			e.draw_circle(q, qr * 0.45, Color(FoeKit.INK, 0.5))
	var h: float = e.state.get("heading", 0.0)
	var jaw: float = 0.5 if e.state.get("mode", &"") == &"dash" else 0.12 + e.tell * 0.3
	var shake: Vector2 = Vector2(sin(t * 70.0), cos(t * 63.0)) * e.tell * r * 0.12
	var face: Color = FoeKit.blink(col.lerp(Color.WHITE, FoeKit.lit_of(e, -1)), e.tell)
	for s: float in [-1.0, 1.0]:  # two jaws, opening
		e.draw_set_transform(shake, h + s * jaw)
		FoeKit.poly(e, [Vector2(-r, 0), Vector2(-r * 0.7, s * r), Vector2(r * 0.6, s * r * 0.75), Vector2(r * 1.7, 0)], face, 3.0)
	e.draw_set_transform(shake, h)
	for s: float in [-1.0, 1.0]:
		FoeKit.eye(e, Vector2(r * 0.1, s * r * 0.55), r * 0.26, Vector2.RIGHT)
	if e.tell > 0.0:
		FoeKit.aim_line(e, Vector2(r * 1.8, 0), Vector2(dash_length(e.position.distance_to(Combat.current.player.position)) if Combat.current != null else 400.0, 0), e.tell, e.def.color)
	e.draw_set_transform(Vector2.ZERO)
	return true
