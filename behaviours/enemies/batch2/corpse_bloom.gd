@tool
class_name CorpseBloomBrain
extends CycleBrain
## The Overgrowth. A huge flat flower that smells of meat, with a pit in the middle. It breathes out stink in rings; then the pit opens and
## it's you it wants: anyone in front is drawn in and has to mash back out. Its petals take most of a hit; the pit doesn't.

@export_range(0, 1, 0.05) var petals_take: float = 0.45
@export_range(0, 2000, 10, "suffix:px/s") var pull: float = 250.0
@export_range(0, 2000, 10, "suffix:px") var reach: float = 520.0
@export_range(0, 20, 0.1, "suffix:s") var gapes: float = 2.4
@export_range(1, 60, 1) var presses: int = 10


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, _status: bool) -> float:
	return dmg if busy(e) else dmg * petals_take


func draw_reach() -> float:
	return reach


func begin(e: Enemy, _combat: Combat, _to: Vector2) -> float:
	e.state.n = int(e.state.get("n", 0)) + 1
	if e.state.n % 2 == 1:
		var up: float = FoeArt.up_of(e).angle()
		for i: int in 7:
			FoeHazard.leave(e, FoeHazard.Kind.CLOUD, e.position, 56.0, 3.4, Color("#a8c04a"), { "vel": Vector2.from_angle(up + (i - 3) * 0.42) * (430.0 if i % 2 == 0 else 270.0), "arm": 0.45 })
		return 0.0
	Sfx.play(&"charge", e.position)
	return gapes


func act(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	var p: Player = combat.player
	if e.state.get("has", false):
		if not p.grip.held_by(e):
			stop(e)
			return
		e.state.act = 0.5
		p.position = e.position + FoeArt.up_of(e) * e.def.radius * 0.5
		p.velocity = Vector2.ZERO
		if fmod(e.clock, 1.2) < delta:
			combat.hurt_player(FoeArt.up_of(e))
		return
	FoeKit.suck(combat, e.position, pull, reach, clampf(since(e) * 2.0, 0.0, 1.0), delta)
	if to.length() < e.def.radius * 1.1 and HeldLook.grab(e, HeldLook.Kind.VINES, presses, 4.5, FoeArt.FLESH):
		e.state.has = true


func done(e: Enemy, combat: Combat) -> void:
	if e.state.get("has", false):
		if combat.player.grip.held_by(e):
			combat.player.grip.let_go()
		combat.player.dash(0.25, FoeArt.up_of(e) * 900.0)
	e.state.has = false


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var up: Vector2 = FoeArt.up_of(e)
	var open: float = 1.0 if busy(e) else e.tell * 0.5
	if busy(e):
		for i: int in 14:
			var u: float = fposmod(i * 0.618 - t * 1.3, 1.0)
			var d: Vector2 = up.rotated((fmod(i * 0.73, 1.0) - 0.5) * 2.6)
			e.draw_line(d * reach * u, d * (reach * u + 34.0), Color(FoeKit.CREAM, (1.0 - u) * 0.8), 4.0)
	e.draw_set_transform(Vector2.ZERO, up.angle() + PI / 2.0, Vector2(1.0, 0.62))
	for ring: int in 2:
		for i: int in 5:
			var a: float = TAU * (i + 0.5 * ring) / 5.0 - PI / 2.0
			var at: Vector2 = Vector2.from_angle(a) * r * (0.9 if ring == 0 else 0.6)
			FoeKit.disc(e, at * (1.0 + 0.15 * open), r * (0.66 if ring == 0 else 0.5), FoeKit.blink(col.darkened(0.2 * (1 - ring)), e.tell), 5.0)
			for j: int in 4:
				e.draw_circle(at + Vector2.from_angle(j * 1.8 + i) * r * 0.3, r * 0.08, FoeKit.CREAM)
	FoeKit.disc(e, Vector2.ZERO, r * (0.55 + 0.25 * open), Color("#ff9a5a"), 5.0)
	FoeKit.disc(e, Vector2.ZERO, r * (0.32 + 0.33 * open), Color("#3a0d1e"), 5.0)
	for i: int in 9:
		var d: Vector2 = Vector2.from_angle(TAU * i / 9.0 + t * 0.3)
		var rim: float = r * (0.32 + 0.33 * open)
		FoeKit.poly(e, [d.rotated(-0.2) * rim, d * rim * 0.55, d.rotated(0.2) * rim], FoeKit.CREAM, 2.0)
	e.draw_set_transform(Vector2.ZERO)
	return true
