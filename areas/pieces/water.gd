@tool
class_name Water
extends Node2D
## A body of water (plans/water.md). Its surface runs from `left` to `right` at `surface_y` (in
## its own space) and the body fills down `depth` px below it. The surface is a row of springs
## (SpringRow): pushes make waves that travel, bounce off both ends and die out. Drawn with
## fx/water.gdshader (bands and halftone with depth, what's behind seen bent, a light band under
## an ink surface line) and lit with its layer's look (Area.track_look). In the editor it draws at
## rest. Only the columns around the view step, and none while they're calm.

const SHADER: Shader = preload("res://fx/water.gdshader")
const GROUP: StringName = &"water"
## The springs step at this rate whatever the physics rate, so the tuning doesn't depend on it.
const STEP: float = 1.0 / 60.0
## Columns this far past the view's edges step too (waves leaving the view aren't cut off).
const MARGIN: float = 640.0
## Near rest: a column within this of rest (and slower than it) counts as calm.
const CALM: float = 0.05

@export_group("Surface")
@export var left: float = 0.0:
	set(v):
		left = v
		_rebuild()
@export var right: float = 1000.0:
	set(v):
		right = v
		_rebuild()
@export var surface_y: float = 0.0:
	set(v):
		surface_y = v
		_redraw()
## How far below the surface the body is drawn (take it past the bottom of the area).
@export_range(10, 4000, 1, "suffix:px") var depth: float = 300.0:
	set(v):
		depth = v
		_redraw()

@export_group("Springs")
## Room between columns (smaller: smoother waves, more work).
@export_range(2, 64, 1, "suffix:px") var spacing: float = 8.0:
	set(v):
		spacing = v
		_rebuild()
## How hard each column springs back to rest.
@export_range(0, 0.5, 0.001) var stiffness: float = 0.006:
	set(v):
		stiffness = v
		_tune()
## How fast waves die out.
@export_range(0, 0.5, 0.001) var damping: float = 0.003:
	set(v):
		damping = v
		_tune()
## How much each column pulls its neighbours (how fast waves travel; keep under 0.5).
@export_range(0, 0.49, 0.001) var spread: float = 0.2:
	set(v):
		spread = v
		_tune()
@export_range(1, 12, 1) var passes: int = 2:
	set(v):
		passes = v
		_tune()
## A small travelling wobble on top, so still water isn't dead flat (px; 0: flat).
@export_range(0, 20, 0.1, "suffix:px") var idle_wave: float = 1.5
@export_range(20, 2000, 1, "suffix:px") var idle_length: float = 260.0
@export_range(0, 10, 0.01) var idle_speed: float = 0.9

@export_group("Look")
@export var surface_color: Color = Color("#6ba8b3"):
	set(v):
		surface_color = v
		_look()
@export var deep_color: Color = Color("#122138"):
	set(v):
		deep_color = v
		_look()
## Fully deep this far below the surface.
@export_range(10, 2000, 1, "suffix:px") var deep_at: float = 240.0:
	set(v):
		deep_at = v
		_look()
@export_range(1, 6, 1) var bands: int = 3:
	set(v):
		bands = v
		_look()
@export_range(1, 30, 0.5, "suffix:px") var halftone_size: float = 6.0:
	set(v):
		halftone_size = v
		_look()
## How far what's behind the water is bent (screen px).
@export_range(0, 40, 0.5, "suffix:px") var refraction: float = 6.0:
	set(v):
		refraction = v
		_look()
## How much of what's behind shows through near the surface.
@export_range(0, 1, 0.01) var clear: float = 0.55:
	set(v):
		clear = v
		_look()
@export var foam_color: Color = Color("#c8ebe6"):
	set(v):
		foam_color = v
		_look()
@export_range(0, 40, 0.5, "suffix:px") var foam_width: float = 5.0:
	set(v):
		foam_width = v
		_look()
@export var ink_color: Color = Color.BLACK:
	set(v):
		ink_color = v
		_redraw()

var springs: SpringRow = SpringRow.new()
var _mat: ShaderMaterial
var _body: Node2D
var _ink: Node2D
var _area: Area
var _t: float = 0.0
var _acc: float = 0.0
## Scratch arrays for the body's mesh (kept between frames).
var _pts: PackedVector2Array = PackedVector2Array()
var _uvs: PackedVector2Array = PackedVector2Array()
var _cols: PackedColorArray = PackedColorArray()
var _idx: PackedInt32Array = PackedInt32Array()
var _top: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	add_to_group(GROUP)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	# The body and the ink line are internal children: never saved, and the area's light
	# (Area.light_tree) leaves them alone, so the body keeps its own shader.
	_body = Node2D.new()
	_body.material = _mat
	_body.draw.connect(_draw_body)
	add_child(_body, false, INTERNAL_MODE_FRONT)
	_ink = Node2D.new()
	_ink.draw.connect(_draw_ink)
	add_child(_ink, false, INTERNAL_MODE_FRONT)
	_rebuild()
	_look()
	if Engine.is_editor_hint():
		set_physics_process(false)
		set_process(false)
		return
	_area = Area.current(self)
	if _area != null:
		_area.track_look(_mat, self)


func _exit_tree() -> void:
	if _area != null and _mat != null:
		_area.untrack_look(_mat)


func columns() -> int:
	return springs.size()


## The room between columns as laid out (the given spacing, stretched so the last is at `right`).
func column_step() -> float:
	return (right - left) / maxf(columns() - 1, 1)


static func columns_for(width: float, step: float) -> int:
	return maxi(ceili(maxf(width, 0.0) / maxf(step, 1.0)) + 1, 2)


