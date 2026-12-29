@tool
class_name ClasperBrain
extends EnemyBrain
## A squid with two long arms. It spreads them either side of you, then claps them together: anything
## between them is hit and dragged in. Fly out past their tips, or round behind it.

@export_range(0, 1000, 10, "suffix:px") var keep: float = 300.0
@export_group("Clap")
@export_range(0, 20, 0.1, "suffix:s") var every: float = 2.6
@export_range(0, 5, 0.05, "suffix:s") var wind_up: float = 1.0
## From spread to shut.
@export_range(0.02, 2, 0.01, "suffix:s") var snap: float = 0.2
## Stays shut this long after, not moving.
@export_range(0, 5, 0.05, "suffix:s") var hold: float = 0.7
@export_range(0, 1500, 10, "suffix:px") var reach: float = 470.0
## How far each arm spreads to its side.
@export_range(0, 3, 0.05, "suffix:rad") var spread: float = 0.95
## Half an arm's thickness at its root.
@export_range(1, 60, 1, "suffix:px") var thick: float = 19.0
## Drags you in this fast, for this long.
@export_range(0, 2000, 10, "suffix:px/s") var drag: float = 520.0
@export_range(0, 2, 0.05, "suffix:s") var drag_time: float = 0.25
const JOINTS: int = 12


func draw_reach() -> float:
	return reach + 40.0


## An arm from its root at ZERO, `angle` to the side `s` (±1) of `face`, curling in toward its tip.
static func arm(face: float, s: float, angle: float, length: float, sway: float) -> PackedVector2Array:
	var out: PackedVector2Array = [Vector2.ZERO]
	for i: int in range(1, JOINTS + 1):
		var u: float = float(i) / JOINTS
		var a: float = face + s * angle * (1.35 - 0.6 * u) + s * sin(u * 7.0 - sway) * 0.07 * (1.0 - u * 0.5)
		out.append(Vector2.from_angle(a) * length * u)
	return out


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	if not e.state.has("face"):
		e.state.face = to.angle()
	var clap: float = e.state.get("clap", 0.0)
	if clap > 0.0:
		Motions.brake(e, 6.0, delta)
		e.state.clap = clap + delta
		if clap < snap:
			_grab(e, combat)
			if e.state.clap >= snap:
				var tip: Vector2 = e.position + Vector2.from_angle(e.state.face) * float(e.state.far) * 0.7
				combat.fx.sparks(tip, e.def.color, 10, 1.2)
				combat.add_shake(5.0)
				Sfx.play(&"beast_swipe", tip)
		elif e.state.clap >= snap + hold:
			e.state.clap = 0.0
			e.fire = every
		return
	var near: bool = to.length() < sight and not e.confused()
	if not near and e.tell <= 0.0:
		Motions.go_home(e, speed, 2.0, delta)
		Motions.cap(e, speed, 1.0)
		e.fire = maxf(e.fire, wind_up)
		return
	e.fire -= delta
	if e.fire < wind_up and (e.tell > 0.0 or to.length() < reach * 0.95):
		if e.tell <= 0.0:
			e.fire = wind_up
		e.tell = clampf(1.0 - e.fire / wind_up, 0.001, 1.0)
		if e.tell < 0.65:  # (then it's committed)
			e.state.face = rotate_toward(e.state.face, to.angle(), 3.0 * delta)
			e.state.far = FoeKit.beam_length(FoeKit.solids_of(e), e.position, Vector2.from_angle(e.state.face), reach)
		Motions.brake(e, 5.0, delta)
		if e.fire <= 0.0:
			e.tell = 0.0
			e.state.clap = 0.0001
		return
	e.fire = maxf(e.fire, wind_up * 0.5)
	e.state.face = rotate_toward(e.state.face, to.angle(), 3.0 * delta)
	Motions.keep_distance(e, to, keep, speed, 3.0, 0.5, delta)
	e.vel += Vector2(0, cos(e.clock * 2.0)) * 60.0 * delta
	Motions.separate(e, combat.enemies, e.def.radius * 6.0, 700.0, delta)
	Motions.cap(e, speed, 1.0)


