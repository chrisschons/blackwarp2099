@tool
class_name StranglerBrain
extends BossBrain
## The Overgrowth. A seed the size of a car, floating, with its roots in every wall. It marks a line across the room, then a vine as thick as you shoots along it from one side to the other and
## stays there, thorns out, for a while. One line, then two that cross, then a fence. Fly into a fresh one and it wraps you.

@export_range(0, 2000, 10, "suffix:px") var keep: float = 420.0
@export_range(0.05, 5, 0.05, "suffix:s") var warns: float = 0.8
@export_range(0.05, 20, 0.1, "suffix:s") var stays_for: float = 3.0
@export_range(1, 100, 1, "suffix:px") var thick: float = 15.0
@export_range(1, 60, 1) var presses: int = 9


func attacks() -> Array[StringName]:
	return [&"one", &"cross", &"fence", &"thorns"]


func draw_reach() -> float:
	return 2400.0


func start(e: Enemy, _combat: Combat) -> void:
	e.state.vines = []


## A vine through `through`, along `a`, coming in from terrain or from 900 px off.
func _vine(e: Enemy, through: Vector2, a: float, wait: float) -> void:
	var d: Vector2 = Vector2.from_angle(a)
	var solids: Solids = FoeKit.solids_of(e)
	var from: Vector2 = through - d * FoeKit.beam_length(solids, through, -d, 900.0)
	var to: Vector2 = through + d * FoeKit.beam_length(solids, through, d, 900.0)
	(e.state.vines as Array).append({ "a": from, "b": to, "t": -warns - wait, "bow": randf_range(-22.0, 22.0) })


func begin(e: Enemy, combat: Combat, attack: StringName) -> void:
	var p: Vector2 = combat.player.position + combat.player.velocity * 0.25
	match attack:
		&"one":
			for i: int in 2 + int(angry(e)):
				_vine(e, p + Vector2.from_angle(randf() * TAU) * 90.0 * i, randf() * TAU, 0.4 * i)
		&"cross":
			var a: float = randf() * PI
			_vine(e, p, a, 0.0)
			_vine(e, p, a + PI / 2.0, 0.25)
		&"fence":
			var a: float = 0.0 if randf() < 0.5 else PI / 2.0
			for i: int in 4:
				_vine(e, p + Vector2.from_angle(a + PI / 2.0) * (i - 1.5) * 150.0, a + PI * (i % 2), 0.15 * i)
		&"thorns":
			for i: int in 14:
				FoeHazard.leave(e, FoeHazard.Kind.THORNS, e.position + Vector2.from_angle(TAU * i / 14.0) * 60.0, 26.0, 2.2, FoeArt.LEAF, { "vel": Vector2.from_angle(TAU * i / 14.0) * (620.0 if i % 2 == 0 else 380.0), "arm": 0.45 })
	Sfx.play(&"enemy_tell", e.position)
	go(e, attack, warns + 0.6)


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	var off: Vector2 = (e.position - combat.player.position).normalized()
	glide(e, combat.player.position + off.rotated(0.5) * keep, delta)


func act(e: Enemy, combat: Combat, delta: float, _mode: StringName) -> void:
	e.tell = clampf(1.0 - (float(e.state.t) - 0.6) / warns, 0.0, 0.99)
	glide(e, e.position, delta)
	if e.state.t <= 0.0:
		rest(e)
	if combat.player.grip.held_by(e):
		e.state.t = maxf(e.state.t, 0.2)


