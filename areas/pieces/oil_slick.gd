@tool
class_name OilSlick
extends Node2D
## An oil slick on a floor, a ledge or a puddle (plans/oil-and-tears.md OS1): the oil film, clipped to
## an outline with a soft, slowly wobbling edge, drawn with fx/oil_slick.gdshader at world
## positions (so it lines up with oily water) and lit by its layer's look (darker at night). The
## outline is its first Polygon2D child (or `shape`), hidden while playing; draw it as a thin lens
## lying on the floor's top. Shows in the editor.

const SHADER: Shader = preload("res://fx/oil_slick.gdshader")
const DEFAULT_FILM: OilFilmDef = preload("res://content/oil/slick.tres")
## The shader takes up to this many outline points (longer outlines are thinned).
const MAX_POINTS: int = 48

## The film's look (empty: content/oil/slick.tres).
@export var film: OilFilmDef:
	set(v):
		if film != null and film.changed.is_connected(_look):
			film.changed.disconnect(_look)
		film = v
		if film != null and not film.changed.is_connected(_look):
			film.changed.connect(_look)
		_look()
## A Polygon2D for the outline (empty: the first Polygon2D child).
@export var shape: NodePath
## The edge: how soft (px), how far it wobbles in (px), and how see-through the slick is.
@export_range(0, 60, 0.5, "suffix:px") var edge_soft: float = 6.0:
	set(v):
		edge_soft = v
		_look()
@export_range(0, 60, 0.5, "suffix:px") var edge_wobble: float = 8.0:
	set(v):
		edge_wobble = v
		_look()
@export_range(0, 1, 0.01) var opacity: float = 0.92:
	set(v):
		opacity = v
		_look()

var _mat: ShaderMaterial
var _drawer: Node2D
var _area: Area
var _seen: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	# An internal child draws it (never saved; the area's light leaves it alone, so it keeps its shader).
	_drawer = Node2D.new()
	_drawer.material = _mat
	_drawer.draw.connect(_draw_film)
	add_child(_drawer, false, INTERNAL_MODE_FRONT)
	_look()
	if Engine.is_editor_hint():
		return  # (_process watches the outline for edits)
	set_process(false)
	var poly: Polygon2D = shape_node()
	if poly != null:
		poly.visible = false
	_area = Area.current(self)
	if _area != null:
		_area.track_look(_mat, self)


func _exit_tree() -> void:
	if _area != null and _mat != null:
		_area.untrack_look(_mat)


func _process(_delta: float) -> void:
	var o: PackedVector2Array = outline()
	if o != _seen:
		_look()


## The film in use.
func F() -> OilFilmDef:
	return film if film != null else DEFAULT_FILM


func shape_node() -> Polygon2D:
	if not shape.is_empty():
		return get_node_or_null(shape) as Polygon2D
	for c: Node in get_children():
		if c is Polygon2D:
			return c
	return null


## The outline in its own space (at most MAX_POINTS points).
func outline() -> PackedVector2Array:
	var poly: Polygon2D = shape_node()
	if poly == null or poly.polygon.size() < 3:
		return PackedVector2Array()
	return thinned((global_transform.affine_inverse() * poly.global_transform) * poly.polygon, MAX_POINTS)


## `pts` with at most `n` points (every k-th kept).
static func thinned(pts: PackedVector2Array, n: int) -> PackedVector2Array:
	if pts.size() <= n:
		return pts
	var out: PackedVector2Array = PackedVector2Array()
	var step: float = float(pts.size()) / float(n)
	for i: int in n:
		out.append(pts[int(i * step)])
	return out


## The material it draws with (tests).
func film_material() -> ShaderMaterial:
	return _mat


func _look() -> void:
	if _mat == null:
		return
	F().apply(_mat)
	_seen = outline()
	var padded: PackedVector2Array = _seen.duplicate()
	padded.resize(MAX_POINTS)
	_mat.set_shader_parameter(&"edge_pts", padded)
	_mat.set_shader_parameter(&"edge_count", _seen.size())
	_mat.set_shader_parameter(&"edge_soft", edge_soft)
	_mat.set_shader_parameter(&"edge_wobble", edge_wobble)
	_mat.set_shader_parameter(&"opacity", opacity)
	_drawer.queue_redraw()


func _draw_film() -> void:
	if _seen.size() >= 3:
		_drawer.draw_colored_polygon(_seen, Color.WHITE)
