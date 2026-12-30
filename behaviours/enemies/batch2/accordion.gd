@tool
class_name AccordionBrain
extends CycleBrain
## The Loud. A concertina that crawls through the air like a caterpillar. It draws itself out long (that's its body: it can be hit
## anywhere along it, and so can you), then claps shut and wheezes a wave out of both ends.

@export_range(0, 2000, 10, "suffix:px") var long: float = 420.0
@export_range(0, 5, 0.05, "suffix:s") var squeeze: float = 0.3
const FOLDS: int = 8


func wind(e: Enemy, _combat: Combat, to: Vector2) -> void:
	e.state.a = to.angle() + PI / 2.0 * (1.0 if randf() < 0.35 else 0.0)


func always(e: Enemy, combat: Combat, _to: Vector2, delta: float) -> void:
	var want: float = 0.2 + 0.05 * sin(e.clock * 5.0)
	if e.tell > 0.0:
		want = lerpf(0.2, 1.0, smoothstep(0.0, 0.85, e.tell))
	elif busy(e):
		want = 0.1
	e.state.k = lerpf(float(e.state.get("k", 0.2)), want, 1.0 - exp(-delta * (28.0 if busy(e) else 12.0)))
	var d: Vector2 = Vector2.from_angle(float(e.state.get("a", 0.0)))
	var pts: PackedVector2Array = []
	var radii: PackedFloat32Array = []
	for i: int in FOLDS:
		pts.append(e.position + d * long * float(e.state.k) * (i / float(FOLDS - 1) - 0.5) * 2.0)
		radii.append(e.def.radius * 0.8)
	e.parts = pts
	e.part_radius = radii
	if not e.confused():
		FoeKit.hurt_line(combat, pts[0], pts[-1], e.def.radius * 0.6)


func begin(e: Enemy, combat: Combat, _to: Vector2) -> float:
	for s: float in [0.0, PI]:
		SonicWave.sing(e, e.position, float(e.state.a) + PI / 2.0 + s, 1.05, 420.0, 640.0, e.def.color, { "r": e.def.radius, "lines": 4, "wobble": 12.0, "pitch": 10.0 })
	combat.add_shake(3.0)
	Sfx.play(&"beast_shockwave", e.position)
	return squeeze


func draw(e: Enemy, col: Color, _ink: Color, _t: float) -> bool:
	var r: float = e.def.radius
	var far: float = long * float(e.state.get("k", 0.2))
	e.draw_set_transform(Vector2.ZERO, float(e.state.get("a", 0.0)))
	var top: PackedVector2Array = []
	var under: PackedVector2Array = []
	for i: int in 17:  # the bellows
		var x: float = lerpf(-far, far, i / 16.0)
		var h: float = r * (0.95 if i % 2 == 0 else 0.68)
		top.append(Vector2(x, -h))
		under.append(Vector2(x, h))
	under.reverse()
	FoeKit.poly(e, top + under, FoeKit.CREAM.lerp(Color.WHITE, e.tell), 4.0)
	for i: int in range(1, 16):
		var x: float = lerpf(-far, far, i / 16.0)
		e.draw_line(Vector2(x, -r * 0.68), Vector2(x, r * 0.68), Color("#c94f6a") if i % 2 == 0 else FoeKit.INK, 3.0)
	for s: float in [-1.0, 1.0]:
		var at: Vector2 = Vector2(s * (far + r * 0.3), 0)
		FoeArt.box(e, at, Vector2(0.45, 1.1) * r, FoeKit.blink(col, e.tell), 0.0, 4.0)
		for i: int in 4:
			FoeKit.disc(e, at + Vector2(0, (i - 1.5) * r * 0.45), r * 0.13, FoeKit.CREAM, 2.0)
	FoeKit.eye(e, Vector2(far + r * 0.4, -r * 0.55), r * 0.3, Vector2.RIGHT)
	FoeKit.eye(e, Vector2(far + r * 0.4, r * 0.55), r * 0.3, Vector2.RIGHT)
	e.draw_set_transform(Vector2.ZERO)
	return true
