@tool
class_name FarSea
extends Node2D
## Open water seen from far off: only its surface (fx/far_sea.gdshader). A band from the horizon
## (`surface_y`, its own space) down `depth`: the base gradient (top to bottom), long thin streaks
## in rows that crowd toward the horizon, and a glitter path under the brightest sun or moon above
## the horizon (the area's Backdrop.glint, read each frame). Put it in a far layer (`-1000 backdrop`), anchor the Backdrop's horizon to
## it (horizon_y = surface_y), and keep the near Water in front. Scenery only: nothing swims in it.
## Lit and hazed like any art at its depth (Area.track_look). Shows in the editor.

const SHADER: Shader = preload("res://fx/far_sea.gdshader")

@export_group("Surface")
@export var left: float = -1600.0:
	set(v):
		left = v
		_redraw()
@export var right: float = 4200.0:
	set(v):
		right = v
		_redraw()
## The horizon (local y).
@export var surface_y: float = 0.0:
	set(v):
		surface_y = v
		_redraw()
## How far down the band runs (take it past where the near water covers it).
@export_range(50, 4000, 1, "suffix:px") var depth: float = 1600.0:
	set(v):
		depth = v
		_redraw()

@export_group("Look")
## The base colour from the horizon (left, the top) to the band's bottom (right).
@export var gradient: Gradient:
	set(v):
		gradient = v
		_set_gradient()
## The horizon's ink line (px; 0: none).
@export_range(0, 8, 0.25, "suffix:px") var line_px: float = 1.5:
	set(v):
		line_px = v
		_param(&"line_px", v)
@export var line_color: Color = Color("#1a1f33"):
	set(v):
		line_color = v
		_param(&"line_color", v)

## How much of its layer's haze it takes (1: like any art at its depth; lower keeps its colour).
@export_range(0, 1, 0.01) var haze: float = 0.4:
	set(v):
		haze = v
		_param(&"haze", v)

@export_group("Streaks")
@export var streak_color: Color = Color("#d1e6f2"):
	set(v):
		streak_color = v
		_param(&"streak_color", v)
## Rows from the horizon to the band's bottom (they crowd toward the horizon).
@export_range(4, 80, 1) var rows: float = 22.0:
	set(v):
		rows = v
		_param(&"rows", v)
## Share of each row's slots with a streak.
@export_range(0, 1, 0.01) var streak_amount: float = 0.45:
	set(v):
		streak_amount = v
		_param(&"streak_amount", v)
## Length on the nearest row (px; rows toward the horizon are shorter).
@export_range(10, 1000, 1, "suffix:px") var streak_length: float = 160.0:
	set(v):
		streak_length = v
		_param(&"streak_length", v)
## Thickness as a share of a row's height.
@export_range(0.02, 0.9, 0.01) var streak_thick: float = 0.16:
	set(v):
		streak_thick = v
		_param(&"streak_thick", v)
## Drift (px a second on the nearest row).
@export_range(-100, 100, 0.5, "suffix:px/s") var streak_speed: float = 6.0:
	set(v):
		streak_speed = v
		_param(&"streak_speed", v)

@export_group("Reflection")
## The reflection's strength (glitter and column; × the sun's or moon's).
@export_range(0, 2, 0.01) var glitter: float = 1.0:
	set(v):
		glitter = v
		_param(&"glitter", v)
## The glitter streaks in the path (they move with the streaks; 0: none, only the column).
@export_range(0, 2, 0.01) var sparkle: float = 1.0:
	set(v):
		sparkle = v
		_param(&"sparkle", v)
## Half width at the horizon (screen heights).
@export_range(0.005, 0.5, 0.005) var glitter_width: float = 0.04:
	set(v):
		glitter_width = v
		_param(&"glitter_width", v)
## How much wider it is at the band's bottom than at the horizon.
@export_range(1, 12, 0.1) var glitter_spread: float = 4.0:
	set(v):
		glitter_spread = v
		_param(&"glitter_spread", v)
@export_subgroup("Column")
## The body's mirror image: one bright column, this × the disc's width while it's high, widening
## to exactly the disc (a moon: its lit part) as it reaches the horizon; its edges warped by slow
## waves, with soft ripple lines across it (0: none, only the glitter).
@export_range(0, 4, 0.05) var column_width: float = 1.0:
	set(v):
		column_width = v
		_param(&"column_width", v)
## How far the waves push its edges about (share of the column's width).
@export_range(0, 1, 0.01) var ripple: float = 0.3:
	set(v):
		ripple = v
		_param(&"ripple", v)
## Ripple lines from the horizon to the band's bottom.
@export_range(4, 120, 1) var ripple_rows: float = 34.0:
	set(v):
		ripple_rows = v
		_param(&"ripple_rows", v)
