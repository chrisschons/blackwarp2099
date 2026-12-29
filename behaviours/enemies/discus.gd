@tool
class_name DiscusBrain
extends EnemyBrain
## Carries a big round shield in front, and throws it: it cuts across the room, hangs spinning where it
## stops (at terrain, or as far as it goes), then flies back to its hand. While it's out, nothing covers
## its owner. The shield can be shot to pieces, in its hand or in the air (a Beast attack smashes it at once).
## Without it, it's furious: fast, one dash at you after another, each ending in a fan of shots.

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
## Damage the shield takes before it breaks, as a share of its owner's full health.
@export_range(0.05, 5, 0.05) var disc_health: float = 0.5
@export_group("Without it")
## Its speed is multiplied by this.
@export_range(1, 5, 0.1) var rage_speed: float = 2.4
@export_range(0, 10, 0.05, "suffix:s") var dash_every: float = 0.65
@export_range(0, 5, 0.05, "suffix:s") var dash_warn: float = 0.35
@export_range(0, 3000, 10, "suffix:px/s") var dash_speed: float = 980.0
@export_range(0, 5, 0.05, "suffix:s") var dash_time: float = 0.45
@export var shot: ProjectileDef
@export_range(1, 20, 1) var shots: int = 3
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 320.0


func guard(e: Enemy, dmg: float, n: Vector2, source: HitSource, status: bool) -> float:
	if e.state.has("disc") or e.state.get("broken", false):
		return dmg
	var through: float = FoeKit.shielded(e, dmg, n, source, stun, Vector2.from_angle(e.state.get("face", 0.0)), arc)
	if through <= 0.0 and not status:  # the shield took it
		_wear(e, dmg)
	return through


## What the shield has left (1: whole, 0: gone).
func _disc_left(e: Enemy) -> float:
	return clampf(1.0 - float(e.state.get("worn", 0.0)) / (e.max_hp * disc_health), 0.0, 1.0)


func _wear(e: Enemy, dmg: float) -> void:
	e.state.worn = float(e.state.get("worn", 0.0)) + dmg
	if _disc_left(e) <= 0.0:
		_smash(e, 0.5)


## The shield breaks, wherever it is, and its owner loses its temper.
func _smash(e: Enemy, stunned_for: float) -> void:
	var at: Vector2 = e.state.get("disc", e.position + e.aim * e.def.radius)
	e.state.broken = true
	e.state.stun = stunned_for
	_drop_disc(e)
	var combat: Combat = Combat.current
	combat.fx.sparks(at, FoeKit.CREAM, 18, 1.6)
	combat.fx.ring(at, disc_radius * 1.6, FoeKit.CREAM)
	combat.add_shake(6.0)
	Sfx.play(&"ice_shatter", at)


## It's not in the air any more.
func _drop_disc(e: Enemy) -> void:
	e.state.erase("disc")
	if is_instance_valid(e.state.get("part")):
		(e.state.part as Enemy).queue_free()
	e.state.erase("part")


## The disc in the air was hit.
func _on_disc_hit(part: EnemyPart, dmg: float, _n: Vector2, source: HitSource, _status: bool) -> float:
	var e: Enemy = part.whole
	if not e.state.has("disc"):
		return 0.0
	if source != null and source.breaks_shields:
		_smash(e, stun)
	else:
		_wear(e, dmg)
	return dmg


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
	if e.state.get("broken", false):
		_rage(e, combat, to, delta)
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
			e.state.disc = e.position + e.aim * e.def.radius
			e.state.part = EnemyPart.make(e, disc_radius, INF, _on_disc_hit)
			e.state.part.position = e.state.disc
			e.state.way = e.aim
			e.state.gone = 0.0
			e.state.hang = hang
			Sfx.play(&"beast_swipe", e.position)
	Motions.keep_distance(e, to, keep, speed, 3.0, 0.8, delta)
	Motions.separate(e, combat.enemies, e.def.radius * 4.0, 700.0, delta)
	Motions.cap(e, speed, 1.0)


