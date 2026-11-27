@tool
class_name LightStep
extends Resource
## One time of day's light on the colours (plans/complete/light.md): multiply by `tint`, then `brightness`,
## `saturation`, and `shadow` (how much the darker colours deepen). Lines (AtmosphereDef.line_key)
## skip it. The shader is light_step() in fx/light.gdshaderinc; shade() is its twin.

@export var tint: Color = Color.WHITE
@export_range(0, 2, 0.01) var brightness: float = 1.0
@export_range(0, 2, 0.01) var saturation: float = 1.0
@export_range(0, 1, 0.01) var shadow: float = 0.0
## What the darks deepen toward (alpha: how much; 0: black, plain darkening).
@export var shadow_color: Color = Color(0, 0, 0, 0)


static func make(t: Color, b: float, s: float, sh: float, sh_color: Color = Color(0, 0, 0, 0)) -> LightStep:
	var out: LightStep = LightStep.new()
	out.shadow_color = sh_color
	out.tint = t
	out.brightness = b
	out.saturation = s
	out.shadow = sh
	return out


## A colour through the step (alpha kept).
func shade(c: Color) -> Color:
	var o: Vector3 = Vector3(c.r * tint.r, c.g * tint.g, c.b * tint.b) * brightness
	var g: float = _luma(o)
	o = Vector3(g, g, g).lerp(o, saturation)
	var sc: Color = shadow_rgb(shadow_color)
	o = o.lerp(Vector3(sc.r, sc.g, sc.b), shadow * (1.0 - _luma(Vector3(c.r, c.g, c.b))))
	return Color(maxf(o.x, 0.0), maxf(o.y, 0.0), maxf(o.z, 0.0), c.a)


## The step weighted by (1 − line key): a keyed line stays as drawn.
func lit(c: Color, lum: Vector2, sat: Vector2) -> Color:
	return c.lerp(shade(c), 1.0 - AtmosphereDef.line_key(c, lum, sat))


## Partway from a to b (w 0..1).
static func blend(a: LightStep, b: LightStep, w: float) -> LightStep:
	return make(a.tint.lerp(b.tint, w), lerpf(a.brightness, b.brightness, w),
		lerpf(a.saturation, b.saturation, w), lerpf(a.shadow, b.shadow, w), a.shadow_color.lerp(b.shadow_color, w))


## On a material with the light_step uniforms (tint, brightness, saturation, shadow).
func set_on(m: ShaderMaterial) -> void:
	m.set_shader_parameter(&"tint", tint)
	m.set_shader_parameter(&"brightness", brightness)
	m.set_shader_parameter(&"saturation", saturation)
	m.set_shader_parameter(&"shadow", shadow)


## A shadow colour as the shader takes it: black toward its rgb by its alpha.
static func shadow_rgb(c: Color) -> Color:
	return Color.BLACK.lerp(Color(c, 1.0), c.a)


static func _luma(v: Vector3) -> float:
	return v.x * 0.299 + v.y * 0.587 + v.z * 0.114
