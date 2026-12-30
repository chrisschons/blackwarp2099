@tool
class_name CubitBrain
extends CycleBrain
## The Odd. Nine cubes that are one thing. They fly apart into a cage round you, then slam back together, whichever was the middle.

@export_range(0, 1000, 5, "suffix:px") var wide: float = 170.0
@export_range(0, 5, 0.05, "suffix:s") var cages: float = 0.95
@export_range(0.02, 2, 0.01, "suffix:s") var slam: float = 0.16


func cell(i: int) -> Vector2:
	return Vector2(i % 3 - 1, i / 3 - 1)


func begin(e: Enemy, _combat: Combat, _to: Vector2) -> float:
	e.state.hit = false
	return cages + slam + 0.5


func always(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	var r: float = e.def.radius
	var gap: float = r * 0.68
	if e.tell > 0.0:
		gap = lerpf(gap, r * 1.1, e.tell)
	elif busy(e):
		var t: float = since(e)
		if t < cages:
			gap = lerpf(r * 1.1, wide, smoothstep(0.0, 0.3, t))
			if t < cages * 0.75:  # its middle goes to you
				e.vel = (to * 7.0).limit_length(900.0)
			else:
				e.vel = Vector2.ZERO
		else:
			gap = lerpf(wide, r * 0.68, clampf((t - cages) / slam, 0.0, 1.0))
			e.vel = Vector2.ZERO
			if t >= cages + slam and not e.state.hit:
				e.state.hit = true
				combat.add_shake(6.0)
				combat.fx.sparks(e.position, e.def.color, 14, 1.4)
				Sfx.play(&"beast_shockwave", e.position)
	e.state.gap = gap
	var pts: PackedVector2Array = []
	var radii: PackedFloat32Array = []
	for i: int in 9:
		if i != 4:
			pts.append(e.position + cell(i) * gap)
			radii.append(r * 0.36)
	e.parts = pts
	e.part_radius = radii


func act(_e: Enemy, _combat: Combat, _to: Vector2, _delta: float) -> void:
	pass


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var gap: float = e.state.get("gap", r * 0.68)
	if gap > r * 1.2:
		var box: PackedVector2Array = [Vector2(-gap, -gap), Vector2(gap, -gap), Vector2(gap, gap), Vector2(-gap, gap)]
		e.draw_colored_polygon(box, Color(e.def.color, 0.14))
	for i: int in 9:
		var at: Vector2 = cell(i) * gap + Vector2(sin(t * 3.0 + i), cos(t * 2.6 + i * 2.0)) * 2.0
		var c: Color = FoeKit.blink(col.lerp(Color("#ff8fc7"), 0.12 * (i % 4)), e.tell)
		FoeArt.box(e, at, Vector2.ONE * r * 0.31, c, 0.0, 4.0)
		e.draw_line(at + Vector2(-0.2, -0.2) * r, at + Vector2(0.05, -0.2) * r, Color(1, 1, 1, 0.7), 4.0)
	FoeKit.eye(e, Vector2.ZERO, r * 0.24, Combat.current.player.position - e.position)
	return true
