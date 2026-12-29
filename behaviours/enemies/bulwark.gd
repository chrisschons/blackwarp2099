@tool
class_name BulwarkBrain
extends EnemyBrain
## Carries a big shield in front and keeps turning it toward you, slowly enough to get round. Hits on
## the shield do nothing (a Beast attack smashes it for good); its back is open. It lowers its gun over the
## shield and lets off fast bursts.

@export_range(0, 10, 0.05, "suffix:rad/s") var turn: float = 1.5
@export_range(0, 3.2, 0.05, "suffix:rad") var arc: float = 1.15
@export_range(0, 5, 0.1, "suffix:s") var stun: float = 1.6
@export_range(0, 1000, 10, "suffix:px") var keep: float = 380.0
@export_group("Bursts")
@export var shot: ProjectileDef
@export_range(0, 10, 0.1, "suffix:s") var every: float = 2.4
@export_range(0, 3, 0.05, "suffix:s") var wind_up: float = 0.5
@export_range(1, 40, 1) var burst: int = 8
@export_range(0, 1, 0.01, "suffix:s") var gap: float = 0.07
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 520.0
@export_range(0, 1, 0.01, "suffix:rad") var spread: float = 0.1


func guard(e: Enemy, dmg: float, n: Vector2, source: HitSource, _status: bool) -> float:
	return FoeKit.shielded(e, dmg, n, source, stun, Vector2.from_angle(e.state.get("face", 0.0)), arc)


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	if not e.state.has("face"):
		e.state.face = to.angle()
	if FoeKit.stunned(e, delta):
		Motions.brake(e, 6.0, delta)
		e.tell = 0.0
		e.state.left = 0
		e.fire = 0.9
		return
	e.state.face = rotate_toward(e.state.face, to.angle(), turn * delta)
	e.aim = Vector2.from_angle(e.state.face)
	if to.length() > sight or e.confused():
		Motions.go_home(e, speed, 2.0, delta)
		Motions.cap(e, speed, 1.0)
		e.tell = 0.0
		e.fire = maxf(e.fire, wind_up + 0.4)
		return
	e.fire -= delta
	var left: int = e.state.get("left", 0)
	e.tell = 1.0 - maxf(0.0, e.fire) / wind_up if left == 0 and e.fire < wind_up else 0.0
	if e.fire <= 0.0:
		if left == 0:
			left = burst
		e.shoot(shot, e.aim.rotated(randf_range(-spread, spread)) * shot_speed, e.aim * e.def.radius * 1.5)
		left -= 1
		e.fire = gap if left > 0 else every
		e.state.left = left
		e.state.kick = 1.0
	e.state.kick = float(e.state.get("kick", 0.0)) * exp(-delta * 18.0)
	Motions.keep_distance(e, to, keep, speed, 3.0, 0.7, delta)
	Motions.separate(e, combat.enemies, e.def.radius * 3.0, 700.0, delta)
	Motions.cap(e, speed, 1.0)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var kick: float = float(e.state.get("kick", 0.0)) * 5.0
	e.draw_set_transform(Vector2.ZERO, e.state.get("face", 0.0))
	for s: float in [-1.0, 1.0]:  # jet pack
		FoeKit.poly(e, [Vector2(-r * 1.25, s * r * 0.25), Vector2(-r * 0.5, s * r * 0.2), Vector2(-r * 0.5, s * r * 0.75), Vector2(-r * 1.25, s * r * 0.65)], col.darkened(0.4))
		e.draw_line(Vector2(-r * 1.25, s * r * 0.45), Vector2(-r * (1.6 + 0.2 * sin(t * 40.0 + s)), s * r * 0.45), Color("#ffb03c"), r * 0.22)
	FoeKit.disc(e, Vector2.ZERO, r * 0.85, col, 3.0)
	FoeKit.eye(e, Vector2(r * 0.3, 0), r * 0.3, Vector2.RIGHT, FoeKit.INK)
	e.draw_rect(Rect2(r * 0.1 - kick, -r * 0.95, r * 1.6, r * 0.34), Color.WHITE if e.tell > 0.0 and int(t * 20.0) % 2 == 0 else FoeKit.INK)
	if e.state.get("broken", false):
		FoeKit.poly(e, [Vector2(r * 1.0, -r * 0.2), Vector2(r * 1.25, -r * 0.05), Vector2(r * 1.1, r * 0.3), Vector2(r * 0.9, r * 0.25)], Color("#8d98a8"))
	else:
		var hit: float = clampf(float(e.state.get("block", 0.0)) / 0.12, 0.0, 1.0)
		var pts: PackedVector2Array = []
		for i: int in 9:
			pts.append(Vector2.from_angle(lerpf(-arc, arc, i / 8.0)) * r * 1.55 + Vector2(-r * 0.12, 0))
		for i: int in 9:
			pts.append(Vector2.from_angle(lerpf(arc, -arc, i / 8.0)) * r * 1.22 + Vector2(-r * 0.12, 0))
		FoeKit.poly(e, pts, Color("#8d98a8").lerp(Color.WHITE, hit), 3.0)
		e.draw_line(Vector2(r * 1.26, -r * 0.5), Vector2(r * 1.26, r * 0.5), Color("#ffd447"), r * 0.1)
	e.draw_set_transform(Vector2.ZERO)
	return true
