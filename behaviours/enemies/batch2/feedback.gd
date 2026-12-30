@tool
class_name FeedbackBrain
extends CycleBrain
## The Loud. A microphone on a loose cable. It finds the nearest speaker, or you, and howls: a shriek that gets wider the longer
## it goes on. The howl is one steady cone; stay out of it, it turns slowly.

@export_range(0, 10, 0.1, "suffix:s") var howls: float = 2.0
@export_range(0, 2000, 10, "suffix:px") var reach: float = 560.0
@export_range(0, 5, 0.05, "suffix:rad/s") var turn: float = 0.7
const LINKS: int = 9


func draw_reach() -> float:
	return reach


func begin(e: Enemy, _combat: Combat, to: Vector2) -> float:
	e.state.a = to.angle()
	Sfx.play(&"enrage", e.position)
	return howls


## Half its width now.
func wide(e: Enemy) -> float:
	return lerpf(0.06, 0.42, since(e) / howls)


func act(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	Motions.brake(e, 3.0, delta)
	e.state.a = rotate_toward(e.state.a, to.angle(), turn * delta)
	combat.add_shake(0.5)
	if to.length() < reach and absf(angle_difference(e.state.a, to.angle())) < wide(e) and FoeKit.beam_length(FoeKit.solids_of(e), e.position, to.normalized(), to.length()) > to.length() - 24.0:
		combat.hurt_player(to.normalized())


func always(e: Enemy, _combat: Combat, to: Vector2, delta: float) -> void:
	if not busy(e):
		e.state.a = lerp_angle(float(e.state.get("a", to.angle())), to.angle(), minf(1.0, 5.0 * delta))
	if not e.state.has("cable"):
		var pts: PackedVector2Array = []
		for i: int in LINKS:
			pts.append(e.position + Vector2(0, 13.0 * (i + 1)))
		e.state.cable = pts
	var cable: PackedVector2Array = e.state.cable
	var before: Vector2 = e.position - Vector2.from_angle(e.state.a) * e.def.radius * 1.6
	for i: int in LINKS:
		var d: Vector2 = cable[i] + Vector2(sin(e.clock * 5.0 + i) * 20.0, 60.0) * delta - before
		cable[i] = before + d.limit_length(13.0)
		before = cable[i]
	e.state.cable = cable


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var a: float = e.state.get("a", 0.0)
	var d: Vector2 = Vector2.from_angle(a)
	if e.state.has("cable"):
		var line: PackedVector2Array = [-d * r * 1.5]
		for p: Vector2 in e.state.cable:
			line.append(p - e.position)
		e.draw_polyline(line, FoeKit.INK, 9.0)
		e.draw_polyline(line, FoeArt.STEEL, 4.0)
		FoeKit.disc(e, line[-1], 6.0, FoeArt.HOT)
	if busy(e) or e.tell > 0.0:
		var w: float = wide(e) if busy(e) else 0.05
		var far: float = reach if busy(e) else reach * e.tell
		e.draw_colored_polygon([d * r, Vector2.from_angle(a - w) * far, Vector2.from_angle(a + w) * far], Color(e.def.color, 0.16))
		for i: int in 9 if busy(e) else 3:  # jagged bars of noise coming out
			var u: float = fposmod(i / 9.0 + t * 1.6, 1.0)
			var bar: PackedVector2Array = []
			for j: int in 8:
				bar.append(Vector2.from_angle(a + lerpf(-w, w, j / 7.0)) * (far * u + r + (9.0 if j % 2 == 0 else -9.0)))
			e.draw_polyline(bar, FoeKit.INK, 8.0)
			e.draw_polyline(bar, e.def.color.lerp(Color.WHITE, 1.0 - u), 4.0)
	var side: Vector2 = d.orthogonal()
	FoeKit.poly(e, [-d * r * 1.6 + side * r * 0.25, -d * r * 1.6 - side * r * 0.25, d * r * 0.2 - side * r * 0.48, d * r * 0.2 + side * r * 0.48], FoeArt.AMP, 3.0)
	FoeKit.disc(e, d * r * 0.5, r * 0.78, FoeKit.blink(col, e.tell), 3.0)
	for i: int in 3:  # its mesh
		var o: float = (i - 1) * r * 0.36
		var h: float = sqrt(maxf(0.0, 0.5 * r * r - o * o))
		e.draw_line(d * (r * 0.5 + h) + side * o, d * (r * 0.5 - h) + side * o, FoeKit.INK, 2.0)
		e.draw_line(d * (r * 0.5 + o) + side * h, d * (r * 0.5 + o) - side * h, FoeKit.INK, 2.0)
	FoeKit.eye(e, -d * r * 0.3, r * 0.3, d, FoeKit.INK)
	return true
