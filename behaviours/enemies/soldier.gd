@tool
class_name SoldierBrain
extends EnemyBrain
## A big soldier on a hoverboard, always facing you. It turns round at once; its weapon, its pack and its board
## swing over after it. What it carries and does with it: CannoneerBrain, GunnerBrain.

@export_range(0, 2000, 10, "suffix:px") var keep: float = 420.0
@export_range(0, 20, 0.1, "suffix:s") var every: float = 3.0
@export_range(0, 5, 0.05, "suffix:s") var wind_up: float = 1.0


## Faces you (unless `held`) and rides toward its place beside you, `up` of level with you. `pace`: a share of
## its speed. It keeps to the side it's on, or `e.state.post` (1 is left of you, −1 right), `keep` from you, or `e.state.out`.
func ride(e: Enemy, combat: Combat, held: bool, up: float, pace: float, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	var side: float = float(e.state.get("side", 1.0)) if held or absf(to.x) < 14.0 else signf(to.x)
	FoeKit.turn_to(e, side, delta)
	if to.length() > sight or e.confused():
		Motions.go_home(e, speed, 2.0, delta)
	else:
		var want: Vector2 = Vector2(to.x - float(e.state.get("post", side)) * float(e.state.get("out", keep)), to.y - up)
		e.vel += (want * 3.5).limit_length(speed * 4.0) * pace * delta
	e.vel.y += cos(e.clock * 2.1) * 55.0 * delta
	Motions.separate(e, combat.enemies, e.def.radius * 5.0, 700.0, delta)
	Motions.cap(e, speed, 1.0)
	e.parts = [e.position + FoeKit.carried(e, Vector2(-0.95, -0.25) * e.def.radius)]
	e.part_radius = [e.def.radius * 0.5]


## Which way what it holds points: `el` radians below level (so − is up) on the side it faces, and over the top
## while that's still coming round.
static func pointing(e: Enemy, el: float) -> Vector2:
	var k: float = clampf(FoeKit.trailing(e), -1.0, 1.0)
	return Vector2(cos(el) * k, sin(el) - 0.95 * (1.0 - k * k)).normalized()


## Is what it holds round to the side it faces?
static func ready(e: Enemy) -> bool:
	return FoeKit.trailing(e) * float(e.state.get("side", 1.0)) > 0.93


func _draw_pack(_e: Enemy, _col: Color, _t: float) -> void:
	pass


func _draw_weapon(_e: Enemy, _col: Color, _t: float) -> void:
	pass


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	var dark: Color = col.darkened(0.4)
	var swung: float = FoeKit.trailing(e, 1.0)
	# the board: it leans into where it's going, and comes round last
	var board: Vector2 = Vector2((swung - s) * r * 0.25, r * 1.62)
	var lean: float = clampf(e.vel.x * 0.0011, -0.35, 0.35) + (swung - s) * 0.16
	e.draw_set_transform(board, lean)
	for x: float in [-0.95, 0.95]:  # what holds it up
		var far: float = r * (0.5 + 0.16 * sin(t * 37.0 + x * 5.0))
		e.draw_colored_polygon([Vector2(x - 0.3, 0.1) * r, Vector2(x + 0.3, 0.1) * r, Vector2(x * r, r * 0.12 + far + 6.0)], FoeKit.INK)
		e.draw_colored_polygon([Vector2(x - 0.2, 0.1) * r, Vector2(x + 0.2, 0.1) * r, Vector2(x * r, r * 0.12 + far)], Color("#7fe3ff"))
	var deck: PackedVector2Array = []
	for p: Vector2 in [Vector2(-1.75, -0.2), Vector2(-1.45, -0.08), Vector2(1.5, -0.08), Vector2(2.0, -0.42), Vector2(1.75, 0.12), Vector2(1.2, 0.26), Vector2(-1.35, 0.26)]:
		deck.append(Vector2(p.x * s, p.y) * r)
	FoeKit.poly(e, deck, Color("#5b6478"), 4.0)
	e.draw_line(Vector2(-1.2, 0.09) * r, Vector2(1.2, 0.09) * r, e.def.color, 4.0)
	e.draw_set_transform(Vector2.ZERO)
	var crouch: float = clampf(e.vel.y * 0.0006, -0.12, 0.16)
	for leg: float in [-1.0, 1.0]:
		var foot: Vector2 = board + Vector2(leg * r * 0.72, -r * 0.12).rotated(lean)
		var hip: Vector2 = Vector2(leg * r * 0.26, r * 0.5)
		var knee: Vector2 = (foot + hip) * 0.5 + Vector2(s * r * (0.3 + crouch), 0)
		FoeKit.limb(e, [hip, knee, foot], r * 0.24, r * 0.2, dark)
		FoeKit.poly(e, [foot + Vector2(-s * r * 0.24, -r * 0.2), foot + Vector2(s * r * 0.2, -r * 0.2), foot + Vector2(s * r * 0.44, r * 0.02), foot + Vector2(-s * r * 0.24, r * 0.02)], col, 3.0)
	_draw_pack(e, col, t)
	var body: PackedVector2Array = []
	for p: Vector2 in [Vector2(-0.62, -0.55), Vector2(0.55, -0.62), Vector2(0.8, -0.05), Vector2(0.42, 0.66), Vector2(-0.45, 0.66), Vector2(-0.7, 0.05)]:
		body.append(Vector2(p.x * s, p.y) * r)
	FoeKit.poly(e, body, col, 4.0)
	e.draw_line(Vector2(-0.6 * s, 0.22) * r, Vector2(0.62 * s, 0.22) * r, FoeKit.INK, 4.0)
	var head: Vector2 = Vector2(0.12 * s, -0.98) * r
	FoeKit.disc(e, head, r * 0.46, col, 4.0)
	FoeKit.poly(e, [head + Vector2(0.02 * s, -0.2) * r, head + Vector2(0.52 * s, -0.12) * r, head + Vector2(0.46 * s, 0.14) * r, head + Vector2(0.02 * s, 0.1) * r],
		Color("#ff4f5e").lerp(Color.WHITE, e.tell), 3.0)  # its visor
	_draw_weapon(e, col, t)
	return true