## The arms as they are now (one each side), from its middle.
func arms(e: Enemy, t: float) -> Array[PackedVector2Array]:
	var face: float = e.state.get("face", 0.0)
	var far: float = e.state.get("far", reach)
	var clap: float = e.state.get("clap", 0.0)
	var angle: float = 0.5
	var length: float = far * 0.3
	if clap > 0.0:
		angle = lerpf(spread, 0.0, clampf(clap / snap, 0.0, 1.0))
		length = lerpf(far, far * 0.3, smoothstep(snap + hold * 0.5, snap + hold, clap))
		angle += 0.5 * smoothstep(snap + hold * 0.5, snap + hold, clap)
	elif e.tell > 0.0:
		var k: float = smoothstep(0.0, 0.6, e.tell)
		angle = lerpf(angle, spread, k) + 0.12 * smoothstep(0.8, 1.0, e.tell)
		length = lerpf(length, far, k)
	var out: Array[PackedVector2Array] = []
	for s: float in [-1.0, 1.0]:
		out.append(arm(face, s, angle, length, t * 5.0 + s))
	return out


func _grab(e: Enemy, combat: Combat) -> void:
	var p: Player = combat.player
	if p.hurt > 0.0 or p.dead:
		return
	for pts: PackedVector2Array in arms(e, combat.t):
		for i: int in pts.size() - 1:
			if FoeKit.hurt_line(combat, e.position + pts[i], e.position + pts[i + 1], lerpf(thick, 6.0, float(i) / JOINTS)):
				p.dash(drag_time, (e.position - p.position).normalized() * drag)
				return


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var face: float = e.state.get("face", 0.0)
	var dir: Vector2 = Vector2.from_angle(face)
	var skin: Color = col.darkened(0.18)
	if e.tell > 0.0:  # where they'll meet
		var far: float = e.state.get("far", reach)
		var wedge: PackedVector2Array = [Vector2.ZERO]
		for i: int in 9:
			wedge.append(Vector2.from_angle(face + spread * 0.75 * (i / 4.0 - 1.0)) * far)
		e.draw_colored_polygon(wedge, Color(e.def.color, 0.05 + 0.15 * e.tell))
	for i: int in 5:  # short ones trailing behind
		var a: float = face + PI + (i - 2) * 0.42
		var pts: PackedVector2Array = []
		for j: int in 7:
			var u: float = j / 6.0
			pts.append(Vector2.from_angle(a + sin(t * 4.0 + i * 1.7 - u * 4.0) * 0.3 * u) * r * (0.5 + 1.25 * u))
		FoeKit.limb(e, pts, r * 0.2, 3.0, skin)
	for pts: PackedVector2Array in arms(e, t):
		FoeKit.limb(e, pts, thick, 6.0, skin.lerp(FoeKit.blink(skin, e.tell), 0.45), 4.0)
		for i: int in range(3, JOINTS):  # suckers
			e.draw_circle(pts[i], lerpf(thick, 6.0, float(i) / JOINTS) * 0.42, FoeKit.CREAM)
	var hood: PackedVector2Array = []  # a pointed hood, away from you
	for i: int in 15:
		var a: float = TAU * i / 15.0
		var back: float = maxf(0.0, -cos(a))
		hood.append(Vector2.from_angle(face + a) * r * (0.92 + 0.5 * pow(back, 6.0)))
	FoeKit.poly(e, hood, FoeKit.blink(col, e.tell), 4.0)
	var side: Vector2 = dir.orthogonal()
	for s: float in [-1.0, 1.0]:
		FoeKit.eye(e, dir * r * 0.3 + side * s * r * 0.42, r * 0.27, dir)
	FoeKit.poly(e, [dir * r * 0.95 + side * r * 0.16, dir * r * 1.1, dir * r * 0.95 - side * r * 0.16, dir * r * 0.72], FoeKit.INK, 3.0)
	return true
