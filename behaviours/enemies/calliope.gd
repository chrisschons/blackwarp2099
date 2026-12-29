@tool
class_name CalliopeBrain
extends StriderBrain
## A low, wide walker on six legs (one from each side steps at a time) with a row of organ pipes on its back. The pipes fan out toward you, thin
## lines show where, and they all fire at once; then again with every beam moved into the gaps, and
## again. Stand between the beams, then move across. Its leg joints are its weak spot, like the Strider's.
## (`width`, `reach`, `every` and `keep` are used; the rest of the Strider's laser and turret isn't.)

@export_group("Pipes")
@export_range(1, 12, 1) var pipes: int = 5
## Between two beams.
@export_range(0.02, 1.5, 0.01, "suffix:rad") var apart: float = 0.3
@export_range(1, 10, 1) var volleys: int = 3
@export_range(0, 5, 0.05, "suffix:s") var wind_up: float = 1.0
## The same for the volleys after the first.
@export_range(0, 5, 0.05, "suffix:s") var again: float = 0.65
@export_range(0, 5, 0.05, "suffix:s") var blow: float = 0.4
## The most the fan leans from straight up.
@export_range(0, 3.1, 0.05, "suffix:rad") var lean: float = 1.35
const NOTE: Color = Color("#c77dff")


## The way beam i goes in volley v of a fan about `mid`: every other volley sits in the gaps.
func beam_angle(i: int, v: int, mid: float) -> float:
	return mid + (i - (pipes - 1) * 0.5 + (0.5 if v % 2 == 1 else 0.0)) * apart


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	if solids == null:
		return
	if stunned(e, solids, delta):
		e.state.erase("volley")
		e.state.blowing = 0.0
		e.fire = maxf(e.fire, 0.8)
		return
	var to: Vector2 = combat.player.position - _bellows(e)
	var close: bool = to.length() < sight and not e.confused()
	var want: float = clampf(angle_difference(-PI / 2.0, to.angle()), -lean, lean)
	var vx: float = 0.0
	e.tell = 0.0
	if e.state.has("volley"):
		_play(e, combat, solids, want, delta)
	else:
		e.state.mid = move_toward(float(e.state.get("mid", 0.0)), want, 2.0 * delta)
		e.fire -= delta if close else 0.0
		if e.fire <= 0.0 and close:
			e.state.volley = 0
			e.state.t = 0.0
			e.state.blowing = 0.0
		elif close:
			if absf(to.x) > keep + 60.0:
				vx = signf(to.x) * speed
			elif absf(to.x) < keep - 140.0:
				vx = -signf(to.x) * speed * 0.7
	_walk(e, solids, vx, e.def.radius, delta)


func _play(e: Enemy, combat: Combat, solids: Solids, want: float, delta: float) -> void:
	var blowing: float = e.state.blowing
	var v: int = e.state.volley
	if blowing <= 0.0:
		var wait: float = wind_up if v == 0 else again
		e.state.t = float(e.state.t) + delta
		e.tell = clampf(float(e.state.t) / wait, 0.001, 1.0)
		if v == 0 and e.tell < 0.6:  # (then it's set, for every volley)
			e.state.mid = move_toward(e.state.mid, want, 2.5 * delta)
		_measure(e, solids)
		if e.state.t >= wait:
			e.tell = 0.0
			e.state.blowing = blow
			Sfx.play(&"release_full", e.position)
		return
	e.state.blowing = blowing - delta
	combat.add_shake(1.0)
	for i: int in pipes:
		var d: Vector2 = Vector2.from_angle(beam_angle(i, v, float(e.state.mid) - PI / 2.0))
		if FoeKit.hurt_line(combat, _bellows(e) + d * e.def.radius, _bellows(e) + d * float(e.state.lens[i]), width * 0.5):
			break
	if e.state.blowing <= 0.0:
		e.state.t = 0.0
		if v + 1 < volleys:
			e.state.volley = v + 1
		else:
			e.state.erase("volley")
			e.fire = every


