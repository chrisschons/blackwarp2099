@tool
class_name CoreGlobe
extends CanvasLayer
## The planet core's globe (plans/planet-core.md PC5): a giant glowing sphere at the far back, the
## thing you're circling. It stays on the screen: drawn in its own canvas layer just in front of the
## backdrop and behind everything else, with a very small parallax that loops with the area (so it
## never jumps at the seam). A flat glowing disc with a soft halo (fx/core_globe.gdshader); it
## doesn't take the light (a CanvasLayer is left alone by the area). On CoreField's big pulse it
## flares and swells. Its changing effect is still open: `look` is the slot (a shader uniform the
## shader doesn't use yet).

const SHADER: Shader = preload("res://fx/core_globe.gdshader")

## The CoreField whose big pulse it follows.
@export var field: NodePath = ^"../CoreField"
## Where it sits on screen (0–1) and how wide it is (its diameter, share of the screen's width).
@export var center: Vector2 = Vector2(0.5, 0.5):
	set(v):
		center = v
		_feed()
@export_range(0.05, 2, 0.01) var width: float = 0.6:
	set(v):
		width = v
		_feed()
## How bright the face is (1: its colours as they are; more blows them out toward white).
@export_range(0, 4, 0.05) var brightness: float = 1.6:
	set(v):
		brightness = v
		_feed()
## How far it drifts on screen as you circle (share of the screen's height, each way).
@export_range(0, 0.2, 0.001) var parallax: float = 0.02
@export var core_color: Color = Color("#fff4cf"):
	set(v):
		core_color = v
		_feed()
@export var rim_color: Color = Color("#ff8a33"):
	set(v):
		rim_color = v
		_feed()
@export var halo_color: Color = Color("#ff5a2e"):
	set(v):
		halo_color = v
		_feed()
@export_range(0, 6, 0.05) var halo: float = 0.55:
	set(v):
		halo = v
		_feed()
@export_range(0, 2, 0.01) var halo_strength: float = 0.85:
	set(v):
		halo_strength = v
		_feed()
## The big pulse: whether it flares and swells with it (off: it stays still), how much it swells
## (share of the radius) and how fast the flare dies (seconds).
@export var pulse_flare: bool = false
@export_range(0, 1, 0.01) var pulse_swell: float = 0.1
@export_range(0.05, 10, 0.05, "suffix:s") var pulse_fade: float = 1.2
## The changing effect's slot (still open): passed to the shader as `look`, unused for now.
@export var look: float = 0.0

var _rect: ColorRect
var _mat: ShaderMaterial
var _flare: float = 0.0
var _t: float = 0.0
var _drift: Vector2 = Vector2.ZERO  ## its drift now (share of the screen's height)


## Its radius as a share of the screen's height, for a screen this wide (width / height).
func radius_for(aspect: float) -> float:
	return width * aspect * 0.5


## Where it is now and how big, in the world, for a camera centred on `cam` showing `view_size`
## world units: [centre, radius]. The tendrils' roots gather on it.
func world_disc(cam: Vector2, view_size: Vector2) -> Array:
	var aspect: float = view_size.x / maxf(view_size.y, 1.0)
	var uv: Vector2 = center + Vector2(_drift.x / aspect, _drift.y)
	return [cam + (uv - Vector2(0.5, 0.5)) * view_size, radius_for(aspect) * view_size.y]


func _enter_tree() -> void:
	add_to_group(AtmosphereDef.GLOW)


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect, false, INTERNAL_MODE_FRONT)
	_feed()
	if Engine.is_editor_hint():
		return
	var f: Node = get_node_or_null(field)
	if pulse_flare and f != null and f.has_signal(&"big_pulse"):
		f.connect(&"big_pulse", flare)


## The big pulse: a flare that dies over pulse_fade.
func flare() -> void:
	_flare = 1.0


## The flare at `since` seconds after a big pulse with this fade (1 at once, then easing down).
static func flare_at(since: float, fade: float) -> float:
	return exp(-maxf(since, 0.0) / maxf(fade, 0.001) * 2.0)


## Its drift on screen for a camera at `cam` in an area `size` big (share of the screen's height):
## periodic in the area's size, so it's the same on both sides of the seam.
static func drift(cam: Vector2, size: Vector2, amount: float) -> Vector2:
	if size.x <= 0.0 or size.y <= 0.0:
		return Vector2.ZERO
	return Vector2(-sin(TAU * cam.x / size.x), -sin(TAU * cam.y / size.y)) * amount


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _mat == null:
		return
	_t += delta
	_flare = maxf(0.0, _flare - _flare * (1.0 - exp(-delta * 2.0 / maxf(pulse_fade, 0.001))))
	var off: Vector2 = Vector2.ZERO
	var a: Area = get_parent() as Area
	if a != null and a.is_inside_tree():
		off = drift(a.view_rect().get_center(), a.size, parallax)
	_drift = off
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var aspect: float = vp.x / maxf(vp.y, 1.0)
	_mat.set_shader_parameter(&"center", center + Vector2(off.x / aspect, off.y))
	_mat.set_shader_parameter(&"aspect", aspect)
	_mat.set_shader_parameter(&"radius", radius_for(aspect) * (1.0 + pulse_swell * _flare))
	_mat.set_shader_parameter(&"flare", _flare)
	_mat.set_shader_parameter(&"time", _t)
	_mat.set_shader_parameter(&"look", look)


func _feed() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter(&"center", center)
	_mat.set_shader_parameter(&"radius", radius_for(16.0 / 9.0))
	_mat.set_shader_parameter(&"brightness", brightness)
	_mat.set_shader_parameter(&"core_color", core_color)
	_mat.set_shader_parameter(&"rim_color", rim_color)
	_mat.set_shader_parameter(&"halo_color", halo_color)
	_mat.set_shader_parameter(&"halo", halo)
	_mat.set_shader_parameter(&"halo_strength", halo_strength)
	_mat.set_shader_parameter(&"look", look)
