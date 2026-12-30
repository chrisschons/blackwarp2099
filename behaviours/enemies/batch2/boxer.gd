@tool
class_name BoxerBrain
extends CycleBrain
## The Odd. A jack-in-the-box with two boxing gloves on springs. The lid pops, and out they come: one, two, and a big one from below. Stand where the
## last glove was: they always miss there.

@export_range(0, 2000, 10, "suffix:px") var reach: float = 400.0
@export_range(0.1, 5, 0.05, "suffix:s") var gap: float = 0.42
@export_range(5, 200, 1, "suffix:px") var glove: float = 27.0


func draw_reach() -> float:
	return reach + 60.0


func can(_e: Enemy, _combat: Combat, to: Vector2) -> bool:
	return to.length() < reach


func begin(_e: Enemy, _combat: Combat, _to: Vector2) -> float:
	return gap * 3.0 + 0.3


func act(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	Motions.brake(e, 6.0, delta)
	for i: int in 3:
		if passes(e, gap * i + 0.02, delta):
			e.state.n = i
			e.state.dir = (to + combat.player.velocity * 0.12).normalized()
			Sfx.play(&"beast_swipe", e.position)
	var out: float = far_out(e)
	if out > 0.15:
		var at: Vector2 = e.position + (e.state.dir as Vector2) * reach * out
		var big: float = glove * (1.7 if e.state.n == 2 else 1.0)
		var off: Vector2 = combat.player.position - at
		if off.length() < big + combat.player.radius():
			combat.hurt_player(e.state.dir)
			combat.player.dash(0.18, (e.state.dir as Vector2) * (1300.0 if e.state.n == 2 else 700.0))


## How far out the glove is (0 to 1) in the punch it's on.
func far_out(e: Enemy) -> float:
	if not busy(e) or not e.state.has("dir"):
		return 0.0
	var u: float = (since(e) - gap * int(e.state.n)) / gap
	return clampf(sin(clampf(u * 1.5, 0.0, 1.0) * PI) * 1.25, 0.0, 1.0)


func always(e: Enemy, _combat: Combat, to: Vector2, delta: float) -> void:
	FoeKit.turn_to(e, to.x, delta)
	e.state.lid = move_toward(float(e.state.get("lid", 0.0)), 1.0 if busy(e) else 0.35 * e.tell, delta * 9.0)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	var lid: float = e.state.get("lid", 0.0)
	var rattle: Vector2 = Vector2(sin(t * 70.0), cos(t * 55.0)) * 3.0 * e.tell
	var head: Vector2 = rattle + Vector2(0, -r * (0.6 + 1.1 * lid))
	var out: float = far_out(e)
	for k: float in [-1.0, 1.0]:
		var punching: bool = out > 0.0 and (int(e.state.get("n", 0)) % 2 == 0) == (k > 0.0)
		var at: Vector2 = (e.state.dir as Vector2) * reach * out if punching else head + Vector2(k * r * 0.95, r * 0.35 + 5.0 * sin(t * 6.0 + k))
		if lid < 0.4 and not punching:
			continue
		var big: float = glove * (1.7 if punching and e.state.n == 2 else 1.0)
		var n: int = 15
		var spring: PackedVector2Array = []
		var from: Vector2 = head + Vector2(k * r * 0.3, r * 0.4)
		var side: Vector2 = (at - from).orthogonal().normalized() * 9.0
		for i: int in n:
			spring.append(from.lerp(at, i / float(n - 1)) + side * (1.0 if i % 2 == 0 else -1.0))
		e.draw_polyline(spring, FoeKit.INK, 9.0)
		e.draw_polyline(spring, FoeArt.STEEL_LIGHT, 4.0)
		FoeKit.disc(e, at, big, Color("#ff4f5e"), 5.0)
		FoeKit.disc(e, at + Vector2(-big * 0.4 * s, -big * 0.65), big * 0.4, Color("#ff4f5e"), 4.0)
		e.draw_arc(at, big * 0.6, -2.4, -1.2, 8, Color.WHITE, 4.0)
	if lid > 0.1:
		FoeKit.disc(e, head, r * 0.62, FoeKit.CREAM if e.flash <= 0.0 else Color.WHITE, 4.0)
		for x: float in [-0.5, 0.0, 0.5]:
			FoeArt.leaf(e, head + Vector2(x * r * 0.8, -r * 0.4), -PI / 2.0 + x * 1.6, r * 0.85, r * 0.4, [Color("#c77dff"), Color("#ffd447"), Color("#7fe3ff")][int(x * 2.0 + 1.0)])
		for x: float in [-0.25, 0.25]:
			e.draw_line(head + Vector2(x - 0.1, -0.12) * r, head + Vector2(x + 0.1, 0.1) * r, FoeKit.INK, 4.0)
			e.draw_line(head + Vector2(x + 0.1, -0.12) * r, head + Vector2(x - 0.1, 0.1) * r, FoeKit.INK, 4.0)
		e.draw_arc(head + Vector2(0, 0.12) * r, r * 0.3, 0.2, PI - 0.2, 10, Color("#ff4f5e"), 6.0)
	FoeArt.box(e, rattle + Vector2(0, r * 0.35), Vector2(0.95, 0.8) * r, FoeKit.blink(col, e.tell), 0.0, 5.0)
	for i: int in 3:
		FoeKit.poly(e, FoeArt.put([Vector2(0, -0.35), Vector2(0.2, 0), Vector2(0, 0.35), Vector2(-0.2, 0)], rattle + Vector2((i - 1) * 0.58, 0.35) * r, 0.0, r), Color("#ffd447"), 3.0)
	e.draw_line(rattle + Vector2(-0.95, -0.45) * r, rattle + Vector2(-0.95, -0.45) * r + Vector2.from_angle(-1.9 * lid) * r * 1.9, FoeKit.INK, 12.0)
	e.draw_line(rattle + Vector2(-0.95, -0.45) * r, rattle + Vector2(-0.95, -0.45) * r + Vector2.from_angle(-1.9 * lid) * r * 1.85, col.lightened(0.2), 6.0)
	return true
