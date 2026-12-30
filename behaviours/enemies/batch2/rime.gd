@tool
class_name RimeBrain
extends CycleBrain
## The Cold. A skater that never stops: it curves round you, and the air freezes behind it into spikes. It'll fence you in if you let it.

@export_range(10, 300, 1, "suffix:px") var apart: float = 58.0
@export_range(0.1, 20, 0.1, "suffix:s") var lasts: float = 3.0


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	if to.length() > sight or e.confused():
		Motions.go_home(e, speed, 3.0, delta)
		Motions.cap(e, speed, 0.7)
		return
	Motions.circle(e, to, keep * (0.75 + 0.35 * sin(e.clock * 0.7)), speed, 4.0, 5.0, delta)
	Motions.separate(e, combat.enemies, 160.0, 900.0, delta)
	Motions.cap(e, speed, 1.0)
	var last: Vector2 = e.state.get("last", e.position)
	if not e.state.has("last") or last.distance_to(e.position) > apart:
		e.state.last = e.position
		FoeHazard.leave(e, FoeHazard.Kind.ICE, e.position, 25.0, lasts, FoeArt.ICE, { "arm": 0.55 })
	FoeKit.turn_to(e, e.vel.x, delta)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	var lean: float = clampf(e.vel.x * 0.0008, -0.4, 0.4)
	e.draw_set_transform(Vector2.ZERO, lean)
	var kick: float = sin(t * 6.0)
	for leg: float in [-1.0, 1.0]:
		var foot: Vector2 = Vector2(s * leg * kick * 0.95 - 0.1 * s, 1.45 - 0.3 * maxf(0.0, -leg * kick)) * r
		FoeKit.limb(e, [Vector2(0, 0.4) * r, foot * 0.62 + Vector2(0.3 * s * r, 0), foot], r * 0.19, r * 0.14, col.darkened(0.3))
		FoeKit.poly(e, FoeArt.put([Vector2(-0.45, 0), Vector2(0.6, -0.08), Vector2(0.45, 0.16), Vector2(-0.35, 0.16)], foot + Vector2(0, r * 0.14), 0.0 if s > 0.0 else PI, r, s), Color.WHITE, 2.0)
	for i: int in 3:  # a scarf
		var u: float = i * 0.5
		FoeArt.leaf(e, Vector2(-0.1 * s, -0.55) * r, (PI if s > 0.0 else 0.0) + 0.3 * sin(t * 9.0 + i) + (u - 0.5) * 0.4, r * 1.7, r * 0.4, Color("#ff4f5e"))
	FoeKit.poly(e, FoeArt.put([Vector2(-0.45, -0.5), Vector2(0.4, -0.55), Vector2(0.5, 0.1), Vector2(0.25, 0.6), Vector2(-0.3, 0.6)], Vector2.ZERO, 0.0, r) if s > 0.0 else FoeArt.put([Vector2(0.45, -0.5), Vector2(-0.4, -0.55), Vector2(-0.5, 0.1), Vector2(-0.25, 0.6), Vector2(0.3, 0.6)], Vector2.ZERO, 0.0, r), col, 3.0)
	FoeKit.disc(e, Vector2(0.1 * s, -0.92) * r, r * 0.45, col, 3.0)
	for i: int in 4:
		FoeArt.shard(e, Vector2((0.1 - 0.12 * i) * s, -1.2 + 0.1 * i) * r, -PI / 2.0 - s * (0.35 + 0.35 * i), r * 0.75, r * 0.25)
	FoeKit.eye(e, Vector2(0.3 * s, -0.92) * r, r * 0.2, Vector2(s, 0))
	e.draw_set_transform(Vector2.ZERO)
	return true
