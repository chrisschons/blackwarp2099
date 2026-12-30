@tool
class_name KiteBrain
extends EnemyBrain
## The Odd. A paper kite with a face and a very long tail. The kite's harmless enough; the tail is razor bows, and it draws figures of eight in the air
## with you in the middle.

@export_range(0, 1000, 10, "suffix:px") var wide: float = 430.0
@export_range(2, 40, 1) var bows: int = 13
@export_range(5, 100, 1, "suffix:px") var apart: float = 31.0


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var a: float = e.clock * 1.5
	if not e.state.has("mid"):
		e.state.mid = combat.player.position
		FoeKit.grow_body(e, bows, apart, Vector2.UP, 9.0, 9.0)
	if not e.confused():
		e.state.mid = (e.state.mid as Vector2).move_toward(combat.player.position, 170.0 * delta)
	var want: Vector2 = (e.state.mid as Vector2) + Vector2(sin(a) * wide, sin(a * 2.0) * wide * 0.5) - e.position
	e.vel = e.vel.lerp((want * 5.0).limit_length(speed), 1.0 - exp(-delta * 5.0))
	Motions.separate(e, combat.enemies, 200.0, 1200.0, delta)
	FoeKit.turn_to(e, e.vel.x, delta)
	FoeKit.follow(e, apart)
	if e.confused():
		return
	for i: int in range(1, e.parts.size()):
		if e.parts[i].distance_to(combat.player.position) < 13.0 + combat.player.radius():
			combat.hurt_player((combat.player.position - e.parts[i]).normalized())
			break


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var line: PackedVector2Array = [Vector2.ZERO]
	for p: Vector2 in e.parts:
		line.append(p - e.position)
	if line.size() > 2:
		e.draw_polyline(line, FoeKit.INK, 5.0)
		for i: int in range(1, line.size()):
			var a: float = (line[i] - line[i - 1]).angle() + sin(t * 8.0 + i) * 0.4
			var c: Color = [Color("#ff4f5e"), Color("#ffd447"), Color("#7fe3ff")][i % 3]
			for s: float in [-1.0, 1.0]:
				FoeKit.poly(e, FoeArt.put([Vector2.ZERO, Vector2(s * 9.0, 17.0), Vector2(s * -7.0, 17.0)], line[i], a + (0.0 if s > 0.0 else PI)), c if e.flash_part != i - 1 or e.flash <= 0.0 else Color.WHITE, 2.0)
	var lean: float = clampf(e.vel.x * 0.001, -0.5, 0.5)
	var k: PackedVector2Array = [Vector2(0, -1.4), Vector2(1.0, -0.2), Vector2(0, 1.5), Vector2(-1.0, -0.2)]
	FoeKit.poly(e, FoeArt.put(k, Vector2.ZERO, lean, r), col, 4.0)
	FoeKit.poly(e, FoeArt.put([Vector2(0, -1.4), Vector2(1.0, -0.2), Vector2(0, -0.2)], Vector2.ZERO, lean, r), col.lightened(0.35), 2.0)
	FoeKit.poly(e, FoeArt.put([Vector2(0, 1.5), Vector2(-1.0, -0.2), Vector2(0, -0.2)], Vector2.ZERO, lean, r), col.lightened(0.35), 2.0)
	for s: float in [-1.0, 1.0]:
		FoeKit.eye(e, Vector2(s * 0.34, -0.35).rotated(lean) * r, r * 0.24, Combat.current.player.position - e.position)
	e.draw_arc(Vector2(0, 0.05).rotated(lean) * r, r * 0.35, 0.4, PI - 0.4, 8, FoeKit.INK, 4.0)
	return true
