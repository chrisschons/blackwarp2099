@tool
class_name AtmosphereDef
extends Resource
## A room's air (port of engine/atmosphere.js): layers behind the play layer fade toward `far` by
## how deep they are (`far_curve`, over depth 0 to 20), a little greyer and darker; layers in front
## fade toward `near` (`near_curve`, over depth 0 to -20). Optionally a dotted pattern fill whose
## dots grow with nearness, and (milestone A) inked lines that take on the air: the darks lift
## toward `shadow` with depth, and black lines can be recoloured.

const DEEP: float = 20.0  ## depth where the curves end
const DIM_BY: float = 3.0  ## darken and grey come in over the first 3 behind the play layer
const SHADOW_DARKEN: float = 0.35  ## no `shadow` set: `far` darkened by this much

## Behind: fades into this (the room's fog colour).
@export var far: Color = Color("#1a1726")
@export var far_curve: Curve
## In front: fades into this (darkness, usually).
@export var near: Color = Color("#05040a")
@export var near_curve: Curve
@export_range(0, 1, 0.05) var darken: float = 0.0
@export_range(0, 1, 0.05) var grey: float = 0.0

@export_group("Pattern fill")
## Dots over the layers' shapes (0: off), `pattern_size` apart; nearer layers' dots are bigger.
@export_range(0, 1, 0.05) var pattern: float = 0.0
@export_range(2, 60, 0.5) var pattern_size: float = 10.0

@export_group("Inked lines (behind)")
## How far the darks lift toward `shadow` at full depth (0: off). Black becomes `shadow`, white stays.
@export_range(0, 1, 0.05) var lift: float = 0.0
## Lift over depth 0 to 20. Empty: follows `far_curve`.
@export var lift_curve: Curve
## What black lifts to. Alpha 0: `far` darkened by 35%.
@export var shadow: Color = Color(0, 0, 0, 0)
## Dark, colourless pixels (the lines) become this, by `line_amount` (0: off).
@export var line: Color = Color(0, 0, 0, 1)
@export_range(0, 1, 0.05) var line_amount: float = 0.0
## Line recolour over depth 0 to 20. Empty: the same at every depth.
@export var line_curve: Curve

@export_group("Inked lines (in front)")
## In front of the play layer the lines can be recoloured too (no lift: front layers fade to dark).
@export var near_line: Color = Color(0, 0, 0, 1)
@export_range(0, 1, 0.05) var near_line_amount: float = 0.0

@export_group("Line key")
## What counts as line: luminance fully line below x, not line above y.
@export var line_lum: Vector2 = Vector2(0.05, 0.25)
## And saturation (max - min channel) the same way: black lines are neutral, dark fills aren't.
@export var line_sat: Vector2 = Vector2(0.10, 0.30)


## How something at depth z looks: { fog, amount, grey, darken, lift, shadow, line, line_amount }.
## z > 0 behind, < 0 in front.
func look(z: float) -> Dictionary:
	if z > 0.0:
		var k: float = minf(1.0, z / DIM_BY)
		var u: float = minf(1.0, z / DEEP)
		return {
			"fog": far, "amount": _curve(far_curve, u, true), "grey": grey * k, "darken": darken * k,
			"lift": lift * _lift_k(u), "shadow": shadow_color(),
			"line": line, "line_amount": line_amount * (line_curve.sample(u) if line_curve != null else 1.0),
		}
	if z < 0.0:
		return {
			"fog": near, "amount": _curve(near_curve, minf(1.0, -z / DEEP), false), "grey": 0.0, "darken": 0.0,
			"lift": 0.0, "shadow": shadow_color(), "line": near_line, "line_amount": near_line_amount,
		}
	return {
		"fog": far, "amount": 0.0, "grey": 0.0, "darken": 0.0,
		"lift": 0.0, "shadow": shadow_color(), "line": line, "line_amount": 0.0,
	}


## What black lifts to: `shadow`, or `far` darkened by 35% when it has no alpha.
func shadow_color() -> Color:
	if shadow.a > 0.0:
		return Color(shadow, 1.0)
	return Color(far.darkened(SHADOW_DARKEN), 1.0)


## The JS defaults: behind = min(0.85, z / 16), in front = min(0.7, -z / 14).
func _curve(c: Curve, u: float, behind: bool) -> float:
	if c != null:
		return c.sample(u)
	return minf(0.85, u * DEEP / 16.0) if behind else minf(0.7, u * DEEP / 14.0)


## Share of `lift` at u (0..1 of DEEP): `lift_curve`, else `far_curve`'s shape scaled to 1 at full depth.
func _lift_k(u: float) -> float:
	if lift_curve != null:
		return lift_curve.sample(u)
	var top: float = _curve(far_curve, 1.0, true)
	return clampf(_curve(far_curve, u, true) / top, 0.0, 1.0) if top > 0.0 else 0.0