func always(e: Enemy, combat: Combat, delta: float) -> void:
	var list: Array = e.state.vines
	var p: Player = combat.player
	for i: int in range(list.size() - 1, -1, -1):
		var v: Dictionary = list[i]
		var was: float = v.t
		v.t = was + delta
		if was < 0.0 and v.t >= 0.0:
			combat.add_shake(3.0)
			Sfx.play(&"beast_swipe", p.position)
		if v.t > stays_for:
			list.remove_at(i)
			continue
		if v.t < 0.0 or v.t > stays_for - 0.25 or e.confused() or p.grip.held():
			continue
		var tip: Vector2 = (v.a as Vector2).lerp(v.b, clampf(v.t / 0.16, 0.0, 1.0))
		if Geometry2D.get_closest_point_to_segment(p.position, v.a, tip).distance_to(p.position) > thick + p.radius():
			continue
		if v.t < 0.35 and HeldLook.grab(e, HeldLook.Kind.VINES, presses, 3.5, FoeArt.LEAF):
			combat.hurt_player(((v.b as Vector2) - (v.a as Vector2)).orthogonal().normalized())
		else:
			FoeKit.hurt_line(combat, v.a, tip, thick)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	for v: Dictionary in e.state.get("vines", []):
		var a: Vector2 = (v.a as Vector2) - e.position
		var b: Vector2 = (v.b as Vector2) - e.position
		if v.t < 0.0:
			var k: float = clampf(1.0 + v.t / warns, 0.0, 1.0)
			e.draw_line(a, b, Color(FoeArt.LEAF, 0.12 + 0.3 * k), lerpf(thick * 3.0, thick * 1.2, k))
			e.draw_line(a, b, Color(1, 1, 1, 0.5 * k), 2.0)
			continue
		var out: float = clampf(v.t / 0.16, 0.0, 1.0) * clampf((stays_for - v.t) / 0.25, 0.0, 1.0)
		var tip: Vector2 = a.lerp(b, out)
		if tip.distance_to(a) < 20.0:
			continue
		var side: Vector2 = (b - a).orthogonal().normalized()
		var pts: PackedVector2Array = []
		for i: int in 19:
			var u: float = i / 18.0
			pts.append(a.lerp(tip, u) + side * sin(u * 19.0 + t * 2.0) * 6.0)
		FoeKit.limb(e, pts, thick, thick * 0.55, FoeArt.STEM, 4.0)
		for i: int in range(1, 18):
			var s: float = 1.0 if i % 2 == 0 else -1.0
			FoeKit.poly(e, FoeArt.put([Vector2(-7, 0), Vector2(7, 0), Vector2(2, 20)], pts[i] + side * s * thick * 0.7, (side * s).angle() - PI / 2.0), FoeKit.CREAM, 2.0)
			if i % 4 == 1:
				FoeArt.leaf(e, pts[i], (side * s).angle() + 0.5, 44.0, 24.0, FoeArt.LEAF)
	for i: int in 9:  # roots hanging off it
		var x: float = (i - 4) * r * 0.21
		var root: PackedVector2Array = []
		for j: int in 6:
			root.append(Vector2(x + sin(t * 2.5 + i - j * 0.7) * 5.0 * j, r * 0.6 + j * r * (0.2 + 0.05 * (i % 3))))
		FoeKit.limb(e, root, 6.0, 2.0, FoeArt.STEM.darkened(0.2), 3.0)
	for s: float in [-1.0, 1.0]:
		FoeArt.leaf(e, Vector2(0, -r * 0.85), -PI / 2.0 + s * (0.7 + 0.1 * sin(t * 2.0)), r * 1.3, r * 0.6, FoeArt.LEAF)
	FoeKit.poly(e, FoeArt.put([Vector2(0, -1.05), Vector2(0.62, -0.75), Vector2(0.95, 0), Vector2(0.7, 0.65), Vector2(0, 0.95), Vector2(-0.7, 0.65), Vector2(-0.95, 0), Vector2(-0.62, -0.75)], Vector2.ZERO, 0.0, r), FoeKit.blink(col, e.tell), 5.0)
	for x: float in [-0.5, 0.0, 0.5]:
		e.draw_line(Vector2(x * 0.7, -0.75) * r, Vector2(x, 0.6) * r, col.darkened(0.35), 5.0)
	FoeKit.eye(e, Vector2.ZERO, r * 0.42, Combat.current.player.position - e.position, col.darkened(0.35))
	return true
