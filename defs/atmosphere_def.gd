@tool
class_name AtmosphereDef
extends Resource
## A room's air (port of engine/atmosphere.js): layers behind the play layer fade toward `far` by
## how deep they are (`far_curve`, over depth 0 to 20), a little greyer and darker; layers in front
## fade toward `near` (`near_curve`, over depth 0 to -20). Optionally a dotted pattern fill whose
## dots grow with nearness.

const DEEP: float = 20.0  ## depth where the curves end
const DIM_BY: float = 3.0  ## darken and grey come in over the first 3 behind the play layer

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


## How something at depth z looks: { fog, amount, grey, darken }. z > 0 behind, < 0 in front.
func look(z: float) -> Dictionary:
	if z > 0.0:
		var k: float = minf(1.0, z / DIM_BY)
		return { "fog": far, "amount": _curve(far_curve, minf(1.0, z / DEEP), true), "grey": grey * k, "darken": darken * k }
	if z < 0.0:
		return { "fog": near, "amount": _curve(near_curve, minf(1.0, -z / DEEP), false), "grey": 0.0, "darken": 0.0 }
	return { "fog": far, "amount": 0.0, "grey": 0.0, "darken": 0.0 }


## The JS defaults: behind = min(0.85, z / 16), in front = min(0.7, -z / 14).
func _curve(c: Curve, u: float, behind: bool) -> float:
	if c != null:
		return c.sample(u)
	return minf(0.85, u * DEEP / 16.0) if behind else minf(0.7, u * DEEP / 14.0)


## Apply to a parallax layer at depth z: a depth material on it, its children using it.
func apply(layer: CanvasItem, z: float) -> void:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://fx/depth.gdshader")
	var l: Dictionary = look(z)
	m.set_shader_parameter(&"fog", l.fog)
	m.set_shader_parameter(&"amount", l.amount)
	m.set_shader_parameter(&"grey", l.grey)
	m.set_shader_parameter(&"darken", l.darken)
	m.set_shader_parameter(&"dot_amount", pattern)
	m.set_shader_parameter(&"dot_size", pattern_size)
	m.set_shader_parameter(&"dot_radius", clampf(0.45 - 0.35 * clampf(z / DEEP, 0.0, 1.0), 0.05, 0.6))
	layer.material = m
	for n: Node in layer.find_children("*", "CanvasItem", true, false):
		(n as CanvasItem).use_parent_material = true
