@tool
class_name SunflareBrain
extends CycleBrain
## The Overgrowth. A sunflower that keeps the sun in its face. It turns to you, its petals open one by one, and it lets out the light: a
## broad beam that burns slowly across after you. The stem bends: the head moves, the root doesn't.

@export_range(0, 10, 0.1, "suffix:s") var burns: float = 1.5
@export_range(0, 5, 0.01, "suffix:rad/s") var turn: float = 0.32
@export_range(1, 200, 1, "suffix:px") var width: float = 46.0
@export_range(0, 5000, 50, "suffix:px") var reach: float = 1500.0


func draw_reach() -> float:
	return reach


func head(e: Enemy) -> Vector2:
	return FoeArt.up_of(e) * 95.0 + Vector2(sin(e.clock * 1.1) * 22.0, 0)


func always(e: Enemy, combat: Combat, _to: Vector2, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position - head(e)
	var rate: float = turn if busy(e) else (0.0 if e.tell > 0.75 else 2.2)
	e.state.a = rotate_toward(float(e.state.get("a", to.angle())), to.angle(), rate * delta)
	e.parts = [e.position + head(e)]
	e.part_radius = [e.def.radius]
	if e.tell > 0.0 or busy(e):
		e.state.len = FoeKit.beam_length(FoeKit.solids_of(e), e.position + head(e), Vector2.from_angle(e.state.a), reach)


func begin(e: Enemy, _combat: Combat, _to: Vector2) -> float:
	Sfx.play(&"release_full", e.position)
	return burns


func act(e: Enemy, combat: Combat, _to: Vector2, _delta: float) -> void:
	var from: Vector2 = e.position + head(e)
	combat.add_shake(0.8)
	FoeKit.hurt_line(combat, from, from + Vector2.from_angle(e.state.a) * float(e.state.len), width * 0.5)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var h: Vector2 = head(e)
	var a: float = e.state.get("a", 0.0)
	var up: Vector2 = FoeArt.up_of(e)
	var d: Vector2 = Vector2.from_angle(a)
	if busy(e):
		FoeKit.beam(e, h + d * r * 0.6, h + d * float(e.state.get("len", 0.0)), width, Color("#ffd447"), t)
	elif e.tell > 0.0:
		FoeKit.aim_line(e, h, h + d * float(e.state.get("len", 0.0)), e.tell, Color("#ffd447"))
	for i: int in 3:
		FoeArt.leaf(e, up * (-r * 0.6 + i * 26.0), up.angle() + (1.0 if i % 2 == 0 else -1.0), r * 1.5, r * 0.8, FoeArt.LEAF)
	FoeArt.stem(e, -up * r, h, 16.0, r * 0.24, r * 0.17)
	var n: int = 14
	for i: int in n:
		var open: float = clampf(e.tell * n - i, 0.0, 1.0) if not busy(e) else 1.0
		FoeArt.leaf(e, h, TAU * i / n + 0.1 * sin(t), r * (1.35 + 0.4 * open), r * 0.55, col.lerp(Color.WHITE, 0.55 * open))
	FoeKit.disc(e, h, r * 0.82, Color("#6b3f22") if e.flash <= 0.0 else Color.WHITE, 4.0)
	FoeKit.eye(e, h + d * r * 0.2, r * (0.42 + 0.12 * e.tell), d)
	return true
