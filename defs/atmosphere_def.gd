@tool
class_name AtmosphereDef
extends Resource
## An area's air: layers behind the play layer fade toward `background`, layers in front toward
## `foreground`. Each strength (0–100, a percentage) is how much of the colour a layer at the full
## depth gets (BACK_FULL behind, FRONT_FULL in front); linear from 0 at the play layer, full
## strength past the full depth. Edited on the Area node; the layers update live in the editor.

## Where each strength applies fully.
const BACK_FULL: float = -1000.0
const FRONT_FULL: float = 1000.0

## Behind: light, atmospheric.
@export var background: Color = Color("#c3cbd8"):
	set(v):
		background = v
		emit_changed()
@export_range(0, 100) var background_strength: int = 60:
	set(v):
		background_strength = v
		emit_changed()
## In front: dark.
@export var foreground: Color = Color("#0b0a12"):
	set(v):
		foreground = v
		emit_changed()
@export_range(0, 100) var foreground_strength: int = 30:
	set(v):
		foreground_strength = v
		emit_changed()

@export_group("Light")
## The time of day on the colours, at every depth and on the play layer, before the haze. Lines
## (the line key) skip it. Neutral (white, 1, 1, 0): as drawn.
@export var light_tint: Color = Color.WHITE:
	set(v):
		light_tint = v
		emit_changed()
@export_range(0, 2, 0.01) var light_brightness: float = 1.0:
	set(v):
		light_brightness = v
		emit_changed()
@export_range(0, 2, 0.01) var light_saturation: float = 1.0:
	set(v):
		light_saturation = v
		emit_changed()
## How much the darker colours deepen.
@export_range(0, 1, 0.01) var light_shadow: float = 0.0:
	set(v):
		light_shadow = v
		emit_changed()
## How bright glow things are (lamps, windows, painted glow masks): 0 off, 1 full. Rises through
## dusk in the day cycle.
@export_range(0, 1, 0.01) var glow: float = 0.0:
	set(v):
		glow = v
		emit_changed()

@export_group("Line key")
## What counts as line: luminance fully line below x, not line above y.
@export var line_lum: Vector2 = LINE_LUM:
	set(v):
		line_lum = v
		emit_changed()
## And saturation (max − min channel) the same way: lines are colourless, dark fills aren't.
@export var line_sat: Vector2 = LINE_SAT:
	set(v):
		line_sat = v
		emit_changed()

@export_group("Sky")
## The backdrop's sky as a gradient, top of the screen to the bottom. Alpha 0: the backdrop's own
## colour.
@export var sky_top: Color = Color(0, 0, 0, 0):
	set(v):
		sky_top = v
		emit_changed()
@export var sky_horizon: Color = Color(0, 0, 0, 0):
	set(v):
		sky_horizon = v
		emit_changed()


## How much of the colour at depth `d` with this strength: strength / 100 × clamp(d / full, 0, 1).
## `full` is BACK_FULL or FRONT_FULL (the side `d` is on).
static func amount(strength: float, d: float, full: float) -> float:
	return clampf(strength / 100.0, 0.0, 1.0) * clampf(d / full, 0.0, 1.0)


## How a layer at depth `d` looks: { color, amount } (the haze; amount 0 at the play layer), plus
## the light, the same at every depth: { tint, brightness, saturation, shadow, line_lum, line_sat,
## glow }.
func look(d: float) -> Dictionary:
	var l: Dictionary = {
		"tint": light_tint, "brightness": light_brightness, "saturation": light_saturation,
		"shadow": light_shadow, "line_lum": line_lum, "line_sat": line_sat, "glow": glow,
	}
	if d < 0.0:
		l.color = background
		l.amount = amount(background_strength, d, BACK_FULL)
	elif d > 0.0:
		l.color = foreground
		l.amount = amount(foreground_strength, d, FRONT_FULL)
	else:
		l.color = background
		l.amount = 0.0
	return l


## The light in a look is neutral (as drawn).
static func neutral(l: Dictionary) -> bool:
	return l.tint == Color.WHITE and is_equal_approx(l.brightness, 1.0) \
		and is_equal_approx(l.saturation, 1.0) and is_zero_approx(l.shadow)


## Partway from atmosphere `a` to `b` at depth `d` (a zone's air easing in): every colour and
## number blends.
static func blend(a: AtmosphereDef, b: AtmosphereDef, d: float, w: float) -> Dictionary:
	var la: Dictionary = a.look(d)
	if w <= 0.0:
		return la
	var lb: Dictionary = b.look(d)
	if w >= 1.0:
		return lb
	var out: Dictionary = {}
	for k: String in la:
		out[k] = lerp(la[k], lb[k], w)
	return out


