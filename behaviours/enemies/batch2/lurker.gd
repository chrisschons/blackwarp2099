@tool
class_name LurkerBrain
extends EnemyBrain
## The Odd. It's a stone when you face it: nothing gets through. Turn your back and it comes, fast and without a sound. It's only soft while it's
## moving, so let it come, turn, and hit it while it's still turning to stone.

## Turns to stone (or back) in this long.
@export_range(0.05, 5, 0.05, "suffix:s") var sets: float = 0.4


## Is someone at `at`, facing `face`, looking its way?
static func seen(at: Vector2, face: float, p: Vector2) -> bool:
	return signf(p.x - at.x) == signf(face) or absf(p.x - at.x) < 12.0


func guard(e: Enemy, dmg: float, n: Vector2, source: HitSource, _status: bool) -> float:
	if float(e.state.get("stone", 0.0)) < 0.95 or (source != null and source.breaks_shields):
		return dmg * 1.5
	FoeKit.bounce_off(e, n)
	return 0.0


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var p: Player = combat.player
	var to: Vector2 = p.position - e.position
	FoeKit.stunned(e, delta)
	var looked: bool = seen(p.position, p.face, e.position)
	e.state.stone = move_toward(float(e.state.get("stone", 1.0)), 1.0 if looked else 0.0, delta / sets)
	var k: float = 1.0 - float(e.state.stone)
	if k <= 0.0 or to.length() > sight or e.confused():
		Motions.brake(e, 14.0, delta)
		return
	FoeKit.turn_to(e, to.x, delta)
	e.vel = e.vel.lerp(to.normalized() * speed * k, 1.0 - exp(-delta * 8.0))
	Motions.separate(e, combat.enemies, 130.0, 1200.0, delta)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	var stone: float = e.state.get("stone", 1.0)
	var k: float = 1.0 - stone
	var skin: Color = col.lerp(Color("#8d8a90"), stone).lerp(Color.WHITE, clampf(float(e.state.get("block", 0.0)) / 0.12, 0.0, 1.0) * 0.6)
	for w: float in [-1.0, 1.0]:  # wings
		var a: float = -PI / 2.0 - s * (0.75 + 0.5 * k * sin(t * 16.0)) + w * 0.12
		FoeKit.poly(e, FoeArt.put([Vector2(0, 0), Vector2(1.7, -0.35), Vector2(2.1, 0.1), Vector2(1.6, 0.25), Vector2(1.3, 0.6), Vector2(0.9, 0.4), Vector2(0.4, 0.6)], Vector2(-0.3 * s, -0.3) * r, a, r, -s), skin.darkened(0.25), 3.0)
	FoeKit.poly(e, FoeArt.put([Vector2(-0.6, -0.4), Vector2(0.5, -0.6), Vector2(0.75, 0.1), Vector2(0.4, 1.0), Vector2(-0.5, 1.0), Vector2(-0.8, 0.3)], Vector2.ZERO, 0.0, r) if s > 0.0 else FoeArt.put([Vector2(0.6, -0.4), Vector2(-0.5, -0.6), Vector2(-0.75, 0.1), Vector2(-0.4, 1.0), Vector2(0.5, 1.0), Vector2(0.8, 0.3)], Vector2.ZERO, 0.0, r), skin, 4.0)
	var head: Vector2 = Vector2(0.35 * s, -0.85) * r
	for h: float in [-0.25, 0.25]:
		FoeArt.leaf(e, head + Vector2(h, -0.2) * r, -PI / 2.0 + h * 1.6, r * 0.75, r * 0.28, skin.darkened(0.35))
	FoeKit.disc(e, head, r * 0.5, skin, 4.0)
	for x: float in [0.02, 0.32]:
		e.draw_circle(head + Vector2(x * s, -0.06) * r, r * 0.11, FoeKit.INK if stone > 0.5 else Color("#ff4f5e"))
	e.draw_line(head + Vector2(-0.1 * s, 0.24) * r, head + Vector2(0.44 * s, 0.18) * r, FoeKit.INK, 3.0 + 8.0 * k)
	for arm: float in [0.0, 1.0]:  # hands over its eyes, or reaching
		var hand: Vector2 = (head + Vector2(0.4 * s, 0.05 + arm * 0.2) * r).lerp(Vector2((1.7 + 0.2 * sin(t * 20.0 + arm * 2.0)) * s, -0.3 + arm * 0.5) * r, k)
		FoeKit.limb(e, [Vector2(0.1 * s, -0.1 + arm * 0.2) * r, hand], r * 0.17, r * 0.12, skin.darkened(0.12))
	if stone > 0.5:
		e.draw_polyline(FoeArt.put([Vector2(-0.3, -0.3), Vector2(-0.05, 0.1), Vector2(-0.25, 0.4), Vector2(0.0, 0.8)], Vector2.ZERO, 0.0, r), FoeKit.INK, 2.5)
	return true
