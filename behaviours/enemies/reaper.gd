@tool
class_name ReaperBrain
extends StriderBrain
## A fast walker on two long legs, with a scythe for each arm. Each foot holds on to what it reached, ground, wall
## or ceiling, and its leg stretches until it has to let go. It draws a scythe back and cuts: the blade hurts all
## round its front, and each cut throws a crescent on at you. Left behind, it comes out of the air near you. Its
## leg joints are its weak spot, like the Strider's. (The Strider's laser and turret aren't used.)

@export_group("Scythes")
## Starts within this.
@export_range(0, 3000, 10, "suffix:px") var near: float = 760.0
@export_range(0, 5, 0.05, "suffix:s") var wind_up: float = 0.7
@export_range(0.05, 3, 0.01, "suffix:s") var cut: float = 0.24
## Between one cut and the next (the other arm draws back in it).
@export_range(0, 3, 0.05, "suffix:s") var between: float = 0.4
@export_range(1, 8, 1) var cuts: int = 2
## From its shoulder to the blade's tip.
@export_range(10, 1000, 10, "suffix:px") var blade: float = 250.0
@export_group("Coming after you")
## Off your screen for this long, it goes…
@export_range(0, 30, 0.1, "suffix:s") var lost_after: float = 2.0
## …and comes out this far from you.
@export_range(0, 1000, 10, "suffix:px") var lands: float = 290.0
## Off the screen: this far from you.
const SCREEN: Vector2 = Vector2(560, 340)
const VANISH: float = 0.3
const FROM: float = -2.2  ## the arm's angle off its aim, before a cut and after
const TO: float = 1.2


func draw_reach() -> float:
	return maxf(blade, stand) + 60.0


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	if solids == null:
		return
	FoeKit.turn_to(e, e.aim.x, delta)
	if _jump(e, combat, solids, delta):
		return
	if stunned(e, solids, delta):
		e.state.left = 0
		e.state.swing = 0.0
		e.fire = maxf(e.fire, wind_up + 0.6)
		return
	var from: Vector2 = _shoulder(e)
	var to: Vector2 = combat.player.position - from
	var close: bool = to.length() < sight and not e.confused()
	var left: int = e.state.get("left", 0)
	var vx: float = 0.0
	e.state.hand = e.state.get("hand", 1.0)
	if left > 0:
		e.state.t = float(e.state.t) + delta
		var t: float = e.state.t
		if t < between and left < cuts:  # drawing back the other arm
			e.aim = Vector2.from_angle(rotate_toward(e.aim.angle(), to.angle(), 6.0 * delta))
			e.tell = clampf(t / between, 0.001, 1.0)
			e.state.swing = 0.0
		else:
			var was: float = e.state.swing
			e.tell = 0.0
			e.state.swing = minf(1.0, was + delta / cut)
			if was <= 0.0:
				e.shoot(shot, e.aim * shot_speed, _shoulder(e) - e.position + e.aim * blade * 0.6)
				Sfx.play(&"release", e.position)
			var d: Vector2 = _arm(e)
			FoeKit.hurt_line(combat, from, from + d * blade, 20.0)
			if e.state.swing >= 1.0:
				e.state.left = left - 1
				e.state.t = 0.0
				e.state.hand = -e.state.hand
				e.state.swing = 0.0
				if left == 1:
					e.fire = every
	else:
		e.fire -= delta if close else 0.0
		if e.fire < wind_up and (e.tell > 0.0 or to.length() < near):
			if e.tell <= 0.0:
				e.fire = wind_up
			e.tell = clampf(1.0 - e.fire / wind_up, 0.001, 1.0)
			e.aim = Vector2.from_angle(rotate_toward(e.aim.angle(), to.angle(), 8.0 * delta))
			if e.fire <= 0.0:
				e.tell = 0.0
				e.state.left = cuts
				e.state.t = between
				e.state.swing = 0.0
		else:
			e.tell = 0.0
			e.fire = maxf(e.fire, wind_up * 0.9)
			e.aim = Vector2.from_angle(rotate_toward(e.aim.angle(), to.angle(), 5.0 * delta))
		if close and absf(to.x) > keep:
			vx = signf(to.x) * speed * (0.5 if e.tell > 0.0 else 1.0)
	_walk(e, solids, vx, e.def.radius, delta)


