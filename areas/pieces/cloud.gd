@tool
class_name Cloud
extends Node2D
## A cloud (plans/sky.md SK1): its CloudDef's outline for a seed (CloudShape), drawn with
## fx/cloud.gdshader as one triangle array (the body in bands, a rim strip inside each edge, the
## ink outline). Put it in a depth layer (`-1000 backdrop`, `-600`, `-300`): it parallaxes and takes
## its layer's light and haze from the area, like any art there. Uses the node's own scale. Shows in
## the editor. CloudField spawns and drifts these; hand-placed ones stand still. A def of style ART
## (plans/cloud-art.md) is one textured quad instead: the seed's image from the def, flipped so its
## tail trails downwind, drawn with fx/cloud_art.gdshader; its base along y = 0, centred on x = 0.

const SHADER: Shader = preload("res://fx/cloud.gdshader")
const ART_SHADER: Shader = preload("res://fx/cloud_art.gdshader")
const DEFAULT_DEF: CloudDef = preload("res://content/clouds/bank.tres")

@export var def: CloudDef:
	set(v):
		if def != null and def.changed.is_connected(_rebuild):
			def.changed.disconnect(_rebuild)
		def = v
		if def != null and not def.changed.is_connected(_rebuild):
			def.changed.connect(_rebuild)
		_rebuild()
@export var seed: int = 1:
	set(v):
		seed = v
		_rebuild()
## Which way the tail trails: 1 to the right (the wind blowing right), -1 to the left.
@export_enum("Left:-1", "Right:1") var wind_side: int = 1:
	set(v):
		wind_side = v
		_rebuild()
## Ink outline: as the def says, or forced off / thin / heavy (fields set far clouds to none).
@export_enum("As def:-1", "None:0", "Thin:1", "Heavy:2") var ink: int = -1:
	set(v):
		ink = v
		_rebuild()
@export_tool_button("Reroll", "RandomNumberGenerator") var reroll_button: Callable = reroll

## The slow reshaping (noise offset in facets) and the tail's stretch with the wind (CloudField).
var creep: float = 0.0
var tail_k: float = 1.0

var _mat: ShaderMaterial
var _drawer: Node2D
var _area: Area
var _shape: Dictionary = {}
var _art: Texture2D  ## the picked image (ART only)


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	# An internal child draws it (never saved; the area's light skips internal children, so it
	# keeps its shader and gets the look through track_look).
	_drawer = Node2D.new()
	_drawer.material = _mat
	_drawer.draw.connect(_draw_cloud)
	add_child(_drawer, false, INTERNAL_MODE_FRONT)
	_rebuild()
	_area = Area.current(self)
	if _area != null and _area.is_inside_tree():
		if Engine.is_editor_hint():
			AtmosphereDef.set_look(_mat, _area.air().look(Area._depth_above(self)))
		else:
			_area.track_look(_mat, self)


func _exit_tree() -> void:
	if _area != null and _mat != null and not Engine.is_editor_hint():
		_area.untrack_look(_mat)


## The underside band's colour: the def's `under` × the look's `cloud_under` by its alpha
## (fx/cloud.gdshader).
static func under_band(under: Color, cloud_under: Color) -> Color:
	return Color(under.lerp(under * cloud_under, cloud_under.a), 1.0)


## A new seed.
func reroll() -> void:
	seed = randi() % 100000


## The cloud's look material (benches set the light on it directly).
func material_of() -> ShaderMaterial:
	return _mat


## Width of the lowest tier (ART: of the image), in local px (0 before it's built).
func width() -> float:
	if is_art():
		return CloudArt.art_width(the_def(), _art)
	return float(_shape.get("width", 0.0))


## ART: the image's size in local px (zero before it's built or without an image).
func art_size() -> Vector2:
	if _art == null:
		return Vector2.ZERO
	return Vector2(_art.get_size()) * the_def().art_scale


func is_art() -> bool:
	return the_def().style == CloudDef.Style.ART


func the_def() -> CloudDef:
	return def if def != null else DEFAULT_DEF


## Builds the outline again (seed, def, wind side, creep or tail changed).
func _rebuild() -> void:
	if _drawer == null:
		return
	var d: CloudDef = the_def()
	if d.style == CloudDef.Style.ART:
		_rebuild_art(d)
		return
	_mat.shader = SHADER
	_shape = CloudShape.build(d, seed, wind_side, { "creep": creep, "tail_k": tail_k })
	_mat.set_shader_parameter(&"body_color", d.body)
	_mat.set_shader_parameter(&"top_color", d.top)
	_mat.set_shader_parameter(&"under_color", d.under)
	_mat.set_shader_parameter(&"under_h", d.under_h)
	_mat.set_shader_parameter(&"top_h", d.top_h)
	_mat.set_shader_parameter(&"dot_px", d.dot)
	_mat.set_shader_parameter(&"dot_edge", d.dot_edge if d.dot > 0.0 else 0.0)
	_mat.set_shader_parameter(&"scale", absf(scale.x))
	_drawer.queue_redraw()


## ART: picks the image and sets the art shader's cloud uniforms.
func _rebuild_art(d: CloudDef) -> void:
	_shape = {}
	_mat.shader = ART_SHADER
	var i: int = CloudArt.pick_art(seed, d.art.size())
	_art = d.art[i] if i >= 0 else null
	_mat.set_shader_parameter(&"art", _art)
	_mat.set_shader_parameter(&"flip", CloudArt.flip_for(d.art_tail, wind_side))
	_mat.set_shader_parameter(&"body_color", d.body)
	_mat.set_shader_parameter(&"under_color", d.under)
	_mat.set_shader_parameter(&"ink_color", d.ink_color)
	_mat.set_shader_parameter(&"under_h", d.under_h)
	_mat.set_shader_parameter(&"dot_px", d.dot)
	_mat.set_shader_parameter(&"dot_edge", d.dot_edge if d.dot > 0.0 else 0.0)
	_mat.set_shader_parameter(&"rim_k", d.rim_px / 48.0)
	_mat.set_shader_parameter(&"scale", absf(scale.x))
	_set_tone_bias(d)
	_drawer.queue_redraw()


