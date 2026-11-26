@tool
class_name Rain
extends Node2D
## Rain (plans/rain.md RN1): one band of streaks at the play layer, drawn by fx/rain.gdshader on a
## quad covering the view. Its look is a curve of `intensity` (RainLook, from `def`); it leans with
## the area's wind (read once a frame at the view's centre). Put one in an area, above the play
## layer (z_index). Only draws while playing.
##
## Staying in the world: the shader's band point is the world point (depth 0), and `shear` moves
## with the camera (follow_shear) so a drop keeps its place as you fly around.

const SHADER: Shader = preload("res://fx/rain.gdshader")
## `fall` wraps after this many cell heights: the shader's row hash repeats every 64 rows and the
## column speeds are twentieths, so every column lands on the same pattern.
const ROW_PERIOD: float = 64.0 * 20.0
## The quad reaches this far past the view (world px).
const MARGIN: float = 64.0
## The debug keys' step (ui/debug_hud.gd).
const NUDGE: float = 0.1

## How hard it rains (0 dry, ~0.15 drizzle, ~0.4 moderate, ~0.7 heavy, 1 the worst). For testing
## until the weather drives it (RN3); the debug keys - and = step it.
@export_range(0, 1, 0.01) var intensity: float = 0.0
## The look's curves. Empty: content/weather/steady-rain.tres.
@export var def: WeatherDef
## The shader's grid (px): one drop per cell at most.
@export var cell: Vector2 = Vector2(9, 90)
@export var pattern_seed: float = 0.0

## The settings in use (RainLook.settings), for the HUD.
var look: Dictionary = {}
var _mat: ShaderMaterial
var _fall: float = 0.0
var _shear: float = 0.0
var _center: Vector2
var _has_center: bool = false
var _rect: Rect2


func _ready() -> void:
	top_level = true
	global_transform = Transform2D.IDENTITY
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	material = _mat
	if Engine.is_editor_hint():
		set_process(false)


func _process(delta: float) -> void:
	visible = intensity > 0.0
	if not visible:
		return
	var a: Area = Area.current(self)
	var r: Rect2 = a.view_rect() if a != null else get_viewport().get_visible_rect()
	var center: Vector2 = r.get_center()
	var wind_x: float = Area.wind_from(a.wind(), center, Area.wind_clock()).x if a != null else 0.0
	look = RainLook.settings(def, intensity, wind_x)
	_fall = wrap_fall(_fall + look.fall_speed * delta, cell.y)
	var s: float = tan(look.slant)
	if _has_center:
		_shear = follow_shear(_shear, s, _center, center)
	_center = center
	_has_center = true
	RainLook.set_on(_mat, look)
	_mat.set_shader_parameter(&"fall", _fall)
	_mat.set_shader_parameter(&"shear", _shear)
	_mat.set_shader_parameter(&"center", center)
	_mat.set_shader_parameter(&"parallax", 1.0)
	_mat.set_shader_parameter(&"cell", cell)
	_mat.set_shader_parameter(&"pattern_seed", pattern_seed)
	_rect = r.grow(MARGIN)
	queue_redraw()


func _draw() -> void:
	if not Engine.is_editor_hint() and _rect.has_area():
		draw_rect(_rect, Color.WHITE)


## The point in a band at depth scale `parallax` that shows at world point `world` (the depth
## layers' maths: a layer at scale k shows its point L at center + (L - center) × k).
static func band_point(world: Vector2, center: Vector2, parallax: float) -> Vector2:
	return center + (world - center) / maxf(parallax, 0.0001)


## The shader's column coordinate for band point p.
static func shear_u(p: Vector2, slant_tan: float, center: Vector2, shear: float) -> float:
	return p.x - slant_tan * (p.y - center.y) - shear


## The shear after the view's centre moves from `from` to `to`, so shear_u at a world point stays
## the same (the rain stays put in the world).
static func follow_shear(shear: float, slant_tan: float, from: Vector2, to: Vector2) -> float:
	return shear + slant_tan * (to.y - from.y)


## `fall` kept small (float precision) without the pattern jumping.
static func wrap_fall(fall: float, cell_h: float) -> float:
	var period: float = ROW_PERIOD * cell_h
	return fmod(fall, period) if fall >= period else fall


## Every Rain in the tree a step harder or softer (the debug keys); the new intensity.
static func nudge(tree: SceneTree, by: float) -> float:
	var out: float = -1.0
	for n: Node in tree.get_nodes_in_group(&"rain"):
		var r: Rain = n as Rain
		if r != null:
			r.intensity = clampf(snappedf(r.intensity + by, 0.01), 0.0, 1.0)
			out = r.intensity
	return out


## The first Rain in the tree, or null (the HUD's readout).
static func first(tree: SceneTree) -> Rain:
	return tree.get_first_node_in_group(&"rain") as Rain


func _enter_tree() -> void:
	add_to_group(&"rain")
