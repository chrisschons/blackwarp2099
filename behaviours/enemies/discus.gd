@tool
class_name DiscusBrain
extends EnemyBrain
## Carries a big round shield in front, and throws it: it cuts across the room, hangs spinning where it
## stops (at terrain, or as far as it goes), then flies back to its hand. While it's out, nothing covers
## its owner. A heavy on the shield smashes it for good; then it fires small fans of shots.

@export_range(0, 10, 0.05, "suffix:rad/s") var turn: float = 1.8
@export_range(0, 3.2, 0.05, "suffix:rad") var arc: float = 1.2
@export_range(0, 5, 0.1, "suffix:s") var stun: float = 1.8
@export_range(0, 1000, 10, "suffix:px") var keep: float = 420.0
@export_group("Throw")
@export_range(0, 20, 0.1, "suffix:s") var every: float = 2.6
@export_range(0, 5, 0.05, "suffix:s") var wind_up: float = 0.75
@export_range(0, 3000, 10, "suffix:px/s") var throw_speed: float = 640.0
@export_range(0, 3000, 10, "suffix:px") var reach: float = 760.0
@export_range(1, 300, 1, "suffix:px") var disc_radius: float = 66.0
@export_range(0, 5, 0.05, "suffix:s") var hang: float = 0.7
@export_group("Without it")
@export var shot: ProjectileDef
@export_range(1, 20, 1) var shots: int = 3
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 320.0


func guard(e: Enemy, dmg: float, n: Vector2, source: HitSource, _status: bool) -> float:
	if e.state.has("disc"):
		return dmg
	return FoeKit.shielded(e, dmg, n, source, stun, Vector2.from_angle(e.state.get("face", 0.0)), arc)


func draw_reach() -> float:
	return reach + disc_radius


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	if not e.state.has("face"):
		e.state.face = to.angle()
	if e.state.has("disc"):
		_fly(e, combat, delta)
	if FoeKit.stunned(e, delta):
		Motions.brake(e, 6.0, delta)
		e.tell = 0.0
		e.fire = wind_up + 0.6
		return
	var committed: bool = e.tell > 0.65
	if not committed:
		e.state.face = rotate_toward(e.state.face, to.angle(), turn * delta * (2.0 if e.tell > 0.0 else 1.0))
	e.aim = Vector2.from_angle(e.state.face)
	if (to.length() > sight or e.confused()) and e.tell <= 0.0:
		Motions.go_home(e, speed, 2.0, delta)
		Motions.cap(e, speed, 1.0)
		e.fire = maxf(e.fire, wind_up + 0.3)
		return
	if not e.state.has("disc"):
		e.fire -= delta
		if e.fire < wind_up:
			e.tell = clampf(1.0 - e.fire / wind_up, 0.001, 1.0)
			Motions.brake(e, 4.0, delta)
		if e.fire <= 0.0:
			e.tell = 0.0
			e.fire = every
			if e.state.get("broken", false):
				FoeKit.fan(e, shot, shots, 0.5, shot_speed, e.aim, e.aim * e.def.radius)
			else:
				e.state.disc = e.position + e.aim * e.def.radius
				e.state.way = e.aim
				e.state.gone = 0.0
				e.state.hang = hang
				Sfx.play(&"heavy_swipe", e.position)
	Motions.keep_distance(e, to, keep, speed, 3.0, 0.8, delta)
	Motions.separate(e, combat.enemies, e.def.radius * 4.0, 700.0, delta)
	Motions.cap(e, speed, 1.0)


