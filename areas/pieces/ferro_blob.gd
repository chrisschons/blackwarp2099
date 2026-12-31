@tool
class_name FerroBlob
extends Node2D
## A floating drop of coloured ferrofluid. Its spikes rise and crowd toward you as you come near, as if you
## were the magnet, and beads of it hang in the air round it. Scenery: you fly through it.

@export_range(20, 800, 5, "suffix:px") var radius: float = 130.0
@export_range(6, 60) var spikes: int = 26
## How long the spikes are at rest, and how much longer facing you up close (shares of the radius).
@export_range(0, 1, 0.01) var rest: float = 0.14
@export_range(0, 3, 0.05) var pull: float = 0.95
## You're felt from this far off its edge.
@export_range(50, 3000, 10, "suffix:px") var notice: float = 620.0
@export_range(0, 12) var beads: int = 5
@export var color: Color = Color("#ff3fa4")
@export var color_2: Color = Color("#3fd8ff")
@export var seed: int = 1

var _t: float = 0.0
var _toward: Vector2 = Vector2.ZERO  ## which way you are, as long as how strongly it feels you (0..1)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var a: Area = Area.current(self)
	var r: float = radius * 2.6
	if a != null and not (global_transform * Rect2(-r, -r, r * 2.0, r * 2.0)).intersects(a.view_rect()):
		return
	if Combat.current == null or Combat.current.player == null or Combat.frozen():
		return
	_t += delta
	var to: Vector2 = to_local(Combat.current.player.global_position)
	var near: float = clampf(1.0 - (to.length() - radius) / notice, 0.0, 1.0)
	_toward = _toward.lerp(to.normalized() * near, 1.0 - exp(-7.0 * delta))
	queue_redraw()


## How long the spike pointing `way` is (a share of the radius), feeling you `toward`.
static func spike(way: Vector2, toward: Vector2, least: float, most: float) -> float:
	var near: float = toward.length()
	if near < 0.001:
		return least
	return least + most * near * pow(maxf(0.0, way.dot(toward / near)), 3.0)


func _draw() -> void:
	var out: PackedVector2Array = []
	var cols: PackedColorArray = []
	for i: int in spikes:
		for q: int in 6:  # up one side of a spike and down the other, hollow like a pulled drop
			var a: float = TAU * (i + q / 6.0) / spikes
			var way: Vector2 = Vector2.from_angle(a)
			var tall: float = spike(Vector2.from_angle(TAU * (i + 0.5) / spikes), _toward, rest, pull) * (0.8 + 0.2 * sin(_t * 2.0 + i * 1.9 + seed))
			var up: float = pow(1.0 - absf(q / 6.0 - 0.5) * 2.0, 2.4)
			var wob: float = 1.0 + 0.03 * sin(a * 3.0 + _t * 1.1 + seed)
			out.append(way * radius * (wob + tall * up))
			cols.append(color.lerp(color_2, clampf(0.5 + 0.5 * sin(a + _t * 0.35 + seed) + up * tall * 0.4, 0.0, 1.0)))
	var pts: PackedVector2Array = [Vector2.ZERO]
	pts.append_array(out)
	var fan: PackedColorArray = [color]
	fan.append_array(cols)
	var ids: PackedInt32Array = []
	for i: int in out.size():
		ids.append_array([0, i + 1, (i + 1) % out.size() + 1])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), ids, pts, fan)
	var line: PackedVector2Array = out.duplicate()
	line.append(out[0])
	draw_polyline(line, InkPen.INK, maxf(4.0, radius * 0.035))
	var shine: PackedVector2Array = []
	for i: int in 9:
		shine.append(Vector2.from_angle(lerpf(-2.7, -1.7, i / 8.0)) * radius * 0.76)
	draw_polyline(shine, Color.WHITE, radius * 0.09)
	draw_circle(Vector2.from_angle(-1.45) * radius * 0.76, radius * 0.045, Color.WHITE)
	for i: int in beads:
		var a: float = TAU * i / beads + _t * (0.12 + 0.03 * (i % 3)) + seed
		var c: Vector2 = Vector2.from_angle(a) * radius * (1.5 + 0.25 * sin(i * 2.3 + _t * 0.6)) + _toward * radius * 0.35
		var r: float = radius * (0.07 + 0.05 * (i % 3))
		draw_circle(c, r + maxf(3.0, radius * 0.025), InkPen.INK)
		draw_circle(c, r, color_2 if i % 2 else color)
		draw_circle(c + Vector2(-0.35, -0.35) * r, r * 0.25, Color.WHITE)