func _measure(e: Enemy, solids: Solids) -> void:
	var lens: PackedFloat32Array = []
	for i: int in pipes:
		var d: Vector2 = Vector2.from_angle(beam_angle(i, e.state.volley, float(e.state.mid) - PI / 2.0))
		lens.append(FoeKit.beam_length(solids, _bellows(e), d, reach))
	e.state.lens = lens


## Where the pipes meet.
func _bellows(e: Enemy) -> Vector2:
	return e.position + Vector2(0, -e.def.radius * 0.25)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var at: Vector2 = _bellows(e) - e.position
	var v: int = e.state.get("volley", 0)
	var mid: float = float(e.state.get("mid", 0.0)) - PI / 2.0
	var lens: PackedFloat32Array = e.state.get("lens", PackedFloat32Array())
	var blowing: float = e.state.get("blowing", 0.0) if e.state.has("volley") else 0.0
	draw_legs(e, col, t)
	for i: int in pipes:
		var d: Vector2 = Vector2.from_angle(beam_angle(i, v, mid))
		if i < lens.size() and lens[i] > r:
			if e.tell > 0.0:
				e.draw_line(at + d * r, at + d * lens[i], Color(FoeKit.INK, 0.35 + 0.5 * e.tell), 7.0)
				e.draw_line(at + d * r, at + d * lens[i], Color(NOTE, 0.5 + 0.5 * e.tell), 3.0)
			elif blowing > 0.0:
				var w: float = width * minf(1.0, minf((blow - blowing) * 20.0 + 0.3, blowing * 12.0))
				for band: Array in [[w + 10.0, FoeKit.INK, 5.0], [w, NOTE, 0.0], [w * 0.4, Color.WHITE, 0.0]]:
					e.draw_line(at + d * r, at + d * (lens[i] + band[2]), band[1], band[0])
		var long: float = r * (1.75 - 0.22 * absf(i - (pipes - 1) * 0.5) + (0.14 if blowing > 0.0 else -0.18 * e.tell))
		var side: Vector2 = d.orthogonal() * r
		FoeKit.poly(e, [at + side * 0.13, at + d * long + side * 0.17, at + d * long - side * 0.17, at - side * 0.13], FoeKit.blink(FoeKit.CREAM.darkened(0.15), e.tell), 4.0)
		FoeKit.poly(e, [at + d * long * 0.92 + side * 0.24, at + d * long * 1.06 + side * 0.24, at + d * long * 1.06 - side * 0.24, at + d * long * 0.92 - side * 0.24], NOTE.lerp(Color.WHITE, e.tell), 3.0)
	FoeKit.poly(e, [Vector2(-r * 2.0, 0), Vector2(-r * 1.6, -r * 0.42), Vector2(r * 1.6, -r * 0.42), Vector2(r * 2.0, 0),
		Vector2(r * 1.5, r * 0.55), Vector2(-r * 1.5, r * 0.55)], col, 4.0)  # a long flat hull
	for i: int in 9:  # its keys
		var x: float = (i - 4) * r * 0.32
		e.draw_line(Vector2(x, -r * 0.05), Vector2(x, r * 0.32), FoeKit.INK, 9.0)
		e.draw_line(Vector2(x, -r * 0.02), Vector2(x, r * 0.28), FoeKit.CREAM if (i + int(t * 6.0)) % 3 != 0 or e.tell <= 0.0 else NOTE, 5.0)
	var look: Vector2 = (Combat.current.player.position - e.position).normalized() if Combat.current != null else Vector2.UP
	for s: float in [-1.0, 1.0]:
		FoeKit.eye(e, Vector2(s * r * 1.62, -r * 0.02), r * 0.24, look, FoeKit.INK)
	FoeKit.dizzy(e, r * 1.8, t)
	return true