func _fly(e: Enemy, combat: Combat, delta: float) -> void:
	var at: Vector2 = e.state.disc
	if e.state.gone < reach:  # out
		var solids: Solids = FoeKit.solids_of(e)
		var next: Vector2 = at + (e.state.way as Vector2) * throw_speed * delta
		e.state.gone += throw_speed * delta
		if solids != null and solids.has_point_fast(next + (e.state.way as Vector2) * disc_radius * 0.6):
			e.state.gone = reach
			combat.fx.sparks(next + (e.state.way as Vector2) * disc_radius * 0.6, FoeKit.CREAM, 8, 1.2)
			combat.add_shake(3.0)
		else:
			at = next
	elif e.state.hang > 0.0:
		e.state.hang -= delta
	else:  # back to its hand, through anything
		at = at.move_toward(e.position, throw_speed * 1.1 * delta)
		if at.distance_to(e.position) < e.def.radius:
			e.state.erase("disc")
			e.fire = every
			return
	e.state.disc = at
	FoeKit.hurt_line(combat, at, at + Vector2(1, 0), disc_radius * 0.9)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var steel: Color = Color("#8d98a8")
	if e.state.has("disc"):
		var at: Vector2 = (e.state.disc as Vector2) - e.position
		e.draw_dashed_line(Vector2.ZERO, at, Color(e.def.color, 0.5), 3.0, 14.0)
		for i: int in 8:  # blades round the rim
			var a: float = -t * 16.0 + TAU * i / 8.0
			FoeKit.poly(e, [at + Vector2.from_angle(a) * disc_radius * 0.75, at + Vector2.from_angle(a + 0.22) * disc_radius * 1.12, at + Vector2.from_angle(a + 0.5) * disc_radius * 0.75], FoeKit.CREAM, 3.0)
		FoeKit.disc(e, at, disc_radius * 0.82, steel, 5.0)
		e.draw_arc(at, disc_radius * 0.55, -t * 16.0, -t * 16.0 + 4.4, 18, Color("#ffd447"), 6.0)
		FoeKit.disc(e, at, disc_radius * 0.22, e.def.color, 4.0)
	var back: float = e.tell * r * 0.45
	e.draw_set_transform(Vector2.ZERO, e.state.get("face", 0.0))
	for s: float in [-1.0, 1.0]:  # shoulders and arms
		FoeKit.disc(e, Vector2(-r * 0.1, s * r * 0.8), r * 0.38, col.darkened(0.3), 4.0)
		var hand: Vector2 = Vector2(r * 0.75 - back, s * r * 0.45)
		e.draw_line(Vector2(0, s * r * 0.8), hand, FoeKit.INK, r * 0.34)
		e.draw_line(Vector2(0, s * r * 0.8), hand, col.darkened(0.15), r * 0.18)
	FoeKit.disc(e, Vector2(-r * 0.05, 0), r * 0.78, FoeKit.blink(col, e.tell), 4.0)
	FoeKit.eye(e, Vector2(r * 0.25, 0), r * 0.34, Vector2.RIGHT, FoeKit.INK)
	if not e.state.has("disc") and not e.state.get("broken", false):  # the shield, edge on
		var hit: float = clampf(float(e.state.get("block", 0.0)) / 0.12, 0.0, 1.0)
		var pts: PackedVector2Array = []
		for i: int in 11:
			pts.append(Vector2.from_angle(lerpf(-arc, arc, i / 10.0)) * r * 1.6 - Vector2(r * 0.1 + back, 0))
		for i: int in 11:
			pts.append(Vector2.from_angle(lerpf(arc, -arc, i / 10.0)) * r * 1.2 - Vector2(r * 0.1 + back, 0))
		FoeKit.poly(e, pts, steel.lerp(Color.WHITE, hit), 4.0)
		for i: int in 5:
			e.draw_circle(Vector2.from_angle(lerpf(-arc, arc, (i + 0.5) / 5.0)) * r * 1.4 - Vector2(r * 0.1 + back, 0), r * 0.08, Color("#ffd447"))
	e.draw_set_transform(Vector2.ZERO)
	if e.state.get("broken", false):
		FoeKit.draw_bubble(e, r * 1.3, t)  # (only the dizzy stars)
	return true
