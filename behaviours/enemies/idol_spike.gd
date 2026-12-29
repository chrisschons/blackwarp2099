@tool
class_name IdolSpike
extends Node2D
## A barbed stone spike standing on the ground. An Idol's fist that comes down on it (or claps into it) is stuck
## fast, and the Idol stunned, till it pulls free: that breaks the spike, and it grows again. Put some in an area
## where an Idol lives, base at the origin; with none there, the Idol brings its own (IdolBrain).

@export_range(20, 600, 5, "suffix:px") var tall: float = 150.0
@export_range(10, 200, 5, "suffix:px") var wide: float = 46.0
@export_range(0, 120, 0.5, "suffix:s") var regrows: float = 9.0

const GROUP: StringName = &"idol_spikes"
const STONE: Color = Color("#8f7f9e")
const GOLD: Color = Color("#f2b632")

## The Idol that brought it (it goes with it). None: it belongs to the area.
var owned_by: Enemy
var _brought: bool = false
var _grown: float = 0.0
var _broken: float = 0.0
var _held: bool = false
var _t: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	z_index = -1
	_brought = owned_by != null
	if Engine.is_editor_hint() or not _brought:
		_grown = 1.0


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or Combat.frozen():
		return
	if _brought and (not is_instance_valid(owned_by) or not owned_by.alive()):
		queue_free()
		return
	_t += delta
	if _broken > 0.0:
		_broken -= delta
	else:
		_grown = move_toward(_grown, 1.0, delta * 1.6)
	queue_redraw()


## Can a fist get stuck on it now?
func up() -> bool:
	return _broken <= 0.0 and _grown > 0.8 and not _held


func tip() -> Vector2:
	return position + Vector2(0, -tall)


## Is a hand at p (radius r) on it?
func catches(p: Vector2, r: float) -> bool:
	return up() and Geometry2D.get_closest_point_to_segment(p, position, tip()).distance_to(p) < r + wide * 0.25


## A hand is stuck on it, or (false) has pulled free, which breaks it.
func hold(on: bool) -> void:
	_held = on
	if on:
		return
	_broken = regrows
	_grown = 0.0
	if Combat.current != null:
		FoeKit.dirt(Combat.current, position + Vector2(0, -tall * 0.4), Vector2.UP, 18, 1.6)
		Combat.current.fx.sparks(tip(), GOLD, 12, 1.4)
		Sfx.play(&"ice_shatter", position)


## Grows up again somewhere else.
func move_to(at: Vector2) -> void:
	position = at
	_grown = 0.0


func _draw() -> void:
	var k: float = ease(_grown, 0.5)
	for i: int in 5:  # the stump it stands in
		var x: float = (i - 2) * wide * 0.42
		draw_circle(Vector2(x, 0), wide * 0.34 + 3.0, FoeKit.INK)
	for i: int in 5:
		draw_circle(Vector2((i - 2) * wide * 0.42, 0), wide * 0.34, STONE.darkened(0.35))
	if k <= 0.03:
		return
	var shake: float = sin(_t * 60.0) * 3.0 if _held else 0.0
	for side: Array in [[-0.55, 0.5, -0.34], [0.6, 0.42, 0.3]]:  # two small ones beside it
		var base: Vector2 = Vector2(side[0] * wide, 0)
		_spike(base, base + Vector2(side[2] * wide, -tall * side[1] * k), wide * 0.26, STONE.darkened(0.2))
	_spike(Vector2.ZERO, Vector2(shake, -tall * k), wide * 0.42, STONE)
	for i: int in 3:  # barbs
		var y: float = -tall * k * (0.35 + i * 0.18)
		var s: float = 1.0 if i % 2 == 0 else -1.0
		var w: float = wide * 0.42 * (1.0 - (0.35 + i * 0.18))
		var barb: PackedVector2Array = [Vector2(s * w * 0.6, y - 8.0), Vector2(s * (w + wide * 0.42), y - 22.0 * k), Vector2(s * w * 0.8, y + 9.0)]
		draw_colored_polygon(barb, GOLD)
		barb.append(barb[0])
		draw_polyline(barb, FoeKit.INK, 3.0)
	if up():  # its tip glints: this is what you want over it
		draw_circle(Vector2(0, -tall), 5.0 + 2.5 * sin(_t * 5.0), GOLD.lightened(0.4))


func _spike(a: Vector2, b: Vector2, half: float, c: Color) -> void:
	var pts: PackedVector2Array = [a + Vector2(-half, 6), b, a + Vector2(half, 6)]
	draw_colored_polygon(pts, c)
	draw_colored_polygon([a + Vector2(half * 0.2, 6), b, a + Vector2(half, 6)], c.darkened(0.25))
	pts.append(pts[0])
	draw_polyline(pts, FoeKit.INK, 4.0)