## Partway from one look to another (a zone's air easing in): the amounts blend, each colour
## weighted by how much it contributes (atmosphere.js blendLook). Looks without the line keys
## count them as 0.
static func blend(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	if w <= 0.0:
		return a
	if w >= 1.0:
		return b
	var out: Dictionary = {
		"grey": lerpf(a.grey, b.grey, w),
		"darken": lerpf(a.darken, b.darken, w),
	}
	_blend_pair(out, a, b, w, "fog", "amount")
	_blend_pair(out, a, b, w, "shadow", "lift")
	_blend_pair(out, a, b, w, "line", "line_amount")
	return out


## out[color] and out[amount]: the amount lerped, the colour weighted by each side's share.
static func _blend_pair(out: Dictionary, a: Dictionary, b: Dictionary, w: float, color: String, amount: String) -> void:
	var ka: float = float(a.get(amount, 0.0)) * (1.0 - w)
	var kb: float = float(b.get(amount, 0.0)) * w
	var total: float = ka + kb
	var ca: Color = a.get(color, Color.BLACK)
	var cb: Color = b.get(color, Color.BLACK)
	out[amount] = total
	out[color] = ca.lerp(cb, kb / total) if total > 0.0 else cb


## Apply to a layer at depth z: a depth material on it, its children using it.
func apply(layer: CanvasItem, z: float) -> void:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://fx/depth.gdshader")
	set_look(m, look(z))
	set_fixed(m, z)
	layer.material = m
	for n: Node in layer.find_children("*", "CanvasItem", true, false):
		(n as CanvasItem).use_parent_material = true


## The parts that don't ease with zones: the pattern and the line key.
func set_fixed(m: ShaderMaterial, z: float) -> void:
	m.set_shader_parameter(&"dot_amount", pattern)
	m.set_shader_parameter(&"dot_size", pattern_size)
	m.set_shader_parameter(&"dot_radius", clampf(0.45 - 0.35 * clampf(z / DEEP, 0.0, 1.0), 0.05, 0.6))
	m.set_shader_parameter(&"line_lum", line_lum)
	m.set_shader_parameter(&"line_sat", line_sat)


## Puts a look (from look() or blend()) on a depth material.
static func set_look(m: ShaderMaterial, l: Dictionary) -> void:
	m.set_shader_parameter(&"fog", l.fog)
	m.set_shader_parameter(&"amount", l.amount)
	m.set_shader_parameter(&"grey", l.grey)
	m.set_shader_parameter(&"darken", l.darken)
	m.set_shader_parameter(&"lift", l.get("lift", 0.0))
	m.set_shader_parameter(&"shadow", l.get("shadow", Color.BLACK))
	m.set_shader_parameter(&"line_amount", l.get("line_amount", 0.0))
	m.set_shader_parameter(&"line_color", l.get("line", Color.BLACK))


# ---------------- the shader's maths (fx/depth.gdshaderinc), for tests and the bench ----------------

## How much `c` reads as an inked line: dark (luminance under lum.x..lum.y) and colourless
## (saturation under sat.x..sat.y), soft between.
static func line_key(c: Color, lum: Vector2, sat: Vector2) -> float:
	var l: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
	var s: float = maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
	return (1.0 - smoothstep(lum.x, lum.y, l)) * (1.0 - smoothstep(sat.x, sat.y, s))


## Black → `shadow`, white stays, in between in proportion; by `amount`.
static func lift_color(c: Color, shadow_c: Color, amount: float) -> Color:
	var lifted: Color = Color(
		lerpf(shadow_c.r, 1.0, c.r), lerpf(shadow_c.g, 1.0, c.g), lerpf(shadow_c.b, 1.0, c.b), c.a)
	return c.lerp(lifted, amount)


## A colour through a look as the shader does it, minus the pattern dots.
func shade(c: Color, l: Dictionary) -> Color:
	var key: float = line_key(c, line_lum, line_sat) if float(l.get("line_amount", 0.0)) > 0.0 else 0.0
	var g: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
	var out: Color = c.lerp(Color(g, g, g, c.a), l.grey)
	var dk: float = 1.0 - float(l.darken)
	out = Color(out.r * dk, out.g * dk, out.b * dk, c.a)
	var lc: Color = l.get("line", Color.BLACK)
	out = out.lerp(Color(lc, c.a), key * float(l.get("line_amount", 0.0)))
	out = lift_color(out, l.get("shadow", Color.BLACK), float(l.get("lift", 0.0)))
	var fog: Color = l.fog
	return out.lerp(Color(fog, c.a), l.amount)