## How fast the waves move.
@export_range(0, 8, 0.05) var ripple_speed: float = 1.2:
	set(v):
		ripple_speed = v
		_param(&"ripple_speed", v)
## How far down it reaches before fading out (share of the band's depth).
@export_range(0.05, 1, 0.01) var column_length: float = 0.85:
	set(v):
		column_length = v
		_param(&"column_length", v)
## The soft ripple lines across it (0: a solid shape).
@export_range(0, 1, 0.01) var ripple_lines: float = 1.0:
	set(v):
		ripple_lines = v
		_param(&"ripple_lines", v)

var _mat: ShaderMaterial
var _drawer: Node2D
var _area: Area


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	if gradient == null:
		gradient = default_gradient()
	_set_gradient()
	for p: StringName in [&"line_px", &"line_color", &"haze", &"streak_color", &"rows",
			&"streak_amount", &"streak_length", &"streak_thick", &"streak_speed", &"glitter", &"glitter_width",
			&"glitter_spread", &"column_width", &"ripple", &"ripple_rows", &"ripple_speed", &"column_length", &"ripple_lines", &"sparkle"]:
		_mat.set_shader_parameter(p, get(p))
	# An internal child draws it (never saved; the area's light skips internal children, so it keeps
	# its shader and gets the look through track_look).
	_drawer = Node2D.new()
	_drawer.material = _mat
	_drawer.draw.connect(_draw_sea)
	add_child(_drawer, false, INTERNAL_MODE_FRONT)
	_redraw()
	_area = Area.current(self)
	if _area != null and _area.is_inside_tree():
		if Engine.is_editor_hint():
			AtmosphereDef.set_look(_mat, _area.air().look(Area._depth_above(self)))
		else:
			_area.track_look(_mat, self)


func _process(_delta: float) -> void:
	if _mat == null:
		return
	var bd: Backdrop = _backdrop()
	var g: Dictionary = bd.glint() if bd != null else {}
	if g.is_empty():
		_mat.set_shader_parameter(&"glint_strength", 0.0)
		return
	_mat.set_shader_parameter(&"glint_uv", g.uv)
	_mat.set_shader_parameter(&"glint_strength", g.strength)
	_mat.set_shader_parameter(&"glint_color", g.color)
	_mat.set_shader_parameter(&"glint_radius", float(g.get("radius", 0.05)))
	_mat.set_shader_parameter(&"glint_span", g.get("span", Vector2(0.0, 1.0)))
	_mat.set_shader_parameter(&"glint_t", float(g.get("t", 0.0)))


func _backdrop() -> Backdrop:
	var a: Node = _area if _area != null else Area.current(self)
	if a == null:
		return null
	for c: Node in a.get_children():
		if c is Backdrop:
			return c
	return null


func _exit_tree() -> void:
	if _area != null and _mat != null and not Engine.is_editor_hint():
		_area.untrack_look(_mat)


## Horizon #9ebdd1 at the top to #2b5473 at the bottom.
static func default_gradient() -> Gradient:
	var g: Gradient = Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color("#9ebdd1"), Color("#2b5473")])
	return g


func _set_gradient() -> void:
	if _mat == null:
		return
	var t: GradientTexture1D = _mat.get_shader_parameter(&"base_tex") as GradientTexture1D
	if t == null:
		t = GradientTexture1D.new()
		t.width = 256
		_mat.set_shader_parameter(&"base_tex", t)
	t.gradient = gradient


## The streak row coordinate at `v` (0 horizon .. 1 the band's bottom): rows crowd toward the
## horizon (fx/far_sea.gdshader).
static func row_at(v: float, n: float) -> float:
	return n * sqrt(clampf(v, 0.0, 1.0))


## The glitter path's half width at `v` (screen heights).
static func glitter_width_at(v: float, width: float, spread: float) -> float:
	return width * (1.0 + (spread - 1.0) * clampf(v, 0.0, 1.0))


## The material (benches set the look on it directly).
func material_of() -> ShaderMaterial:
	return _mat


func _param(n: StringName, v: Variant) -> void:
	if _mat != null:
		_mat.set_shader_parameter(n, v)


func _redraw() -> void:
	if _mat != null:
		_mat.set_shader_parameter(&"surface", surface_y)
	if _drawer != null:
		_drawer.queue_redraw()


func _draw_sea() -> void:
	if right <= left:
		return
	_drawer.draw_colored_polygon(PackedVector2Array([Vector2(left, surface_y), Vector2(right, surface_y),
		Vector2(right, surface_y + depth), Vector2(left, surface_y + depth)]), Color.WHITE,
		PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))
