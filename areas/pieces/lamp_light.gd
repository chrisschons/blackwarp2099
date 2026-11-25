@tool
class_name LampLight
extends PointLight2D
## A lamp's light (plans/light.md L3): a real PointLight2D drawn by the depth shader's light():
## banded with halftone fringes, rims on edges facing it, lines black (or colour-hold / bleed).
## It lights the play layer and near layers only (light mask LAMP_MASK), follows the time's glow
## (off by day) unless `always_on`, and casts halftone terrain shadows while playing. A LampGlow
## child is its visible source. The area's Lamps (areas/lamps.gd) passes these settings to the
## shader; the light's energy only says which lamp it is.

const LAMP_MASK: int = 2  ## the light-mask bit lamp-lit things carry
const TEXTURE_SIZE: int = 256
enum LineMode { BLACK, HOLD, BLEED }

@export_range(16, 2000, 1, "suffix:px") var radius: float = 320.0:
	set(v):
		radius = v
		_shape()
@export_range(0, 3, 0.05) var strength: float = 0.9
## Ignore the time of day (a lamp indoors). Off: as bright as the time's glow (0 by day, 1 at night).
@export var always_on: bool = false
@export_range(1, 3, 1) var bands: int = 2
## The share of each band that is halftone fringe into the next (0: hard edges).
@export_range(0, 1, 0.05) var edge: float = 0.35
## Halftone dot size, screen pixels.
@export_range(2, 24, 0.5) var dot_size: float = 6.0
## Rim on the picture's own edge facing the lamp (picture pixels; 0: off).
@export_range(0, 40, 0.5) var rim_width: float = 0.0
## How far toward the lamp to look for a line; the fill just past it is lit (0: off).
@export_range(0, 40, 0.5) var line_dist: float = 0.0
## Lines under this lamp: black (as drawn), colour-hold (they take the lamp's colour, darkened by
## `hold`), or bleed (the light spills over them).
@export var line_mode: LineMode = LineMode.BLACK
@export_range(0, 1, 0.05) var hold: float = 0.4
## Terrain casts halftone shadows from this lamp (while playing).
@export var shadows: bool = true
enum ShadowPattern { DOTS, LINES }
@export var shadow_pattern: ShadowPattern = ShadowPattern.DOTS
## The shadow's dot grid (or line spacing), screen pixels.
@export_range(3, 40, 0.5) var shadow_dot_size: float = 12.0
## How fast the shadow falls off from solid (behind the terrain) to nothing (its far end); 1: evenly.
@export_range(0.5, 6, 0.1) var shadow_contrast: float = 2.5
@export var shadow_ink: Color = Color(0.04, 0.03, 0.08, 1.0)
## Give it a LampGlow halo as its source (made when there isn't one).
@export var halo: bool = true

static var _tex: GradientTexture2D


func _ready() -> void:
	texture = falloff_texture()
	range_item_cull_mask = LAMP_MASK
	shadow_enabled = shadows and not Engine.is_editor_hint()
	shadow_item_cull_mask = 1
	shadow_color = Color(0, 0, 0, 0)
	blend_mode = BLEND_MODE_ADD
	_shape()
	if halo and find_children("*", "LampGlow", false, false).is_empty():
		var g: LampGlow = LampGlow.new()
		g.color = color
		g.radius = minf(radius * 0.12, 48.0)
		g.dot_size = 5.0
		add_child(g, false, INTERNAL_MODE_FRONT)
	var a: Area = Area.current(self)
	if a != null:
		(func() -> void: if is_instance_valid(a): Lamps.of(a)).call_deferred()  # (the area may still be setting up)


func _shape() -> void:
	texture_scale = radius * 2.0 / float(TEXTURE_SIZE)


## The shared falloff: white, alpha 1 at the centre down to 0 at the edge, linear.
static func falloff_texture() -> GradientTexture2D:
	if _tex == null:
		var g: Gradient = Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		_tex = GradientTexture2D.new()
		_tex.gradient = g
		_tex.fill = GradientTexture2D.FILL_RADIAL
		_tex.fill_from = Vector2(0.5, 0.5)
		_tex.fill_to = Vector2(1.0, 0.5)
		_tex.width = TEXTURE_SIZE
		_tex.height = TEXTURE_SIZE
	return _tex


# ---------------- the shader's maths, for tests (fx/light.gdshaderinc, fx/depth.gdshader light()) ----------------

## The falloff `f` (1 at the lamp, 0 at its radius) as `n` bands with a halftone fringe `edge`
## wide; `r` is the pixel's place in its halftone cell (0 centre, 1 corner).
static func banded(f: float, n: float, edge_: float, r: float) -> float:
	if f <= 0.0:
		return 0.0
	var x: float = minf(f, 1.0) * n
	var k: float = ceilf(x)
	var t: float = clampf((x - (k - 1.0)) / edge_, 0.0, 1.0) if edge_ > 0.0 else 1.0
	return (k if r < t else k - 1.0) / n


## The falloff at distance `d` from a lamp of `radius_`.
static func falloff(d: float, radius_: float) -> float:
	return maxf(0.0, 1.0 - d / radius_)


## What a lamp adds to a pixel drawn `c` (line key `key`) under light colour `lc` at band level
## `level` and `strength_`, by line mode. A keyed line under BLACK gets nothing.
static func added(c: Color, key: float, lc: Color, level: float, strength_: float, mode: int, hold_: float, now: Color) -> Color:
	var k: float = strength_ * level
	var add: Color = c * lc * k * (1.0 - key)
	if mode == LineMode.HOLD:
		add += (lc * hold_ - now) * key * minf(level, 1.0)
	elif mode == LineMode.BLEED:
		add += lc * k * 0.6 * key
	return Color(add.r, add.g, add.b, 0.0)
