@tool
class_name ForgeBrain
extends KilnBrain
## A Kiln with a furnace for a gun: same shell, same rules, but it keeps its distance and opens up into a
## very wide laser, right across the screen and through terrain. Two lines show where before it fires; it turns
## slowly the whole time, so you can get out from under it.
## (Kiln's `reach`, `turn`, `breath` and `near` are the beam's; `arc` isn't used.)

## The whole beam.
@export_range(10, 600, 5, "suffix:px") var width: float = 170.0
## Terrain doesn't stop it.
@export var through: bool = true
const LINES: int = 7
const BEAM: Color = Color("#ffc23c")


func think(e: Enemy, combat: Combat, delta: float) -> void:
	super(e, combat, delta)
	if e.tell > 0.0:
		_measure(e)


## How far each of the lines side by side in the beam gets.
func _measure(e: Enemy) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	var d: Vector2 = Vector2.from_angle(e.state.face)
	var far: PackedFloat32Array = []
	if through:
		far.resize(LINES)
		far.fill(reach)
		e.state.far = far
		return
	for i: int in LINES:
		var from: Vector2 = e.position + d.orthogonal() * _across(i)
		far.append(FoeKit.beam_length(solids, from, d, reach) if solids == null or not solids.has_point_fast(from + d * e.def.radius) else 0.0)
	e.state.far = far


## Where line i is across the beam.
func _across(i: int) -> float:
	return width * (float(i) / (LINES - 1) - 0.5)


## Is `to` (from its middle) in a beam along `face`, `half` wide each way, whose lines get this `far`?
static func in_beam(to: Vector2, face: float, half: float, far: PackedFloat32Array, margin: float) -> bool:
	var at: Vector2 = to.rotated(-face)
	if at.x < 0.0 or absf(at.y) > half + margin:
		return false
	var i: int = clampi(roundi((at.y / maxf(half, 0.01) + 1.0) * 0.5 * (far.size() - 1)), 0, far.size() - 1)
	return at.x < far[i] + margin


func _burn(e: Enemy, combat: Combat, k: float) -> void:
	_measure(e)
	e.state.out = k
	combat.add_shake(1.5)
	var to: Vector2 = combat.player.position - e.position
	if in_beam(to, e.state.face, width * 0.5 * k, e.state.far, combat.player.radius() * 0.6):
		var side: Vector2 = Vector2.from_angle(e.state.face).orthogonal()
		combat.hurt_player(side * (1.0 if side.dot(to) >= 0.0 else -1.0), 2.0)


func draw(e: Enemy, col: Color, ink: Color, t: float) -> bool:
	var far: PackedFloat32Array = e.state.get("far", PackedFloat32Array())
	var r: float = e.def.radius
	e.draw_set_transform(Vector2.ZERO, float(e.state.get("face", 0.0)))
	if far.size() == LINES and e.tell > 0.0:
		for i: int in [0, LINES - 1]:
			var y: float = _across(i)
			for line: Array in [[FoeKit.INK, 7.0], [BEAM, 3.0]]:
				e.draw_line(Vector2(r, signf(y) * r * 0.5), Vector2(r * 2.0, y), Color(line[0], e.tell), line[1])
				e.draw_line(Vector2(r * 2.0, y), Vector2(maxf(r * 2.0, far[i]), y), Color(line[0], e.tell), line[1])
	elif far.size() == LINES and float(e.state.get("fire_left", 0.0)) > 0.0:
		var thick: float = float(e.state.get("out", 1.0)) * minf(1.0, float(e.state.fire_left) * 10.0)
		draw_wide(e, far, width * thick * (1.0 + 0.03 * sin(t * 60.0)), r, BEAM)
	e.draw_set_transform(Vector2.ZERO)
	super(e, col, ink, t)
	if not e.state.get("broken", false):  # a ring of rivets round the mouth, to tell it from the Kiln
		e.draw_set_transform(Vector2.ZERO, float(e.state.get("face", 0.0)))
		for s: float in [-1.0, 1.0]:
			FoeKit.poly(e, [Vector2(-r * 1.25, s * r * 0.2), Vector2(-r * 1.6, s * r * 0.55), Vector2(-r * 1.35, s * r * 0.95), Vector2(-r * 0.85, s * r * 0.75)], BEAM.darkened(0.25), 4.0)
		e.draw_set_transform(Vector2.ZERO)
	return true


## A very wide beam along x from a mouth r in size: flat bands, one inside the other, ending at `far` (lines side
## by side across it).
static func draw_wide(e: Enemy, far: PackedFloat32Array, wide: float, r: float, color: Color) -> void:
	for band: Array in [[1.0, 14.0, FoeKit.INK], [1.0, 0.0, color.darkened(0.12)], [0.76, 0.0, color.lightened(0.35)], [0.42, 0.0, Color.WHITE]]:
		var half: float = wide * 0.5 * band[0] + band[1] * 0.5
		var pts: PackedVector2Array = [Vector2(r * 0.4, -minf(half, r * 0.5 + band[1] * 0.5)), Vector2(r * 1.7, -half)]
		for i: int in far.size():
			pts.append(Vector2(maxf(r * 1.8, far[i]) + band[1] * 0.5, half * (2.0 * i / (far.size() - 1) - 1.0)))
		pts.append(Vector2(r * 1.7, half))
		pts.append(Vector2(r * 0.4, minf(half, r * 0.5 + band[1] * 0.5)))
		e.draw_colored_polygon(pts, band[2])