## No shield left: it circles you fast, flashes, dashes through where you are and lets off a fan.
func _rage(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	if not e.state.has("mode"):
		e.state.mode = &"circle"
		e.state.t = 0.3
		Sfx.play(&"enrage", e.position)
	e.state.t -= delta
	var near: bool = to.length() < sight and not e.confused()
	if e.state.mode != &"dash":
		e.state.face = rotate_toward(e.state.face, to.angle(), 9.0 * delta)
	e.aim = Vector2.from_angle(e.state.face)
	match e.state.mode:
		&"circle":
			e.tell = 0.0
			if near:
				Motions.circle(e, to, 300.0, speed * rage_speed, 4.0, 4.0, delta)
			else:
				Motions.go_home(e, speed * rage_speed, 3.0, delta)
			Motions.separate(e, combat.enemies, e.def.radius * 4.0, 700.0, delta)
			Motions.cap(e, speed, rage_speed)
			if e.state.t <= 0.0 and near:
				e.state.mode = &"warn"
				e.state.t = dash_warn
		&"warn":
			e.tell = clampf(1.0 - e.state.t / dash_warn, 0.001, 1.0)
			Motions.brake(e, 8.0, delta)
			if e.state.t <= 0.0:
				e.tell = 0.0
				e.state.mode = &"dash"
				e.state.t = dash_time
				e.vel = e.aim * dash_speed
				Sfx.play(&"beast_swipe", e.position)
		&"dash":
			if e.vel.dot(e.aim) > 0.0:  # (it bounced off you: it stops there)
				e.vel = e.aim * dash_speed
			else:
				e.state.t = 0.0
			if e.state.t <= 0.0:
				var way: Vector2 = to.normalized()
				FoeKit.fan(e, shot, shots, 0.5, shot_speed, way, way * e.def.radius)
				e.state.mode = &"circle"
				e.state.t = dash_every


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
			_drop_disc(e)
			e.fire = every
			return
	e.state.disc = at
	if is_instance_valid(e.state.get("part")):
		(e.state.part as Enemy).position = at
	FoeKit.hurt_line(combat, at, at + Vector2(1, 0), disc_radius * 0.9)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var steel: Color = Color("#8d98a8")
	var left: float = _disc_left(e)
	var broken: bool = e.state.get("broken", false)
	if broken and e.flash <= 0.0:  # furious
		col = col.lerp(Color("#ff3b2e"), 0.75 + 0.2 * sin(t * 14.0))
	if e.state.get("mode", &"") == &"dash":
		var tail: Vector2 = -e.vel.limit_length(1.0)
		for s: float in [-0.7, 0.0, 0.7]:
			var from: Vector2 = tail.orthogonal() * s * r
			e.draw_line(from, from + tail * r * 3.4, FoeKit.INK, 9.0)
			e.draw_line(from, from + tail * r * 3.2, col, 4.0)
	if e.state.has("disc"):
		var at: Vector2 = (e.state.disc as Vector2) - e.position
		e.draw_dashed_line(Vector2.ZERO, at, Color(e.def.color, 0.5), 3.0, 14.0)
		for i: int in 8:  # blades round the rim
			var a: float = -t * 16.0 + TAU * i / 8.0
			FoeKit.poly(e, [at + Vector2.from_angle(a) * disc_radius * 0.75, at + Vector2.from_angle(a + 0.22) * disc_radius * 1.12, at + Vector2.from_angle(a + 0.5) * disc_radius * 0.75], FoeKit.CREAM, 3.0)
		var struck: bool = is_instance_valid(e.state.get("part")) and (e.state.part as Enemy).flash > 0.0
		FoeKit.disc(e, at, disc_radius * 0.82, Color.WHITE if struck else steel.lerp(Color("#e0563f"), 1.0 - left), 5.0)
		for i: int in roundi((1.0 - left) * 7.0):  # cracks, more as it wears
			var a: float = -t * 16.0 + i * 2.4
			e.draw_polyline([at + Vector2.from_angle(a) * disc_radius * 0.8, at + Vector2.from_angle(a + 0.25) * disc_radius * 0.55, at + Vector2.from_angle(a - 0.1) * disc_radius * 0.3], FoeKit.INK, 5.0)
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
	if not e.state.has("disc") and not broken:  # the shield, edge on
		var hit: float = clampf(float(e.state.get("block", 0.0)) / 0.12, 0.0, 1.0)
		var pts: PackedVector2Array = []
		for i: int in 11:
			pts.append(Vector2.from_angle(lerpf(-arc, arc, i / 10.0)) * r * 1.6 - Vector2(r * 0.1 + back, 0))
		for i: int in 11:
			pts.append(Vector2.from_angle(lerpf(arc, -arc, i / 10.0)) * r * 1.2 - Vector2(r * 0.1 + back, 0))
		FoeKit.poly(e, pts, steel.lerp(Color("#e0563f"), 1.0 - left).lerp(Color.WHITE, hit), 4.0)
		for i: int in roundi((1.0 - left) * 7.0):
			var a: float = arc * (fmod(i * 0.62 + 0.2, 1.0) * 1.8 - 0.9)
			e.draw_line(Vector2.from_angle(a) * r * 1.6 - Vector2(r * 0.1 + back, 0), Vector2.from_angle(a + 0.12) * r * 1.25 - Vector2(r * 0.1 + back, 0), FoeKit.INK, 4.0)
		for i: int in 5:
			e.draw_circle(Vector2.from_angle(lerpf(-arc, arc, (i + 0.5) / 5.0)) * r * 1.4 - Vector2(r * 0.1 + back, 0), r * 0.08, Color("#ffd447"))
	e.draw_set_transform(Vector2.ZERO)
	if broken:
		FoeKit.draw_bubble(e, r * 1.3, t)  # (only the dizzy stars)
	return true
