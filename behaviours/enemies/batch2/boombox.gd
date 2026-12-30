@tool
class_name BoomboxBrain
extends CycleBrain
## The Loud. A boombox with a two-bar loop: left speaker, right speaker, left, right, then both. Each beat is a ring with quiet
## parts in it, and they step round by the same amount each time: follow them round.

@export_range(1, 16, 1) var beats: int = 5
@export_range(0.1, 3, 0.01, "suffix:s") var gap: float = 0.52
@export_range(0, 3, 0.01, "suffix:rad") var steps_round: float = 0.55


func begin(e: Enemy, _combat: Combat, to: Vector2) -> float:
	e.state.hole = to.angle() + 0.5
	e.state.way = 1.0 if randf() < 0.5 else -1.0
	return gap * beats


func act(e: Enemy, combat: Combat, _to: Vector2, delta: float) -> void:
	Motions.brake(e, 4.0, delta)
	for i: int in beats:
		if passes(e, gap * (i + 0.05), delta):
			var last: bool = i == beats - 1
			var h: float = float(e.state.hole) + float(e.state.way) * steps_round * i
			e.state.l = 1.0 if i % 2 == 0 or last else 0.0
			e.state.r = 1.0 if i % 2 == 1 or last else 0.0
			SonicWave.sing(e, e.position, 0.0, PI, 350.0, 760.0, e.def.color if i % 2 == 0 else Color("#ffd447"),
				{ "r": e.def.radius, "holes": PackedFloat32Array([h, h + TAU / 3.0, h - TAU / 3.0]), "hole": 0.95, "thick": 8.0 })
			combat.add_shake(3.0 if last else 1.5)
			Sfx.play(&"beast_shockwave", e.position)


func always(e: Enemy, _combat: Combat, _to: Vector2, delta: float) -> void:
	for k: String in ["l", "r"]:
		e.state[k] = move_toward(float(e.state.get(k, 0.0)), 0.0, delta * 4.0)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var hop: float = -absf(sin(t * 6.0)) * r * 0.12
	e.draw_set_transform(Vector2(0, hop), 0.05 * sin(t * 6.0))
	e.draw_polyline([Vector2(-1.0, -0.65) * r, Vector2(-0.9, -1.2) * r, Vector2(0.9, -1.2) * r, Vector2(1.0, -0.65) * r], FoeKit.INK, r * 0.24)
	e.draw_polyline([Vector2(-1.0, -0.65) * r, Vector2(-0.9, -1.2) * r, Vector2(0.9, -1.2) * r, Vector2(1.0, -0.65) * r], FoeArt.STEEL_LIGHT, r * 0.12)
	FoeArt.box(e, Vector2.ZERO, Vector2(1.6, 0.75) * r, FoeKit.blink(col, e.tell), 0.0, 5.0)
	FoeArt.cone(e, Vector2(-0.95, 0.08) * r, r * 0.56, FoeKit.CREAM, float(e.state.get("l", 0.0)))
	FoeArt.cone(e, Vector2(0.95, 0.08) * r, r * 0.56, FoeKit.CREAM, float(e.state.get("r", 0.0)))
	FoeArt.box(e, Vector2(0, 0.25) * r, Vector2(0.32, 0.24) * r, FoeArt.AMP, 0.0, 3.0)
	for i: int in 5:  # its meter
		var h: float = r * (0.08 + 0.3 * absf(sin(t * 9.0 + i * 1.7)) * (1.0 if busy(e) else 0.3))
		e.draw_rect(Rect2((-0.32 + i * 0.14) * r, -0.12 * r - h, r * 0.1, h), Color("#ffd447") if i < 4 else Color("#ff4f5e"))
	e.draw_set_transform(Vector2.ZERO)
	return true
