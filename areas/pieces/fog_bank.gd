@tool
class_name FogBank
extends Node2D
## A bank of drifting fog, `size` big from the node's position (fx/fog.gdshader): flat steps with halftone
## between them. Put a few at different depths, with things between them. `amount` low for mist, high to
## hide what's behind. It keeps its own colour (the area's light and haze don't touch it).

const SHADER: Shader = preload("res://fx/fog.gdshader")
static var _noise: ImageTexture

@export var size: Vector2 = Vector2(1280, 400):
	set(v):
		size = v
		_look()
@export var color: Color = Color("#b9c9b4"):
	set(v):
		color = v
		_look()
@export_range(0, 1, 0.01) var amount: float = 0.8:
	set(v):
		amount = v
		_look()
## Size of the wisps.
@export_range(50, 3000, 10, "suffix:px") var wisps: float = 700.0:
	set(v):
		wisps = v
		_look()
## How it drifts (px per second).
@export var drift: Vector2 = Vector2(14, 0):
	set(v):
		drift = v
		_look()
## How far in from its edges it thins out: left, right, top, bottom (px).
@export var fade: Vector4 = Vector4(160, 160, 160, 60):
	set(v):
		fade = v
		_look()
## Flat steps from nothing to thickest.
@export_range(1, 12, 1) var steps: int = 4:
	set(v):
		steps = v
		_look()
## Halftone dot size (0: smooth).
@export_range(0, 30, 0.5, "suffix:px") var dots: float = 7.0:
	set(v):
		dots = v
		_look()

var _mat: ShaderMaterial


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter(&"noise", noise())
	_mat.set_shader_parameter(&"seed", fposmod(position.x * 0.137 + position.y * 0.71, 50.0))
	material = _mat
	_look()


func _validate_property(property: Dictionary) -> void:
	if property.name == "material":  # (made here, never saved in the scene)
		property.usage = PROPERTY_USAGE_NONE


## A small seamless noise picture, made once and shared.
static func noise() -> ImageTexture:
	if _noise == null:
		var n: FastNoiseLite = FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.016
		n.fractal_octaves = 4
		n.seed = 7
		_noise = ImageTexture.create_from_image(n.get_seamless_image(256, 256))
	return _noise


func _look() -> void:
	if _mat == null:
		return
	for k: StringName in [&"color", &"amount", &"drift", &"fade", &"dots"]:
		_mat.set_shader_parameter(k, get(k))
	_mat.set_shader_parameter(&"box", size)
	_mat.set_shader_parameter(&"blob", wisps)
	_mat.set_shader_parameter(&"steps", float(steps))
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(noise(), Rect2(Vector2.ZERO, size), false)  # (a texture, for the UVs)
