@tool
class_name HiveBrain
extends EnemyBrain
## A floating nest: it hardly moves, and pours swarmers out of its holes, `at_once` a time, while fewer than
## `most` of its own are about (none while a dungeon room is full). Breaking it lets out the last of them.

@export var lets_out: EnemyDef
@export_range(0, 20, 0.1, "suffix:s") var every: float = 3.0
@export_range(1, 40, 1) var at_once: int = 9
@export_range(0, 100, 1) var most: int = 27
@export_range(0, 40, 1) var at_death: int = 9
## Between one coming out and the next.
@export_range(0, 1, 0.01, "suffix:s") var gap: float = 0.05
const TELL: float = 0.7


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	e.vel += Vector2(cos(e.clock * 0.7), sin(e.clock * 1.1)) * speed * delta * 3.0
	Motions.cap(e, speed, 1.0)
	var brood: Array = (e.state.get("brood", []) as Array).filter(func(o: Variant) -> bool: return is_instance_valid(o) and (o as Enemy).alive())
	e.state.brood = brood
	e.tell = 0.0
	var full: bool = brood.size() >= most or combat.enemies.filter(func(o: Enemy) -> bool: return o.is_foe()).size() >= DungeonRun.crowd(10000)
	if int(e.state.get("pouring", 0)) > 0:
		_pour(e, combat, to, brood, full, delta)
		return
	if to.length() > sight or e.confused() or full:
		e.fire = maxf(e.fire, TELL)
		return
	e.fire -= delta
	if e.fire < TELL:
		e.tell = 1.0 - maxf(0.0, e.fire) / TELL
	if e.fire <= 0.0:
		e.fire = every
		e.state.pouring = at_once
		e.state.gap = 0.0


## One after another, out of whichever hole.
func _pour(e: Enemy, combat: Combat, to: Vector2, brood: Array, full: bool, delta: float) -> void:
	e.tell = 1.0
	e.state.gap -= delta
	while e.state.gap <= 0.0 and int(e.state.pouring) > 0:
		e.state.gap += maxf(gap, 0.001)
		e.state.pouring = 0 if full or brood.size() >= most else int(e.state.pouring) - 1
		if full or brood.size() >= most:
			return
		var d: Vector2 = Vector2.from_angle(to.angle() + randf_range(-1.3, 1.3))
		brood.append(spawn(e, lets_out, e.position + d * e.def.radius * 1.2, d * randf_range(300.0, 520.0)))
		combat.fx.ink(e.position + d * e.def.radius, d, e.def.color, 2, 0.8)


func died(e: Enemy, _combat: Combat) -> void:
	for i: int in at_death:
		var d: Vector2 = Vector2.from_angle(TAU * i / maxi(1, at_death) - PI / 2.0)
		spawn(e, lets_out, e.position + d * e.def.radius * 0.6, d * 420.0)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var throb: float = 1.0 + 0.03 * sin(t * 4.0) + e.tell * 0.12
	e.draw_line(Vector2(0, -r), Vector2(sin(t) * 4.0, -r * 1.5), FoeKit.INK, 8.0)
	e.draw_set_transform(Vector2.ZERO, sin(t * 1.3) * 0.06, Vector2(throb, throb))
	var shell: PackedVector2Array = []
	for i: int in 14:
		var a: float = TAU * i / 14.0
		shell.append(Vector2(cos(a) * r * 0.95, sin(a) * r * 1.12) * (1.0 + 0.05 * sin(a * 5.0)))
	FoeKit.poly(e, shell, col, 4.0)
	for i: int in 4:  # layers
		var y: float = lerpf(-r * 0.65, r * 0.75, i / 3.0)
		var w: float = sqrt(maxf(0.0, 1.0 - pow(y / (r * 1.12), 2.0))) * r * 0.9
		e.draw_arc(Vector2(0, y - r * 0.25), w, 0.25, PI - 0.25, 12, Color(FoeKit.INK, 0.55), 3.0)
	for q: Vector2 in [Vector2(-0.38, -0.3), Vector2(0.4, -0.1), Vector2(-0.12, 0.42)]:  # holes, eyes shining in them
		FoeKit.disc(e, q * r, r * (0.2 + 0.07 * e.tell), FoeKit.INK)
		e.draw_circle(q * r, r * (0.05 + 0.1 * e.tell), Color("#ffe36a"))
	e.draw_set_transform(Vector2.ZERO)
	return true