## Off your screen too long, it goes thin, comes out in the air near you and drops. True while it's at it.
func _jump(e: Enemy, combat: Combat, solids: Solids, delta: float) -> bool:
	var off: Vector2 = (combat.player.position - e.position).abs()
	if not e.state.has("jump"):
		var gone: bool = (off.x > SCREEN.x or off.y > SCREEN.y) and off.length() < sight * 3.0 and not e.confused()
		e.state.lost = float(e.state.get("lost", 0.0)) + delta if gone else 0.0
		if e.state.lost < lost_after or float(e.state.get("stun", 0.0)) > 0.0:
			return false
		e.state.jump = 0.0
		e.state.lost = 0.0
		e.state.left = 0
		e.state.swing = 0.0
		e.tell = 0.0
		combat.fx.sparks(e.position, e.def.color, 10, 1.2)
		Sfx.play(&"tear", e.position)
	var was: float = e.state.jump
	e.state.jump = was + delta
	if was < VANISH and e.state.jump >= VANISH:
		var at: Vector2 = _air_near(e, combat.player.position, solids)
		e.position = at
		e.home = at
		e.vel = Vector2.ZERO
		e.state.erase("feet")
		e.fire = maxf(e.fire, wind_up + 0.5)
		combat.fx.ring(at, e.def.radius * 2.4, e.def.color)
		combat.fx.sparks(at, e.def.color, 14, 1.4)
		Sfx.play(&"tear", at)
	if e.state.jump >= VANISH * 2.0:
		e.scale = Vector2.ONE
		e.state.erase("jump")
		return false
	var k: float = absf(e.state.jump / VANISH - 1.0)  # thin and tall in the middle of it
	e.scale = Vector2(maxf(0.03, k), 2.0 - k)
	if e.state.has("feet"):
		_place_joints(e)
	return true


## Open air to one side of p and a bit above it.
func _air_near(e: Enemy, p: Vector2, solids: Solids) -> Vector2:
	var room: Area = Area.current(e)
	var inside: Rect2 = Rect2(Vector2.ZERO, room.size).grow(-e.def.radius * 2.0) if room != null else Rect2(p - Vector2.ONE * 5000.0, Vector2.ONE * 10000.0)
	var side: float = signf(e.position.x - p.x) if e.position.x != p.x else 1.0
	for i: int in 24:
		var at: Vector2 = p + Vector2(side * (1.0 if i % 2 == 0 else -1.0) * lands * randf_range(0.8, 1.2), randf_range(-190.0, -60.0) + i * 6.0)
		if inside.has_point(at) and solids.push_out(at, e.def.radius * 1.3).distance_to(at) < 1.0:
			return at
	return solids.push_out((p + Vector2(side * lands, -120.0)).clamp(inside.position, inside.end), e.def.radius)


## A foot comes down half a stride ahead, so it's as far behind when it lets go.
func _want(e: Enemy, i: int, vx: float) -> Vector2:
	return super(e, i, vx) + Vector2(signf(vx) * e.def.radius * stride * 0.5, 0)


## The ground there; or, with none in reach, any wall or ceiling it can hold on to.
func _footing(solids: Solids, from: Vector2) -> Vector2:
	var y: float = FoeKit.floor_y(solids, from, stand * 1.5)
	if not is_nan(y):
		return Vector2(from.x, y)
	var edge: Dictionary = solids.nearest_edge(from + Vector2(0, stand * 0.4), stand * 1.7)
	if not edge.is_empty():
		var at: Dictionary = solids.edge_point(edge)
		if not solids.has_point_fast((at.point as Vector2) + (at.normal as Vector2) * 16.0):
			return at.point
	return from + Vector2(0, stand)


func _shoulder(e: Enemy) -> Vector2:
	return e.position + Vector2(0, -e.def.radius * 0.7)


