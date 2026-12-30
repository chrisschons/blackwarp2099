@tool
class_name GateBrain
extends CycleBrain
## The Odd. A door, with nothing behind it. It stands upright, taller than the room feels, and slides at you: the only way past is through the hole in it, and the
## hole moves up and down. Shoot its two eyes, or the frame, whatever you can reach.

@export_range(50, 2000, 10, "suffix:px") var tall: float = 470.0
@export_range(20, 600, 5, "suffix:px") var hole: float = 135.0
@export_range(0, 3000, 10, "suffix:px/s") var slides: float = 520.0
@export_range(0, 10, 0.05, "suffix:s") var slide_time: float = 1.9
const BLOCKS: int = 12


func draw_reach() -> float:
	return tall


## The middle of its hole, from its own middle.
func hole_y(e: Enemy) -> float:
	return sin(e.clock * 1.15) * (tall - hole) * 0.75


func cruise(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	e.vel += (Vector2(to.x - FoeArt.side_of(to) * keep, to.y) * 3.0).limit_length(speed * 4.0) * delta
	Motions.separate(e, combat.enemies, 700.0, 900.0, delta)
	Motions.cap(e, speed, 1.0)


func begin(e: Enemy, _combat: Combat, to: Vector2) -> float:
	e.state.way = FoeArt.side_of(to)
	Sfx.play(&"release_full", e.position)
	return slide_time


func act(e: Enemy, _combat: Combat, _to: Vector2, _delta: float) -> void:
	var u: float = since(e) / slide_time
	e.vel = Vector2(float(e.state.way) * slides * smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.85, 1.0, u)), 0.0)


func always(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	FoeKit.turn_to(e, e.state.get("way", FoeArt.side_of(to)) if busy(e) else to.x, delta)
	var pts: PackedVector2Array = []
	var radii: PackedFloat32Array = []
	for i: int in BLOCKS:
		var y: float = lerpf(-tall, tall, (i + 0.5) / BLOCKS)
		if absf(y - hole_y(e)) > hole * 0.5 + 14.0:
			pts.append(e.position + Vector2(0, y))
			radii.append(tall / BLOCKS)
	e.parts = pts
	e.part_radius = radii
	if absf(to.x) < 34.0 + combat.player.radius() and absf(to.y) < tall and absf(to.y - hole_y(e)) > hole * 0.5 - combat.player.radius() and not e.confused():
		combat.hurt_player(Vector2(FoeArt.side_of(to), 0))


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var s: float = e.state.get("side", 1.0)
	var y: float = hole_y(e)
	var top: Vector2 = Vector2(-tall, y - hole * 0.5)
	var low: Vector2 = Vector2(y + hole * 0.5, tall)
	if e.tell > 0.0:
		e.draw_rect(Rect2(0.0 if s > 0.0 else -900.0, -tall, 900.0, y - hole * 0.5 + tall), Color(e.def.color, 0.05 + 0.1 * e.tell))
		e.draw_rect(Rect2(0.0 if s > 0.0 else -900.0, y + hole * 0.5, 900.0, tall - y - hole * 0.5), Color(e.def.color, 0.05 + 0.1 * e.tell))
	for part: Vector2 in [top, low]:
		var mid: float = (part.x + part.y) * 0.5
		var h: float = (part.y - part.x) * 0.5
		if h < 6.0:
			continue
		FoeArt.box(e, Vector2(0, mid), Vector2(30.0, h), FoeKit.blink(col, e.tell), 0.0, 6.0)
		FoeArt.box(e, Vector2(0, mid), Vector2(15.0, maxf(4.0, h - 16.0)), col.darkened(0.3), 0.0, 3.0)
		for i: int in int(h / 32.0):
			e.draw_circle(Vector2(s * 23.0, mid - h + 32.0 + i * 64.0), 5.0, FoeKit.CREAM)
	for k: float in [-1.0, 1.0]:  # the lips of the hole, each with an eye
		var lip: Vector2 = Vector2(0, y + k * (hole * 0.5 + 6.0))
		FoeArt.box(e, lip, Vector2(43.0, 12.0), Color("#ffd447"), 0.0, 5.0)
		FoeKit.eye(e, lip + Vector2(s * 12.0, k * 34.0), 19.0, Combat.current.player.position - e.position)
	return true