## The small idle wobble at x and time t (px, y down). 0 when amplitude is 0.
static func idle_at(x: float, t: float, amplitude: float, length: float, speed: float) -> float:
	if amplitude <= 0.0:
		return 0.0
	var k: float = TAU / maxf(length, 1.0)
	return amplitude * (0.6 * sin(x * k - t * speed) + 0.4 * sin(x * k * 2.3 + t * speed * 1.7))


## The surface's offset from rest at x (own space, y down): the springs, blended between the two
## nearest columns, plus the idle wobble.
func height_at(x: float) -> float:
	return springs.height_at_column((x - left) / column_step()) + idle_at(x, _t, idle_wave, idle_length, idle_speed)


## The surface's y at x (own space).
func surface_at(x: float) -> float:
	return surface_y + height_at(x)


## True when x (own space) is over this water.
func covers(x: float) -> bool:
	return x >= left and x <= right


## Pushes the surface down at x (own space; negative strength pulls it up): a debug poke.
## SW2's disturb() replaces this with a soft, sized push.
func poke(x: float, strength: float) -> void:
	var c: int = roundi((x - left) / column_step())
	springs.push(c, strength)
	springs.push(c - 1, strength * 0.5)
	springs.push(c + 1, strength * 0.5)


## The water whose surface covers global x, or null.
static func at(tree: SceneTree, global_x: float) -> Water:
	for n: Node in tree.get_nodes_in_group(GROUP):
		var w: Water = n as Water
		if w != null and w.covers(w.to_local(Vector2(global_x, 0.0)).x):
			return w
	return null


## The columns from..to (to exclusive) within the view, plus `pad` px each side.
func _view_columns(pad: float) -> Vector2i:
	var n: int = columns()
	if Engine.is_editor_hint() or not is_inside_tree():
		return Vector2i(0, n)
	var inv: Transform2D = get_viewport().get_canvas_transform().affine_inverse()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var a: float = to_local(inv * Vector2.ZERO).x - pad
	var b: float = to_local(inv * vp).x + pad
	var s: float = column_step()
	return Vector2i(clampi(floori((a - left) / s), 0, n), clampi(ceili((b - left) / s) + 1, 0, n))


func _physics_process(delta: float) -> void:
	_acc = minf(_acc + delta, STEP * 4.0)
	if _acc < STEP:
		return
	var w: Vector2i = _view_columns(MARGIN)
	if springs.is_calm(CALM, w.x, w.y):
		springs.settle(w.x, w.y)
		_acc = 0.0
		return
	while _acc >= STEP:
		_acc -= STEP
		springs.step(w.x, w.y)


func _process(delta: float) -> void:
	_t += delta
	_mat.set_shader_parameter(&"time", _t)
	_redraw()


func _rebuild() -> void:
	if not is_node_ready():
		return
	springs.resize(columns_for(right - left, spacing))
	_tune()
	_redraw()


func _tune() -> void:
	springs.stiffness = stiffness
	springs.damping = damping
	springs.spread = spread
	springs.passes = passes


func _look() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter(&"surface_color", surface_color)
	_mat.set_shader_parameter(&"deep_color", deep_color)
	_mat.set_shader_parameter(&"deep_at", deep_at)
	_mat.set_shader_parameter(&"bands", float(bands))
	_mat.set_shader_parameter(&"halftone_size", halftone_size)
	_mat.set_shader_parameter(&"refraction", refraction)
	_mat.set_shader_parameter(&"clear", clear)
	_mat.set_shader_parameter(&"foam_color", foam_color)
	_mat.set_shader_parameter(&"foam_width", foam_width)
	_redraw()


func _redraw() -> void:
	if _body != null:
		_body.queue_redraw()
		_ink.queue_redraw()


## The surface points of columns w.x..w.y-1 into _top.
func _surface_points(w: Vector2i) -> void:
	var s: float = column_step()
	var m: int = w.y - w.x
	_top.resize(maxi(m, 0))
	for k: int in m:
		var i: int = w.x + k
		var x: float = left + i * s
		_top[k] = Vector2(x, surface_y + springs.h[i] + idle_at(x, _t, idle_wave, idle_length, idle_speed))


func _draw_body() -> void:
	var w: Vector2i = _view_columns(spacing * 2.0)
	if w.y - w.x < 2:
		return
	_surface_points(w)
	var m: int = _top.size()
	var bottom: float = surface_y + depth
	_pts.resize(m * 2)
	_uvs.resize(m * 2)
	if _cols.size() != m * 2:
		_cols.resize(m * 2)
		_cols.fill(Color.WHITE)
	for k: int in m:
		var p: Vector2 = _top[k]
		_pts[k * 2] = p
		_pts[k * 2 + 1] = Vector2(p.x, bottom)
		_uvs[k * 2] = Vector2(p.x, 0.0)
		_uvs[k * 2 + 1] = Vector2(p.x, bottom - p.y)
	if _idx.size() != (m - 1) * 6:
		_idx.resize((m - 1) * 6)
		for k: int in m - 1:
			var a: int = k * 2
			_idx[k * 6] = a
			_idx[k * 6 + 1] = a + 2
			_idx[k * 6 + 2] = a + 1
			_idx[k * 6 + 3] = a + 1
			_idx[k * 6 + 4] = a + 2
			_idx[k * 6 + 5] = a + 3
	RenderingServer.canvas_item_add_triangle_array(_body.get_canvas_item(), _idx, _pts, _cols, _uvs)


func _draw_ink() -> void:
	var w: Vector2i = _view_columns(spacing * 2.0)
	if w.y - w.x < 2:
		return
	_surface_points(w)
	var px: float = 1.0
	if not Engine.is_editor_hint():
		px = 1.0 / maxf(get_viewport().get_canvas_transform().get_scale().y * global_scale.y, 0.0001)
	_ink.draw_polyline(_top, ink_color, Area.OUTLINE_PX * px, true)