## The slow breathing: creep moves the tone's soft edges a little (one uniform, nothing rebuilt).
func _set_tone_bias(d: CloudDef) -> void:
	_mat.set_shader_parameter(&"tone_bias", d.tone_bias + sin(creep * 0.5) * CloudArt.BREATHE)


## Reshapes it in place (CloudField: creep and the tail's stretch). ART: only the tone bias.
func reshape(new_creep: float, new_tail_k: float) -> void:
	creep = new_creep
	tail_k = new_tail_k
	if _drawer != null and is_art():
		_set_tone_bias(the_def())
		return
	_rebuild()


func _draw_cloud() -> void:
	if is_art():
		var sz: Vector2 = art_size()
		if sz.x > 0.0:
			_drawer.draw_colored_polygon(PackedVector2Array([Vector2(-sz.x * 0.5, -sz.y),
				Vector2(sz.x * 0.5, -sz.y), Vector2(sz.x * 0.5, 0.0), Vector2(-sz.x * 0.5, 0.0)]), Color.WHITE,
				PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))
		return
	if _shape.is_empty():
		return
	var d: CloudDef = the_def()
	var tris: Dictionary = geometry(_shape, d.rim, CloudDef.INK_PX[d.ink if ink < 0 else ink], d.ink_color)
	if (tris.points as PackedVector2Array).is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(_drawer.get_canvas_item(), tris.indices, tris.points,
		tris.colors, tris.uvs)


## The triangle array for a built shape: per piece the body (uv: global share, own share), a rim
## strip `rim` px inside each edge (uv.x −2, uv.y the normal's angle), the ink outline `ink_px`
## wide (uv.x −1). Strands skip ink where they leave the tail. Puffy kinds: core, puff and shade
## are fill only, arc an ink stroke 0.8 × `ink_px`, edge only its rim and ink (drawn last).
static func geometry(shape: Dictionary, rim: float, ink_px: float, ink_color: Color) -> Dictionary:
	var pts: PackedVector2Array = []
	var cols: PackedColorArray = []
	var uvs: PackedVector2Array = []
	var idx: PackedInt32Array = []
	var pieces: Array = shape.pieces
	for k: int in pieces.size():
		var p: PackedVector2Array = pieces[k]
		var hs: PackedFloat32Array = shape.heights[k]
		var gs: PackedFloat32Array = shape.globals[k]
		var kind: StringName = shape.kinds[k]
		if kind == &"arc":
			if ink_px > 0.0:
				_stroke(pts, cols, uvs, idx, p, ink_px * 0.8, ink_color)
			continue
		if kind != &"edge":
			var tri: PackedInt32Array = Geometry2D.triangulate_polygon(p)
			if tri.is_empty():
				continue
			var at: int = pts.size()
			for i: int in p.size():
				pts.append(p[i])
				cols.append(Color.WHITE)
				uvs.append(Vector2(gs[i], hs[i]))
			for i: int in tri:
				idx.append(at + i)
		if kind == &"core" or kind == &"puff" or kind == &"shade":
			continue
		var nrm: PackedVector2Array = CloudShape.normals(p)
		var strand: bool = shape.kinds[k] == &"strand"
		for i: int in p.size():
			var a: Vector2 = p[i]
			var b: Vector2 = p[(i + 1) % p.size()]
			var n: Vector2 = nrm[i]
			if rim > 0.0:
				var ang: float = n.angle() / TAU + 0.5
				_quad(pts, cols, uvs, idx, [a, b, b - n * rim, a - n * rim], Color.WHITE, Vector2(-2.0, ang))
			if ink_px > 0.0 and not (strand and (i == 0 or i == p.size() - 1)):
				var hw: Vector2 = n * ink_px * 0.5
				_quad(pts, cols, uvs, idx, [a + hw, b + hw, b - hw, a - hw], ink_color, Vector2(-1.0, 0.0))
				# A square at the corner fills the gap between two edges' strips.
				var c: float = ink_px * 0.5
				_quad(pts, cols, uvs, idx, [b + Vector2(-c, -c), b + Vector2(c, -c), b + Vector2(c, c), b + Vector2(-c, c)],
					ink_color, Vector2(-1.0, 0.0))
	return { "points": pts, "colors": cols, "uvs": uvs, "indices": idx }


## An open polyline as ink quads `width` wide (ends overlap a little to close the joints).
static func _stroke(pts: PackedVector2Array, cols: PackedColorArray, uvs: PackedVector2Array, idx: PackedInt32Array,
		line: PackedVector2Array, width: float, c: Color) -> void:
	var hw: float = width * 0.5
	for i: int in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var d: Vector2 = (b - a).normalized()
		var n: Vector2 = d.orthogonal() * hw
		var t: Vector2 = d * hw * 0.5
		_quad(pts, cols, uvs, idx, [a - t + n, b + t + n, b + t - n, a - t - n], c, Vector2(-1.0, 0.0))


static func _quad(pts: PackedVector2Array, cols: PackedColorArray, uvs: PackedVector2Array, idx: PackedInt32Array,
		q: Array, c: Color, uv: Vector2) -> void:
	var at: int = pts.size()
	for v: Vector2 in q:
		pts.append(v)
		cols.append(c)
		uvs.append(uv)
	idx.append_array(PackedInt32Array([at, at + 1, at + 2, at, at + 2, at + 3]))
