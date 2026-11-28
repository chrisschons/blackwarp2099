@tool
class_name WaterBackdrop
extends Node2D
## Deep water seen from below (plans/cloud-art.md, the ocean's far sea): a gradient from a Water's
## surface, wherever that is on screen, down past the screen's bottom edge, across the whole screen.
## Put it in a far layer after the far sea (`-1000 backdrop`): it covers the far sea's horizon and
## the sky below the near water's surface, while nearer layers (the big head) still show in front
## of it. Lit by the time of day (darker at night), no haze. Shows in the editor below the surface.

const SHADER: Shader = preload("res://fx/water_backdrop.gdshader")
## Gradient rows drawn (the gradient is sampled at these).
const ROWS: int = 24

## The water whose surface it hangs from (the near water, e.g. Layers/200/Water).
@export var water: NodePath:
	set(v):
		water = v
		_redraw()
## Top (just under the surface) to bottom: dark, light, darker.
@export var gradient: Gradient:
	set(v):
		if gradient != null and gradient.changed.is_connected(_redraw):
			gradient.changed.disconnect(_redraw)
		gradient = v
		if gradient != null and not gradient.changed.is_connected(_redraw):
			gradient.changed.connect(_redraw)
		_redraw()
## How far the gradient runs below the surface (the water's px); its last colour carries on below.
@export_range(50, 4000, 1, "suffix:px") var depth: float = 900.0:
	set(v):
		depth = v
		_redraw()

var _mat: ShaderMaterial
var _drawer: Node2D
var _area: Area


func _ready() -> void:
	if gradient == null:
		gradient = default_gradient()
	process_priority = 1001  # after the area has placed its layers this frame
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	# An internal child draws it: never saved, and the area's light leaves it alone (no haze); it
	# takes the light through track_look.
	_drawer = Node2D.new()
	_drawer.material = _mat
	_drawer.draw.connect(_draw_fill)
	add_child(_drawer, false, INTERNAL_MODE_FRONT)
	_area = Area.current(self)
	if _area != null and _area.is_inside_tree() and not Engine.is_editor_hint():
		_area.track_look(_mat, self)


func _exit_tree() -> void:
	if _area != null and _mat != null and not Engine.is_editor_hint():
		_area.untrack_look(_mat)


func _process(_delta: float) -> void:
	if _drawer != null and not Engine.is_editor_hint():
		_drawer.queue_redraw()


func _redraw() -> void:
	if _drawer != null:
		_drawer.queue_redraw()


## Dark, light, darker.
static func default_gradient() -> Gradient:
	var g: Gradient = Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color("#1f3d55"), Color("#3e7189"), Color("#0a1524")])
	return g


## The rows of the fill between screen heights `top` (the surface) and `bottom` (the gradient's
## end), out to `screen_bottom`: [y, colour] pairs, top to bottom, in screen px.
static func rows(g: Gradient, top: float, bottom: float, screen_bottom: float, n: int = ROWS) -> Array:
	var out: Array = []
	if top >= screen_bottom:
		return out
	for i: int in n + 1:
		var u: float = float(i) / float(n)
		out.append([lerpf(top, bottom, u), g.sample(u)])
	if bottom < screen_bottom:
		out.append([screen_bottom, g.sample(1.0)])
	return out


func _water() -> Water:
	return get_node_or_null(water) as Water if not water.is_empty() and is_inside_tree() else null


func _draw_fill() -> void:
	var w: Water = _water()
	if w == null or gradient == null:
		return
	var to_local: Transform2D
	var screen: Rect2
	if Engine.is_editor_hint():
		# The editor: in the area's own space (layers aren't scaled there), across the area.
		to_local = global_transform.affine_inverse()
		var a: Area = Area.current(self)
		var wide: float = a.size.x if a != null else 4000.0
		screen = Rect2(Vector2(-wide, -1e5), Vector2(wide * 3.0, 2e5))
		var top_g: Vector2 = w.to_global(Vector2(0.0, w.surface_y))
		var bot_g: Vector2 = w.to_global(Vector2(0.0, w.surface_y + depth))
		_fill(rows(gradient, top_g.y, bot_g.y, bot_g.y + 2000.0), screen.position.x, screen.end.x, to_local)
		return
	to_local = get_global_transform_with_canvas().affine_inverse()
	screen = get_viewport().get_visible_rect()
	var wc: Transform2D = w.get_global_transform_with_canvas()
	var top: float = (wc * Vector2(0.0, w.surface_y)).y
	var bottom: float = (wc * Vector2(0.0, w.surface_y + depth)).y
	_fill(rows(gradient, top, bottom, screen.end.y + 2.0), screen.position.x - 2.0, screen.end.x + 2.0, to_local)


## Quads between rows, `x0`–`x1` wide (screen px), drawn in this node's space.
func _fill(r: Array, x0: float, x1: float, to_local: Transform2D) -> void:
	for i: int in r.size() - 1:
		var ya: float = r[i][0]
		var yb: float = r[i + 1][0]
		if yb <= ya:
			continue
		var ca: Color = r[i][1]
		var cb: Color = r[i + 1][1]
		_drawer.draw_polygon(PackedVector2Array([to_local * Vector2(x0, ya), to_local * Vector2(x1, ya),
			to_local * Vector2(x1, yb), to_local * Vector2(x0, yb)]), PackedColorArray([ca, ca, cb, cb]))