## A colour through a look, as the shader does it (alpha kept): the light step weighted by
## (1 − line key), then the haze.
static func shade(c: Color, l: Dictionary) -> Color:
	var out: Color = c
	if l.has("tint") and not neutral(l):
		out = LightStep.make(l.tint, l.brightness, l.saturation, l.shadow).lit(c, l.line_lum, l.line_sat)
	var to: Color = l.color
	return Color(out.lerp(to, float(l.amount)), c.a)


## The sky's two colours: sky_top / sky_horizon, or `own` (the backdrop's colour) when unset.
func sky(own: Color) -> Array[Color]:
	var out: Array[Color] = [Color(sky_top, 1.0) if sky_top.a > 0.0 else own,
		Color(sky_horizon, 1.0) if sky_horizon.a > 0.0 else own]
	return out


## A new atmosphere `w` of the way from `a` to `b`: every saved field lerped (strengths rounded).
static func mix(a: AtmosphereDef, b: AtmosphereDef, w: float) -> AtmosphereDef:
	var out: AtmosphereDef = AtmosphereDef.new()
	for p: Dictionary in a.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(p.usage) & PROPERTY_USAGE_STORAGE:
			var va: Variant = a.get(p.name)
			var vb: Variant = b.get(p.name)
			out.set(p.name, roundi(lerpf(va, vb, w)) if va is int else lerp(va, vb, w))
	return out


# ---------------- the line key (fx/light.gdshaderinc's line_key) ----------------

## The key's default thresholds: luminance, then saturation (max − min channel).
const LINE_LUM: Vector2 = Vector2(0.05, 0.25)
const LINE_SAT: Vector2 = Vector2(0.10, 0.30)


## How much `c` reads as an inked line: dark (luminance under lum.x..lum.y) and colourless
## (saturation under sat.x..sat.y), soft between. 1 is line, 0 is fill.
static func line_key(c: Color, lum: Vector2 = LINE_LUM, sat: Vector2 = LINE_SAT) -> float:
	var l: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
	var s: float = maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
	return (1.0 - smoothstep(lum.x, lum.y, l)) * (1.0 - smoothstep(sat.x, sat.y, s))


# ---------------- putting it on a layer ----------------

## A depth material showing look `l`.
static func material(l: Dictionary) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://fx/depth.gdshader")
	set_look(m, l)
	return m


## Puts look `l` on a depth material. `unlit`: the haze only (glow things in a depth layer).
static func set_look(m: ShaderMaterial, l: Dictionary, unlit: bool = false) -> void:
	m.set_shader_parameter(&"color", l.color)
	m.set_shader_parameter(&"amount", l.amount)
	m.set_shader_parameter(&"glow", float(l.get("glow", 0.0)))
	var lit: bool = not unlit and l.has("tint") and not neutral(l)
	m.set_shader_parameter(&"lit", lit)
	if lit:
		m.set_shader_parameter(&"tint", l.tint)
		m.set_shader_parameter(&"brightness", l.brightness)
		m.set_shader_parameter(&"saturation", l.saturation)
		m.set_shader_parameter(&"shadow", l.shadow)
		m.set_shader_parameter(&"line_lum", l.line_lum)
		m.set_shader_parameter(&"line_sat", l.line_sat)


## Nodes in this group skip the light step, with their children (lamps, windows, shots, effects).
const GLOW: StringName = &"glow"


## Draws `item` and everything under it with `m` (null: as their own again). Glow nodes and items
## with a glow mask (is_masked), with their children, are left to the area. Goes through the
## RenderingServer, so nothing is saved into the scene when it runs in the editor.
static func tint(item: CanvasItem, m: ShaderMaterial) -> void:
	RenderingServer.canvas_item_set_material(item.get_canvas_item(), m.get_rid() if m != null else RID())
	_use_parent(item, m != null)


static func _use_parent(item: Node, on: bool) -> void:
	for n: Node in item.get_children():
		if not n is CanvasItem or n.is_in_group(GLOW) or is_masked(n):
			continue
		var c: CanvasItem = n
		RenderingServer.canvas_item_set_use_parent_material(c.get_canvas_item(), on or c.use_parent_material)
		_use_parent(c, on)


## `item` draws with its own depth material with a glow mask (`masked` on): the area keeps its look
## up to date, and the mask's white parts skip the light and brighten with `glow`.
static func is_masked(item: Node) -> bool:
	var m: ShaderMaterial = (item as CanvasItem).material as ShaderMaterial if item is CanvasItem else null
	return m != null and m.shader != null and m.shader.resource_path == "res://fx/depth.gdshader" \
		and m.get_shader_parameter(&"masked") == true
