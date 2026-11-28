@tool
class_name Cloud
extends Node2D
## A painted cloud (plans/cloud-art.md): one quad with the seed's image from its CloudDef, flipped
## so its tail trails downwind, drawn with fx/cloud.gdshader; its base along y = 0, centred on
## x = 0. Put it in a depth layer (`-1000 backdrop`, `-600`, `-300`): it parallaxes and takes its
## layer's light and haze from the area, like any art there. Uses the node's own scale. Shows in the
## editor. CloudField spawns and drifts these; hand-placed ones stand still.

const SHADER: Shader = preload("res://fx/cloud.gdshader")
const DEFAULT_DEF: CloudDef = preload("res://content/clouds/cumulus_art.tres")

@export var def: CloudDef:
	set(v):
		if def != null and def.changed.is_connected(_rebuild):
			def.changed.disconnect(_rebuild)
		def = v
		if def != null and not def.changed.is_connected(_rebuild):
			def.changed.connect(_rebuild)
		_rebuild()
## Picks the image (when the def has several).
@export var seed: int = 1:
	set(v):
		seed = v
		_rebuild()
## Which way the tail trails: 1 to the right (the wind blowing right), -1 to the left.
@export_enum("Left:-1", "Right:1") var wind_side: int = 1:
	set(v):
		wind_side = v
		_rebuild()
@export_tool_button("Reroll", "RandomNumberGenerator") var reroll_button: Callable = reroll

## The slow breathing (CloudField): moves the tone's soft edges a little.
var creep: float = 0.0

var _mat: ShaderMaterial
var _drawer: Node2D
var _area: Area
var _art: Texture2D  ## the picked image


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


## The underside's colour: the def's `under` × the look's `cloud_under` by its alpha
## (fx/cloud.gdshader).
static func under_band(under: Color, cloud_under: Color) -> Color:
	return Color(under.lerp(under * cloud_under, cloud_under.a), 1.0)


## A new seed.
func reroll() -> void:
	seed = randi() % 100000


## The cloud's look material (benches set the light on it directly).
func material_of() -> ShaderMaterial:
	return _mat


## The image's width in local px (0 before it's built or without an image).
func width() -> float:
	return CloudArt.art_width(the_def(), _art)


## The image's size in local px (zero before it's built or without an image).
func art_size() -> Vector2:
	if _art == null:
		return Vector2.ZERO
	return Vector2(_art.get_size()) * the_def().art_scale


func the_def() -> CloudDef:
	return def if def != null else DEFAULT_DEF


## Picks the image and sets the shader's cloud uniforms (def, seed or wind side changed).
func _rebuild() -> void:
	if _drawer == null:
		return
	var d: CloudDef = the_def()
	var i: int = CloudArt.pick_art(seed, d.art.size())
	_art = d.art[i] if i >= 0 else null
	_mat.set_shader_parameter(&"art", _art)
	_mat.set_shader_parameter(&"flip", CloudArt.flip_for(d.art_tail, wind_side))
	for id: StringName in [&"day", &"sunset", &"night"]:
		var l: CloudLook = d.state(id)
		_mat.set_shader_parameter(StringName("body_" + id), l.body)
		_mat.set_shader_parameter(StringName("under_" + id), l.under)
		_mat.set_shader_parameter(StringName("ink_" + id), l.ink)
	_mat.set_shader_parameter(&"tone_opacity", d.tone_opacity)
	_mat.set_shader_parameter(&"under_h", d.under_h)
	_mat.set_shader_parameter(&"dot_px", d.dot)
	_mat.set_shader_parameter(&"dot_edge", d.dot_edge if d.dot > 0.0 else 0.0)
	_mat.set_shader_parameter(&"rim_k", d.rim_px / 48.0)
	_mat.set_shader_parameter(&"scale", absf(scale.x))
	_set_tone_bias(d)
	_drawer.queue_redraw()


func _set_tone_bias(d: CloudDef) -> void:
	_mat.set_shader_parameter(&"tone_bias", d.tone_bias + sin(creep * 0.5) * CloudArt.BREATHE)


## The slow breathing (CloudField): only the tone bias changes, nothing is rebuilt.
func reshape(new_creep: float) -> void:
	creep = new_creep
	if _mat != null:
		_set_tone_bias(the_def())


func _draw_cloud() -> void:
	var sz: Vector2 = art_size()
	if sz.x <= 0.0:
		return
	_drawer.draw_colored_polygon(PackedVector2Array([Vector2(-sz.x * 0.5, -sz.y), Vector2(sz.x * 0.5, -sz.y),
		Vector2(sz.x * 0.5, 0.0), Vector2(-sz.x * 0.5, 0.0)]), Color.WHITE,
		PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))
