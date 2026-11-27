@tool
class_name LightZone
extends LampLight
## A light zone (plans/underground.md UG2): light filling a rectangle `size` big, centred `centre`
## px from the node, falling off to nothing `spill` px past its edges. Drawn by the depth shader
## like a lamp (banded, halftone fringes, rims, line modes), so it takes one of the 8 lamp rows. The
## node itself is where the light comes from: rims face it, and inside the rectangle it fades by
## `inside_fade` away from it (a lava lake: the node at the lava, the light from below).
## `kind` sets a starting look: Crystal (cool, rims, colour-held lines) or Lava (warm, from below,
## red lines). Glints, embers and heat haze are AmbientEffects placed with it (see areas/down.tscn).
## Always on by default (it doesn't wait for night); no halo, no terrain shadows.

enum Kind { CUSTOM, CRYSTAL, LAVA }

## A starting look (changing it in the editor sets the light's settings; tune from there).
@export var kind: Kind = Kind.CUSTOM:
	set(v):
		kind = v
		if is_node_ready() and Engine.is_editor_hint():
			apply_kind(v)
@export var size: Vector2 = Vector2(400, 240):
	set(v):
		size = v
		_shape()
## The rectangle's middle, from the node (px).
@export var centre: Vector2 = Vector2.ZERO:
	set(v):
		centre = v
		_shape()
## How far past the rectangle the light reaches (px).
@export_range(0, 1000, 1, "suffix:px") var spill: float = 120.0:
	set(v):
		spill = v
		_shape()
## Inside: how much it dims away from the node (0: even).
@export_range(0, 1, 0.01) var inside_fade: float = 0.3:
	set(v):
		inside_fade = v
		_shape()

## The texture's pixels are about this many world px (more for big zones; at most MAX_TEXELS a side).
const TEXEL: float = 4.0
const MAX_TEXELS: int = 256

var _zone_tex: ImageTexture


func _init() -> void:
	always_on = true
	halo = false
	shadows = false
	bands = 3
	edge = 0.5


func _ready() -> void:
	super._ready()  # (its _shape() is this one: the zone's texture)


## The kind's settings.
func apply_kind(k: Kind) -> void:
	match k:
		Kind.CRYSTAL:
			color = Color(0.55, 0.85, 1.0)
			strength = 0.8
			bands = 3
			edge = 0.45
			rim_width = 4.0
			line_dist = 5.0
			line_mode = LineMode.HOLD
			hold = 0.55
			inside_fade = 0.35
		Kind.LAVA:
			color = Color(1.0, 0.45, 0.15)
			strength = 1.1
			bands = 3
			edge = 0.4
			rim_width = 5.0
			line_dist = 6.0
			line_mode = LineMode.HOLD
			hold = 0.7
			inside_fade = 0.75
	_shape()


## The light's falloff at local point `p` for a zone (1 at its source, 0 past its reach): inside the
## rectangle 1 − inside_fade × (distance from the node / the farthest corner); outside, that times
## 1 − (distance past the edge / spill).
static func zone_value(p: Vector2, rect: Rect2, fall: float, fade: float) -> float:
	var reach: float = 0.0
	for c: Vector2 in [rect.position, rect.position + Vector2(rect.size.x, 0), rect.end, rect.position + Vector2(0, rect.size.y)]:
		reach = maxf(reach, c.length())
	var inside: float = 1.0 - fade * clampf(p.length() / maxf(reach, 1.0), 0.0, 1.0)
	var q: Vector2 = p.clamp(rect.position, rect.end)
	var out: float = p.distance_to(q)
	if out <= 0.0:
		return inside
	if fall <= 0.0:
		return 0.0
	return inside * maxf(0.0, 1.0 - out / fall)


## The rectangle in the node's own space.
func rect() -> Rect2:
	return Rect2(centre - size * 0.5, size)


## Bakes the zone into the light's texture (alpha = zone_value), placed with the light's offset.
func _shape() -> void:
	if not is_inside_tree() and not is_node_ready():
		return
	var r: Rect2 = rect()
	var full: Rect2 = r.grow(spill)
	var texel: float = maxf(TEXEL, maxf(full.size.x, full.size.y) / MAX_TEXELS)
	var w: int = maxi(2, ceili(full.size.x / texel))
	var h: int = maxi(2, ceili(full.size.y / texel))
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in h:
		for x: int in w:
			var p: Vector2 = full.position + Vector2(x + 0.5, y + 0.5) * texel
			img.set_pixel(x, y, Color(1, 1, 1, zone_value(p, r, spill, inside_fade)))
	_zone_tex = ImageTexture.create_from_image(img)
	texture = _zone_tex
	texture_scale = texel
	offset = full.get_center()
	queue_redraw()


func _draw() -> void:
	if Engine.is_editor_hint():
		var r: Rect2 = rect()
		draw_rect(r, Color(color, 0.8), false, 2.0)
		draw_rect(r.grow(spill), Color(color, 0.3), false, 1.0)
		draw_circle(Vector2.ZERO, 6.0, Color(color, 0.8))
