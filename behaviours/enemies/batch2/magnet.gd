@tool
class_name MagnetBrain
extends CycleBrain
## The Odd. A horseshoe magnet that can't make up its mind. Red: it drags you in, and its teeth are out. Blue: it throws you off, and your shots with you. The lines
## in the air show which way and how hard.

@export_range(0, 2000, 10, "suffix:px") var reach: float = 520.0
@export_range(0, 2000, 10, "suffix:px/s") var pull: float = 270.0
@export_range(0.5, 20, 0.1, "suffix:s") var turns_every: float = 2.6
const RED: Color = Color("#ff4f5e")
const BLUE: Color = Color("#4f8dff")


func draw_reach() -> float:
	return reach


## −1 to 1: pushing or pulling, and how hard.
func pole(e: Enemy) -> float:
	return clampf(sin(e.clock * PI / turns_every) * 2.2, -1.0, 1.0)


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, _status: bool) -> float:
	return dmg if pole(e) > -0.3 else dmg * 0.25


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	FoeKit.turn_to(e, to.x, delta)
	Motions.keep_distance(e, to, keep, speed, 2.0, 0.7, delta)
	Motions.separate(e, combat.enemies, 420.0, 700.0, delta)
	Motions.cap(e, speed, 1.0)
	if to.length() > reach or e.confused():
		return
	var k: float = pole(e)
	if k > 0.0:
		FoeKit.suck(combat, e.position, pull, reach, k, delta)
	elif not combat.player.dashing() and not combat.player.fixed:
		combat.player.move_and_collide(to.normalized() * -k * pull * (1.0 - 0.5 * to.length() / reach) * delta)
	if k > 0.5 and to.length() < e.def.radius * 1.3:
		combat.hurt_player(to.normalized())


func draw(e: Enemy, _col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var k: float = pole(e)
	var s: float = e.state.get("side", 1.0)
	var c: Color = RED if k > 0.0 else BLUE
	for i: int in 6:  # field lines, running in or out
		var a: float = (0.0 if s > 0.0 else PI) + (i - 2.5) * 0.42
		var line: PackedVector2Array = []
		for j: int in 12:
			var u: float = j / 11.0
			line.append(Vector2.from_angle(a + (i - 2.5) * 0.35 * sin(u * PI)) * lerpf(r, reach, u))
		e.draw_polyline(line, Color(c, 0.45 * absf(k)), 3.0)
		var g: float = fposmod(t * 1.4 * -signf(k) + i * 0.31, 1.0)
		var at: Vector2 = line[int(g * 11.0)]
		FoeKit.disc(e, at, 6.0, Color(c.lightened(0.4), 1.0), 3.0)
	var arc: PackedVector2Array = []
	for i: int in 13:
		arc.append(Vector2(-cos(lerpf(-PI / 2.0, PI / 2.0, i / 12.0)) * s, sin(lerpf(-PI / 2.0, PI / 2.0, i / 12.0))) * r * 0.85)
	arc.insert(0, Vector2(1.0 * s, -0.85) * r)
	arc.append(Vector2(1.0 * s, 0.85) * r)
	e.draw_polyline(arc, FoeKit.INK, r * 0.62 + 8.0)
	e.draw_polyline(arc, c.lerp(Color.WHITE, clampf(e.flash * 14.0, 0.0, 1.0)), r * 0.62)
	for y: float in [-0.85, 0.85]:
		FoeArt.box(e, Vector2(1.15 * s, y) * r, Vector2(0.22, 0.34) * r, FoeKit.CREAM, 0.0, 4.0)
		if k > 0.2:  # teeth
			for j: int in 2:
				FoeKit.poly(e, [Vector2((0.95 + 0.24 * j) * s, y * 0.62) * r, Vector2((1.2 + 0.24 * j) * s, y * 0.62) * r, Vector2((1.07 + 0.24 * j) * s, y * (0.62 - 0.4 * k)) * r], FoeKit.CREAM, 2.0)
	FoeKit.eye(e, Vector2(-0.85 * s, 0) * r, r * 0.3, Vector2(s, 0), FoeKit.INK)
	return true
