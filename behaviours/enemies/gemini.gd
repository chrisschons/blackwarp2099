@tool
class_name GeminiBrain
extends EnemyBrain
## Two orbs turning round each other, joined by a beam that burns. The beam goes out for a while,
## then flickers before it comes back; the pair reaches wide, then pulls in. Every `big_every`-th time the
## beam comes on, they swing right out and whirl round before they close up again.

@export_range(0, 1000, 5, "suffix:px") var apart_min: float = 150.0
@export_range(0, 1000, 5, "suffix:px") var apart_max: float = 380.0
@export_range(0, 10, 0.05, "suffix:rad/s") var turn: float = 1.1
@export_range(0, 20, 0.1, "suffix:s") var on_time: float = 3.2
@export_range(0, 20, 0.1, "suffix:s") var off_time: float = 1.8
@export_range(0, 5, 0.1, "suffix:s") var warn: float = 0.7
@export_group("Big spins")
@export_range(1, 10, 1) var big_every: int = 2
@export_range(0, 2000, 5, "suffix:px") var big_apart: float = 640.0
## Turning this many times as fast at its widest.
@export_range(1, 10, 0.1) var big_turn: float = 2.4


func moves_itself() -> bool:
	return true


func draw_reach() -> float:
	return big_apart


## How much of a big spin it's in (0 → 1 → 0), `t` s after the beam came on.
static func big(t: float, all: float) -> float:
	var k: float = clampf(t / all, 0.0, 1.0)
	return smoothstep(0.0, 0.45, k) * (1.0 - smoothstep(0.6, 1.0, k))


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	var to: Vector2 = combat.player.position - e.position
	if not e.state.has("mid"):
		e.state.mid = e.position
		e.state.a = randf() * TAU
		e.state.beam = randf() * off_time
	var near: bool = to.length() < sight and not e.confused()
	var goal: Vector2 = combat.player.position if near else e.home
	var mid: Vector2 = (e.state.mid as Vector2).move_toward(goal, speed * delta)
	if solids != null:
		mid = solids.push_out(mid, e.def.radius)
	e.state.mid = mid
	e.state.beam += delta
	if e.state.beam >= on_time + off_time:
		e.state.beam -= on_time + off_time
		e.state.round = int(e.state.get("round", 0)) + 1
	var on: bool = e.state.beam > off_time
	e.tell = clampf((e.state.beam - off_time + warn) / warn, 0.0, 1.0) if not on and e.state.beam > off_time - warn else 0.0
	var out: float = big(e.state.beam - off_time, on_time) if on and near and int(e.state.get("round", 0)) % big_every == big_every - 1 else 0.0
	e.state.out = lerpf(float(e.state.get("out", 0.0)), out, 1.0 - exp(-8.0 * delta))
	e.state.a += turn * lerpf(1.0, big_turn, e.state.out) * delta
	var half: float = lerpf(lerpf(apart_min, apart_max, 0.5 + 0.5 * sin(e.clock * 0.9)), big_apart, e.state.out) * 0.5
	var arms: PackedFloat32Array = e.state.get("arms", PackedFloat32Array([0.0, 0.0]))
	var ends: PackedVector2Array = []
	for i: int in 2:  # each reaches as far as the terrain lets it
		var d: Vector2 = Vector2.from_angle(e.state.a + PI * i)
		arms[i] = minf(move_toward(arms[i], half, 900.0 * delta), maxf(0.0, FoeKit.beam_length(solids, mid, d, half + e.def.radius) - e.def.radius))
		ends.append(mid + d * arms[i])
	e.state.arms = arms
	if solids != null:
		for i: int in 2:
			ends[i] = solids.push_out(ends[i], e.def.radius)
	e.position = ends[0]
	e.parts = [ends[1]]
	e.part_radius = [e.def.radius]
	e.vel = Vector2.ZERO
	if on and near:
		FoeKit.hurt_line(combat, ends[0], ends[1], 7.0)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	if e.parts.is_empty():
		return true
	var other: Vector2 = e.parts[0] - e.position
	if float(e.state.get("beam", 0.0)) > off_time:
		FoeKit.beam(e, Vector2.ZERO, other, 13.0, e.def.color, t)
	elif e.tell > 0.0 and int(t * 24.0) % 2 == 0:
		e.draw_line(Vector2.ZERO, other, Color(e.def.color, 0.7), 3.0)
	else:
		e.draw_dashed_line(Vector2.ZERO, other, Color(e.def.color, 0.35), 2.0, 12.0)
	for p: Vector2 in [Vector2.ZERO, other]:
		FoeKit.disc(e, p, r, col, 3.0)
		for i: int in 3:  # prongs round it
			var a: float = t * 3.0 + TAU * i / 3.0
			e.draw_arc(p, r * 1.35, a, a + 1.1, 8, FoeKit.INK, 5.0)
		FoeKit.eye(e, p, r * 0.5, (other * 0.5 - p).normalized())
	return true