## Which way the cutting arm points now.
func _arm(e: Enemy) -> Vector2:
	var k: float = smoothstep(0.0, 1.0, float(e.state.get("swing", 0.0)))
	return e.aim.rotated(lerpf(FROM, TO, k) * float(e.state.get("hand", 1.0)))


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var hand: float = e.state.get("hand", 1.0)
	var swing: float = e.state.get("swing", 0.0)
	var flip: float = e.state.get("side", 1.0)
	var swung: float = FoeKit.trailing(e)  # (its head and its idle arm come round after it)
	var at: Vector2 = _shoulder(e) - e.position
	var cutting: bool = swing > 0.0
	if cutting:  # the cut: a flat sweep behind the blade
		var pts: PackedVector2Array = []
		var end: float = _arm(e).angle()
		var back: float = -hand * minf(1.7, (TO - FROM) * swing)
		for i: int in 13:
			pts.append(at + Vector2.from_angle(end + back * (1.0 - i / 12.0)) * blade)
		for i: int in 13:
			pts.append(at + Vector2.from_angle(end + back * i / 12.0) * blade * lerpf(0.55, 0.96, i / 12.0))
		FoeKit.poly(e, pts, Color("#ffe7a0"), 6.0)
	draw_legs(e, col, t)
	var rest: Vector2 = Vector2(FoeKit.trailing(e, 1.0) * 0.55, 0.85).normalized()
	_draw_scythe(e, at, rest.rotated(sin(t * 3.0) * 0.08), -flip, col.darkened(0.35))  # the arm that's waiting
	FoeKit.poly(e, [Vector2(-flip * r * 0.55, r * 0.75), Vector2(-flip * r * 1.0, -r * 0.2), Vector2(-flip * r * 0.55, -r * 1.25), Vector2(flip * r * 0.25, -r * 1.5),
		Vector2(flip * r * 0.75, -r * 0.7), Vector2(flip * r * 0.45, r * 0.75)], col, 4.0)  # a hunched body
	for i: int in 3:
		e.draw_line(Vector2(-flip * r * (0.8 - i * 0.1), -r * (0.05 - i * 0.25)), Vector2(flip * r * (0.5 - i * 0.05), -r * (0.2 - i * 0.25)), FoeKit.INK, 4.0)
	var head: Vector2 = Vector2(swung * r * 0.5, -r * (1.45 + 0.12 * (1.0 - minf(1.0, absf(swung)))))
	FoeKit.poly(e, [head + Vector2(-flip * r * 0.65, -r * 0.35), head + Vector2(flip * r * 0.1, -r * 0.55), head + Vector2(flip * r * 1.15, r * 0.3), head + Vector2(flip * r * 0.1, r * 0.4), head + Vector2(-flip * r * 0.5, r * 0.3)],
		FoeKit.CREAM.darkened(0.1) if e.flash <= 0.0 else Color.WHITE, 4.0)
	FoeKit.eye(e, head + Vector2(flip * r * 0.05, -r * 0.08), r * 0.24, e.aim, FoeKit.INK)
	var arm: Vector2 = _arm(e) if cutting or e.tell > 0.0 else rest.rotated(-flip * 0.7)
	if e.tell > 0.0:  # drawn back, further and further
		arm = rest.slerp(e.aim.rotated(FROM * hand), smoothstep(0.0, 1.0, e.tell)).normalized()
	_draw_scythe(e, at, arm, hand if cutting or e.tell > 0.0 else -flip, FoeKit.blink(col.darkened(0.15), e.tell))
	FoeKit.dizzy(e, r * 1.8, t)
	return true


## An arm along d with a hooked blade at its end, its edge toward `way`.
func _draw_scythe(e: Enemy, at: Vector2, d: Vector2, way: float, col: Color) -> void:
	var r: float = e.def.radius
	var s: Vector2 = d.orthogonal() * way
	var elbow: Vector2 = at + d * blade * 0.3 - s * blade * 0.1
	var wrist: Vector2 = at + d * blade * 0.55
	for bone: Array in [[at, elbow, r * 0.34], [elbow, wrist, r * 0.26]]:
		e.draw_line(bone[0], bone[1], FoeKit.INK, bone[2] + 7.0)
		e.draw_line(bone[0], bone[1], col, bone[2])
	FoeKit.poly(e, [wrist - d * r * 0.35 - s * r * 0.15, wrist + d * blade * 0.2 - s * r * 0.55, wrist + d * blade * 0.45 + s * r * 0.1,
		wrist + d * blade * 0.2 + s * r * 0.0, wrist + s * r * 0.3], Color("#ffe7a0") if e.flash <= 0.0 else Color.WHITE, 4.0)
	FoeKit.disc(e, elbow, r * 0.2, col, 3.0)
