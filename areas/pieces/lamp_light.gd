@tool
class_name LampLight
extends PointLight2D
## A lamp's light (plans/complete/light.md L3): a real PointLight2D drawn by the depth shader's light():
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
## Halftone dot size, in pixels of the layer the light falls on (the dots stay put as the camera moves).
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
## The shadow's dot grid (or line spacing), world pixels (the dots stay put in the world).
@export_range(3, 40, 0.5) var shadow_dot_size: float = 12.0
## How fast the shadow falls off from solid (behind the terrain) to nothing (its far end); 1: evenly.
@export_range(0.5, 6, 0.1) var shadow_contrast: float = 2.5
## How far the shadow's edges fade, world pixels: the dots shrink toward the edge and a little
## past it, so the shadow blends into the space around it. 0: a hard edge of full-size dots.
@export_range(0, 120, 1) var shadow_soft: float = 28.0
@export var shadow_ink: Color = Color(0.04, 0.03, 0.08, 1.0)
## Give it a LampGlow halo as its source (made when there isn't one).
@export var halo: bool = true
## Circle around its placed position (while playing; 0: still): the circle's x and y radius.
@export var sway: Vector2 = Vector2.ZERO
## Seconds per lap.
@export_range(0.5, 30, 0.1, "suffix:s") var sway_period: float = 4.0

static var _tex: ImageTexture
var _home: Vector2
var _t: float = 0.0


func _ready() -> void:
	texture = falloff_texture()
	range_item_cull_mask = LAMP_MASK
	shadow_enabled = shadows and not Engine.is_editor_hint()
	shadow_item_cull_mask = 1
	shadow_color = Color(0, 0, 0, 0)
	blend_mode = BLEND_MODE_ADD
	_shape()
	_home = position
	set_process(sway != Vector2.ZERO and not Engine.is_editor_hint())
	if halo and find_children("*", "LampGlow", false, false).is_empty():
		var g: LampGlow = LampGlow.new()
		g.color = color
		g.radius = minf(radius * 0.12, 48.0)
		g.dot_size = 5.0
		add_child(g, false, INTERNAL_MODE_FRONT)
	var a: Area = Area.current(self)
	if a != null:
		(func() -> void: if is_instance_valid(a): Lamps.of(a)).call_deferred()  # (the area may still be setting up)


## The texture is made in _ready, so it's never saved in the scene: a saved copy (a stale or empty
## texture) is what the renderer frees when _ready swaps it, and that errors on load.
func _validate_property(property: Dictionary) -> void:
	if property.name == "texture":
		property.usage &= ~PROPERTY_USAGE_STORAGE


func _process(delta: float) -> void:
	_t += delta
	position = _home + swayed(sway, sway_period, _t)


## The sway offset at time `t`: round a circle (an ellipse when x and y differ), once per period.
static func swayed(amp: Vector2, period: float, t: float) -> Vector2:
	var w: float = TAU / maxf(period, 0.01)
	return Vector2(amp.x * cos(w * t), amp.y * sin(w * t))


func _shape() -> void:
	texture_scale = radius * 2.0 / float(TEXTURE_SIZE)


## The shared falloff: white, alpha 1 at the centre down to 0 at the edge, linear.
## Baked into an ImageTexture at once: a GradientTexture2D only makes its GPU texture on a deferred
## update, and handing it to the light before then errors in the Compatibility renderer.
static func falloff_texture() -> ImageTexture:
	if _tex == null:
		var img: Image = Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
		var half: float = TEXTURE_SIZE * 0.5
		for y: int in TEXTURE_SIZE:
			for x: int in TEXTURE_SIZE:
				var d: float = Vector2(x + 0.5 - half, y + 0.5 - half).length() / half
				img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0)))
		_tex = ImageTexture.create_from_image(img)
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
