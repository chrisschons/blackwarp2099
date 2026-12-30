class_name QuillWarp
extends Node2D
## What a loop of the Quill's ink tears open into (behaviours/specials/quill.gd): it drags enemies and their
## shots in and hurts every enemy touching it, then shuts. Your own version of the Scribe's WarpAnomaly, in the
## Quill's colour so you can tell them apart. A child of Zones, so it goes with the area.

const OPENS: float = 0.25
const SHUTS: float = 0.35
## Hurts this often.
const TICK: float = 0.2
const INK: Color = Color("#0b0a12")

var loop: PackedVector2Array = []
var radius: float = 80.0
var reach: float = 280.0
var pull: float = 2400.0
var life: float = 2.0
var dps: float = 10.0
var color: Color = Color.WHITE
var source: HitSource
var t: float = 0.0
var _tick: float = TICK


func _ready() -> void:
	add_to_group(AtmosphereDef.GLOW)
	z_index = -1
	Sfx.play(&"tear", position)


## A loop's size: how far its points are from its middle, on average.
static func size_of(of: PackedVector2Array) -> float:
	var middle: Vector2 = WarpAnomaly.middle(of)
	var out: float = 0.0
	for p: Vector2 in of:
		out += p.distance_to(middle) / of.size()
	return out


## How open it is, 0 to 1.
func opened() -> float:
	return smoothstep(0.0, OPENS, t) * (1.0 - smoothstep(life - SHUTS, life, t))


func _physics_process(delta: float) -> void:
	var combat: Combat = Combat.current
	if combat == null or Combat.frozen():
		return
	t += delta
	if t >= life:
		queue_free()
		return
	queue_redraw()
	var k: float = opened()
	_tick -= delta
	var hurts: bool = _tick <= 0.0
	if hurts:
		_tick += TICK
	for e: Enemy in combat.enemies.duplicate():
		if not is_instance_valid(e) or not e.alive():
			continue
		var to: Vector2 = position - e.position
		var d: float = maxf(to.length(), 0.001)
		if d < reach and e.def.mass > 0.0:  # (easing off in the middle, so it holds them there)
			e.vel += to / d * (1.0 - d / reach) * minf(1.0, d / 30.0) * pull * k * delta
		if hurts and e.touches(position, radius * k):
			combat.damage_enemy(e, dps * TICK * Combat.damage_scale(), Vector2.ZERO, 0.0, 0.0, 0.0, true, source)
			combat.fx.sparks(e.position, color, 2, 0.4)
	combat.bullets.pull_enemy_shots(position, reach, 3000.0 * k * delta)


func _draw() -> void:
	var k: float = opened()
	if k <= 0.01:
		return
	for i: int in 22:  # what's being dragged in
		var u: float = fposmod(i * 0.618 + t * 0.9, 1.0)
		var a: float = fposmod(sin(i * 12.99) * 4375.85, TAU) + u * 2.2
		var from: float = lerpf(reach * 0.9, radius, u)
		var fade: float = sin(u * PI) * k
		var p: Vector2 = Vector2.from_angle(a) * from
		var q: Vector2 = Vector2.from_angle(a - 0.1) * (from + 20.0 + 24.0 * u)
		draw_line(p, q, Color(INK, fade * 0.85), 5.0)
		draw_line(p, q, Color(color, fade), 2.0)
	var hole: PackedVector2Array = []
	for i: int in 48:
		var a: float = TAU * i / 48.0
		hole.append(Vector2.from_angle(a) * radius * k * (1.0 + 0.06 * sin(a * 5.0 + t * 9.0) + 0.04 * sin(a * 8.0 - t * 13.0)))
	draw_colored_polygon(hole, color.darkened(0.86))
	hole.append(hole[0])
	draw_polyline(hole, INK, 12.0)
	draw_polyline(hole, color, 5.0)
	for arm: int in 3:  # it turns
		var swirl: PackedVector2Array = []
		for i: int in 12:
			var u: float = i / 11.0
			swirl.append(Vector2.from_angle(TAU * arm / 3.0 - t * 5.0 + u * 2.6) * radius * k * lerpf(0.92, 0.3, u))
		draw_polyline(swirl, color.darkened(0.5), 5.0)
	draw_circle(Vector2.ZERO, radius * 0.3 * k + 3.0, color)
	draw_circle(Vector2.ZERO, radius * 0.3 * k, Color.BLACK)
