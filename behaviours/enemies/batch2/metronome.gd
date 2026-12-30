@tool
class_name MetronomeBrain
extends CycleBrain
## The Loud. A metronome that keeps time out loud: its arm swings, and at each end of the swing it ticks, a wave out to that
## side. Always the same beat, a little faster when it's hurt. Two sides, one tick each: be on the other.

@export_range(0.1, 5, 0.05, "suffix:s") var beat: float = 0.95
@export_range(0.1, 3.1, 0.05, "suffix:rad") var arc: float = 1.1


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	if e.confused():
		Motions.brake(e, 4.0, delta)
		return
	if to.length() > sight:
		Motions.go_home(e, speed, 2.0, delta)
		Motions.cap(e, speed, 1.0)
		return
	Motions.keep_distance(e, to, keep, speed, 2.0, 0.6, delta)
	Motions.separate(e, combat.enemies, e.def.radius * 7.0, 700.0, delta)
	Motions.cap(e, speed, 1.0)
	var was: float = e.state.get("t", 0.0)
	var now: float = was + delta / (beat * lerpf(0.6, 1.0, e.hp / e.max_hp))
	e.state.t = now
	e.tell = maxf(0.001, fmod(now, 1.0) - 0.6) / 0.4 if fmod(now, 1.0) > 0.6 else 0.0
	if floori(now) != floori(was):
		var s: float = 1.0 if floori(now) % 2 == 0 else -1.0
		SonicWave.sing(e, e.position, 0.0 if s > 0.0 else PI, arc, 400.0, 600.0, e.def.color if s > 0.0 else FoeKit.CREAM, { "r": e.def.radius, "lines": 2, "thick": 7.0 })
		Sfx.play(&"block", e.position)


func draw(e: Enemy, col: Color, _ink: Color, _t: float) -> bool:
	var r: float = e.def.radius
	FoeKit.poly(e, [Vector2(-0.4, -1.2) * r, Vector2(0.4, -1.2) * r, Vector2(0.95, 1.0) * r, Vector2(-0.95, 1.0) * r], col, 4.0)
	FoeKit.poly(e, [Vector2(-0.24, -1.0) * r, Vector2(0.24, -1.0) * r, Vector2(0.52, 0.45) * r, Vector2(-0.52, 0.45) * r], FoeKit.CREAM, 3.0)
	for i: int in 5:
		e.draw_line(Vector2(-0.12, -0.8 + i * 0.25) * r, Vector2(0.12, -0.8 + i * 0.25) * r, FoeKit.INK, 2.0)
	FoeArt.box(e, Vector2(0, r * 1.08), Vector2(1.1, 0.16) * r, col.darkened(0.4))
	var a: float = -PI / 2.0 - 0.8 * cos(float(e.state.get("t", 0.0)) * PI)
	var tip: Vector2 = Vector2(0, r * 0.6) + Vector2.from_angle(a) * r * 2.1
	e.draw_line(Vector2(0, r * 0.6), tip, FoeKit.INK, 8.0)
	e.draw_line(Vector2(0, r * 0.6), tip, FoeArt.STEEL_LIGHT, 4.0)
	FoeKit.disc(e, Vector2(0, r * 0.6).lerp(tip, 0.72), r * 0.26, FoeKit.blink(Color("#ff4f5e"), e.tell), 3.0)
	for s: float in [-1.0, 1.0]:
		FoeKit.eye(e, Vector2(s * r * 0.36, r * 0.74), r * 0.2, Vector2.from_angle(a))
	return true
