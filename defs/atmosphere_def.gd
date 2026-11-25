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


## How much of the colour at depth `d` with this strength: strength / 100 × clamp(d / full, 0, 1).
## `full` is BACK_FULL or FRONT_FULL (the side `d` is on).
static func amount(strength: float, d: float, full: float) -> float:
	return clampf(strength / 100.0, 0.0, 1.0) * clampf(d / full, 0.0, 1.0)


## How a layer at depth `d` looks: { color, amount }. 0 at the play layer.
func look(d: float) -> Dictionary:
	if d < 0.0:
		return { "color": background, "amount": amount(background_strength, d, BACK_FULL) }
	if d > 0.0:
		return { "color": foreground, "amount": amount(foreground_strength, d, FRONT_FULL) }
	return { "color": background, "amount": 0.0 }


## Partway from atmosphere `a` to `b` at depth `d` (a zone's air easing in): the colours and the
## strengths blend.
static func blend(a: AtmosphereDef, b: AtmosphereDef, d: float, w: float) -> Dictionary:
	var la: Dictionary = a.look(d)
	if w <= 0.0:
		return la
	var lb: Dictionary = b.look(d)
	if w >= 1.0:
		return lb
	return {
		"color": (la.color as Color).lerp(lb.color, w),
		"amount": lerpf(la.amount, lb.amount, w),
	}


## A colour through a look, as the shader does it (alpha kept).
static func shade(c: Color, l: Dictionary) -> Color:
	var to: Color = l.color
	return Color(c.lerp(to, float(l.amount)), c.a)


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


static func set_look(m: ShaderMaterial, l: Dictionary) -> void:
	m.set_shader_parameter(&"color", l.color)
	m.set_shader_parameter(&"amount", l.amount)


## Draws `item` and everything under it with `m` (null: as their own again). Goes through the
## RenderingServer, so nothing is saved into the scene when it runs in the editor.
static func tint(item: CanvasItem, m: ShaderMaterial) -> void:
	RenderingServer.canvas_item_set_material(item.get_canvas_item(), m.get_rid() if m != null else RID())
	for n: Node in item.find_children("*", "CanvasItem", true, false):
		var c: CanvasItem = n
		RenderingServer.canvas_item_set_use_parent_material(c.get_canvas_item(), m != null or c.use_parent_material)
