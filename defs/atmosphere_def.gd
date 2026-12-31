@tool
class_name AtmosphereDef
extends Resource
## An area's air: layers behind the play layer fade toward `background`, layers in front toward
## `foreground`. Each strength (0–100, a percentage) is how much of the colour a layer at the full
## depth gets (BACK_FULL behind, FRONT_FULL in front); linear from 0 at the play layer, full
## strength past the full depth. Edited on the Area node; the layers update live in the editor.
##
## An area's own atmosphere is its **day** (plans/complete/light.md L1b): light neutral, as painted. Dusk and
## night are atmospheres used as **overlays** on top of it (overlay(); the day cycle's keys): their
## light, sun, shadow colour and sky replace the base's by the key's weight, their haze colours
## pull the base's by `haze_pull`, and `haze_scale` scales the base's strengths.

enum SunRims { PLAY, NEAR, ALL }
## Layers this close to the play layer count as near for `sun_rims`.
const NEAR_DEPTH: float = 300.0

## Where each strength applies fully.
const BACK_FULL: float = -1000.0
const FRONT_FULL: float = 1000.0
## Gradients are blended and baked at this many points.
const GRADIENT_POINTS: int = 17  ## odd, so the middle is a sample
## What an overlay replaces on its base (by weight).
const LIGHT_FIELDS: PackedStringArray = [
	"light_tint", "light_gradient", "light_from_sky", "light_brightness", "light_saturation",
	"light_shadow", "shadow_color", "glow", "sun_direction", "sun_color", "sun_strength", "sun_rim", "sun_rims",
	"sky_top", "sky_middle", "sky_horizon",
	"cloud_under", "cloud_tint", "cloud_rim", "cloud_sunset", "cloud_night", "stars", "star_fade", "sky_glow", "sky_glow_height",
]
## Colours whose alpha means "how much" (alpha 0: unset).
const UNSET_COLORS: PackedStringArray = ["sky_top", "sky_middle", "sky_horizon", "shadow_color", "sky_glow"]
const CLOUD_SHADER: String = "res://fx/cloud.gdshader"

@export_group("Haze")
## Behind: light, atmospheric.
@export var background: Color = Color("#c3cbd8"):
	set(v):
		background = v
		emit_changed()
## Behind, by height on screen (top to bottom): far layers take the colour at their height. Empty:
## `background`.
@export var background_gradient: Gradient:
	set(v):
		background_gradient = _watch(background_gradient, v)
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
## (the line key) skip it. Neutral (white, no gradient, 1, 1, 0): as drawn.
@export var light_tint: Color = Color.WHITE:
	set(v):
		light_tint = v
		emit_changed()
## The light by height on screen, top to bottom, multiplied like `light_tint`. Empty: white.
@export var light_gradient: Gradient:
	set(v):
		light_gradient = _watch(light_gradient, v)
		emit_changed()
## How much the light gradient is built from the sky (top, middle, horizon): the land lit by the
## sky above it.
@export_range(0, 1, 0.01) var light_from_sky: float = 0.0:
	set(v):
		light_from_sky = v
		emit_changed()
@export_range(0, 2, 0.01) var light_brightness: float = 1.0:
	set(v):
		light_brightness = v
		emit_changed()
@export_range(0, 2, 0.01) var light_saturation: float = 1.0:
	set(v):
		light_saturation = v
		emit_changed()
## How much the darker colours deepen, toward `shadow_color`.
@export_range(0, 1, 0.01) var light_shadow: float = 0.0:
	set(v):
		light_shadow = v
		emit_changed()
## What the darks deepen toward (alpha: how much; 0: black, plain darkening). Dusk: a cool purple.
@export var shadow_color: Color = Color(0, 0, 0, 0):
	set(v):
		shadow_color = v
		emit_changed()
## How bright glow things are (lamps, windows, painted glow masks): 0 off, 1 full. Rises through
## dusk in the day cycle.
@export_range(0, 1, 0.01) var glow: float = 0.0:
	set(v):
		glow = v
		emit_changed()

@export_group("Sun")
## The direction the sun's light travels, in degrees (0: to the right, 90: down). Edges facing the
## sun get a rim in `sun_color`.
@export_range(-180, 180, 1, "suffix:°") var sun_direction: float = 15.0:
	set(v):
		sun_direction = v
		emit_changed()
@export var sun_color: Color = Color("#ffb070"):
	set(v):
		sun_color = v
		emit_changed()
## 0: no sun.
@export_range(0, 2, 0.01) var sun_strength: float = 0.0:
	set(v):
		sun_strength = v
		emit_changed()
## Rim width in picture pixels.
@export_range(0, 24, 0.5) var sun_rim: float = 4.0:
	set(v):
		sun_rim = v
		emit_changed()
## Which layers get sun rims: the play layer only, near layers (within NEAR_DEPTH of it, both
## sides), or all. Far, finely hatched art gets noisy rims (the fill behind every stroke lights up),
## and each rim reads the picture 9 times per pixel.
@export var sun_rims: SunRims = SunRims.NEAR:
	set(v):
		sun_rims = v
		emit_changed()

@export_group("As an overlay")
## Used when this is a dusk or night overlay: how far it pulls the area's haze colours toward its
## own at full weight (0: keeps the area's).
@export_range(0, 1, 0.01) var haze_pull: float = 0.0:
	set(v):
		haze_pull = v
		emit_changed()
## Multiplies the area's haze strengths at full weight (dusk about 0.5: colour from light, not fog).
@export_range(0, 2, 0.01) var haze_scale: float = 1.0:
	set(v):
		haze_scale = v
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
## The backdrop's sky as a gradient, top of the screen to the bottom. Alpha is how much (0: the
## backdrop's own colour).
@export var sky_top: Color = Color(0, 0, 0, 0):
	set(v):
		sky_top = v
		emit_changed()
## Alpha 0: halfway between top and horizon.
@export var sky_middle: Color = Color(0, 0, 0, 0):
	set(v):
		sky_middle = v
		emit_changed()
@export var sky_horizon: Color = Color(0, 0, 0, 0):
	set(v):
		sky_horizon = v
		emit_changed()

## A faint band of glow just above the horizon (alpha: how much; 0 none), drawn by the backdrop's
## sky pass (plans/sky.md SK5). Height: how far up it reaches, as a share of the screen.
@export var sky_glow: Color = Color(0, 0, 0, 0):
	set(v):
		sky_glow = v
		emit_changed()
@export_range(0, 1, 0.01) var sky_glow_height: float = 0.12:
	set(v):
		sky_glow_height = v
		emit_changed()
## Stars in the backdrop's sky (0–1; plans/sky.md SK5): night 1, dusk about 0.15, day 0. They come
## out from the top of the sky down as it rises, brightest first.
@export_range(0, 1, 0.01) var stars: float = 0.0:
	set(v):
		stars = v
		emit_changed()
## How far down the sky the stars reach at full strength: a share of a sky one screen tall that ends at
## the backdrop's horizon (the screen's bottom without one). 0.8: they stop 0.2 screens above it.
@export_range(0, 1, 0.01) var star_fade: float = 0.75:
	set(v):
		star_fade = v
		emit_changed()

@export_group("Clouds")
## Multiplies the clouds' underside band (alpha: how much; plans/sky.md SK4). Day: a cool grey
## shadow; dusk: hot pink to orange (lit from below); night: deep navy.
@export var cloud_under: Color = Color(0.86, 0.88, 0.96, 1.0):
	set(v):
		cloud_under = v
		emit_changed()
## Multiplies the whole cloud (alpha: how much): night darkens them to silhouettes.
@export var cloud_tint: Color = Color(1, 1, 1, 1):
	set(v):
		cloud_tint = v
		emit_changed()
## The clouds' rim from the sun (or the brightest moon), × the light's strength.
@export_range(0, 3, 0.01) var cloud_rim: float = 1.0:
	set(v):
		cloud_rim = v
		emit_changed()
## Which of a cloud's colour states this look is (plans/cloud-art.md; CloudDef day / sunset / night):
## both 0 is day; the dusk preset sets sunset 1, the night preset night 1. They blend with the cycle,
## so clouds move between their states' colours as the hour runs.
@export_range(0, 1, 0.01) var cloud_sunset: float = 0.0:
	set(v):
		cloud_sunset = v
		emit_changed()
@export_range(0, 1, 0.01) var cloud_night: float = 0.0:
	set(v):
		cloud_night = v
		emit_changed()

var _baked: Dictionary = {}  ## cached: "light" / "haze" → Gradient or null


func _init() -> void:
	changed.connect(func() -> void: _baked.clear())


## A gradient field's setter: follow the new gradient's edits (editor), drop the old one's.
func _watch(old: Gradient, new: Gradient) -> Gradient:
	if old != null and old.changed.is_connected(emit_changed):
		old.changed.disconnect(emit_changed)
	if new != null and not new.changed.is_connected(emit_changed):
		new.changed.connect(emit_changed)
	return new


## How much of the colour at depth `d` with this strength: strength / 100 × clamp(d / full, 0, 1).
## `full` is BACK_FULL or FRONT_FULL (the side `d` is on).
static func amount(strength: float, d: float, full: float) -> float:
	return clampf(strength / 100.0, 0.0, 1.0) * clampf(d / full, 0.0, 1.0)


## How a layer at depth `d` looks: { color, amount, haze_grad } (the haze; amount 0 at the play
## layer, haze_grad behind only), plus the light and sun, the same at every depth: { tint,
## light_grad, brightness, saturation, shadow, shadow_color, line_lum, line_sat, glow, sun_dir,
## sun_color, sun_strength, sun_rim }. light_grad / haze_grad: Gradients or null.
func look(d: float) -> Dictionary:
	var l: Dictionary = {
		"tint": light_tint, "light_grad": light_baked(), "brightness": light_brightness,
		"saturation": light_saturation, "shadow": light_shadow,
		"shadow_color": LightStep.shadow_rgb(shadow_color), "line_lum": line_lum,
		"line_sat": line_sat, "glow": glow, "sun_dir": -sun_vector(), "sun_color": sun_color,
		"sun_strength": sun_strength if sun_rims_at(d) else 0.0, "sun_rim": sun_rim, "haze_grad": null,
		"cloud_under": cloud_under, "cloud_tint": cloud_tint, "cloud_rim": cloud_rim,
		"cloud_sunset": cloud_sunset, "cloud_night": cloud_night,
		"rim_strength": sun_strength,
	}
	if d < 0.0:
		l.color = background
		l.amount = amount(background_strength, d, BACK_FULL)
		l.haze_grad = background_gradient
	elif d > 0.0:
		l.color = foreground
		l.amount = amount(foreground_strength, d, FRONT_FULL)
	else:
		l.color = background
		l.amount = 0.0
	return l


## Layers at depth `d` get sun rims (`sun_rims`).
func sun_rims_at(d: float) -> bool:
	match sun_rims:
		SunRims.PLAY:
			return is_zero_approx(d)
		SunRims.NEAR:
			return absf(d) <= NEAR_DEPTH
	return true


## The light in a look is neutral (as drawn): no tint, gradient, brightness, saturation or shadow.
## (The sun is separate.)
static func neutral(l: Dictionary) -> bool:
	return l.tint == Color.WHITE and l.get("light_grad") == null and is_equal_approx(l.brightness, 1.0) \
		and is_equal_approx(l.saturation, 1.0) and is_zero_approx(l.shadow)


## The unit vector the sun's light travels along (screen space, y down).
func sun_vector() -> Vector2:
	return Vector2.from_angle(deg_to_rad(sun_direction))


## A sun direction mirrored left to right (dawn: dusk's sun from the other side).
static func mirrored(deg: float) -> float:
	return wrapf(180.0 - deg, -180.0, 180.0)


## The light gradient the shader uses: `light_gradient` (or white) toward the sky by
## `light_from_sky`. Null when that's all white (no gradient, or no sky to take from).
func light_baked() -> Gradient:
	if _baked.has("light"):
		return _baked.light
	var g: Gradient = null
	var sky_set: bool = sky_top.a > 0.0 or sky_middle.a > 0.0 or sky_horizon.a > 0.0
	if light_gradient != null or (light_from_sky > 0.0 and sky_set):
		var cols: PackedColorArray = []
		for i: int in GRADIENT_POINTS:
			var y: float = float(i) / float(GRADIENT_POINTS - 1)
			var c: Color = light_gradient.sample(y) if light_gradient != null else Color.WHITE
			cols.append(Color(c.lerp(sky_at(y, Color.WHITE), light_from_sky), 1.0))
		g = _gradient_of(cols)
	_baked.light = g
	return g


## The sky's three colours, top / middle / horizon: each set colour over `own` (the backdrop's
## colour) by its alpha; an unset middle is halfway between top and horizon.
func sky(own: Color) -> Array[Color]:
	var top: Color = own.lerp(Color(sky_top, 1.0), sky_top.a)
	var bottom: Color = own.lerp(Color(sky_horizon, 1.0), sky_horizon.a)
	var mid: Color = top.lerp(bottom, 0.5).lerp(Color(sky_middle, 1.0), sky_middle.a)
	var out: Array[Color] = [top, mid, bottom]
	return out


## The sky's colour at height `y` (0 top, 1 bottom of the screen).
func sky_at(y: float, own: Color) -> Color:
	var s: Array[Color] = sky(own)
	return s[0].lerp(s[1], y * 2.0) if y < 0.5 else s[1].lerp(s[2], y * 2.0 - 1.0)


## Partway from atmosphere `a` to `b` at depth `d` (a zone's air easing in): every colour, number
## and gradient blends.
static func blend(a: AtmosphereDef, b: AtmosphereDef, d: float, w: float) -> Dictionary:
	if w <= 0.0:
		return a.look(d)
	if w >= 1.0:
		return b.look(d)
	return mix(a, b, w).look(d)


## A colour through a look, as the shader does it (alpha kept), at height `y` on screen: the light
## step weighted by (1 − line key), then the haze. (Not the sun's rims: sun_rim_at.)
static func shade(c: Color, l: Dictionary, y: float = 0.5) -> Color:
	var out: Color = c
	if l.has("tint") and not neutral(l):
		var t: Color = l.tint
		var g: Gradient = l.get("light_grad")
		if g != null:
			t = t * g.sample(y)
		out = LightStep.make(t, l.brightness, l.saturation, l.shadow,
			Color(l.get("shadow_color", Color.BLACK), 1.0)).lit(c, l.line_lum, l.line_sat)
	var to: Color = l.color
	var hg: Gradient = l.get("haze_grad")
	if hg != null:
		to = hg.sample(y)
	return Color(out.lerp(to, float(l.amount)), c.a)


# ---------------- mixing, overlays ----------------

## A new atmosphere `w` of the way from `a` to `b`: every saved field lerped (strengths rounded,
## gradients sampled at GRADIENT_POINTS, an unset colour taking the other side's, the sun's
## direction and colour from whichever side has a sun). The same atmosphere twice: itself.
static func mix(a: AtmosphereDef, b: AtmosphereDef, w: float) -> AtmosphereDef:
	if a == b:
		return a
	var out: AtmosphereDef = AtmosphereDef.new()
	for p: Dictionary in a.get_property_list():
		if not (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(p.usage) & PROPERTY_USAGE_STORAGE):
			continue
		var n: String = p.name
		var va: Variant = a.get(n)
		var vb: Variant = b.get(n)
		if n == "light_gradient":
			out.light_gradient = mix_gradient(a.light_gradient, Color.WHITE, b.light_gradient, Color.WHITE, w)
		elif n == "background_gradient":
			out.background_gradient = mix_gradient(a.background_gradient, a.background, b.background_gradient, b.background, w)
		elif n in UNSET_COLORS:
			out.set(n, mix_unset(va, vb, w))
		elif n == "sun_direction" or n == "sun_color":
			var from: Variant = vb if a.sun_strength <= 0.0 else va
			var to: Variant = va if b.sun_strength <= 0.0 else vb
			out.set(n, rad_to_deg(lerp_angle(deg_to_rad(from), deg_to_rad(to), w)) if n == "sun_direction" else (from as Color).lerp(to, w))
		elif va is int:
			out.set(n, roundi(lerpf(va, vb, w)))
		else:
			out.set(n, lerp(va, vb, w))
	return out


## Two "alpha is how much" colours blended: an unset side (alpha 0) takes the other's colour, so
## only the amount fades.
static func mix_unset(a: Color, b: Color, w: float) -> Color:
	if a.a <= 0.0:
		a = Color(b, 0.0)
	if b.a <= 0.0:
		b = Color(a, 0.0)
	return a.lerp(b, w)


## Gradient `ga` (or flat `ca` when null) `w` of the way to `gb` (or flat `cb`), sampled at
## GRADIENT_POINTS. Both null: null.
static func mix_gradient(ga: Gradient, ca: Color, gb: Gradient, cb: Color, w: float) -> Gradient:
	if ga == null and gb == null:
		return null
	if w <= 0.0 and ga != null:
		return ga
	if w >= 1.0 and gb != null:
		return gb
	var cols: PackedColorArray = []
	for i: int in GRADIENT_POINTS:
		var y: float = float(i) / float(GRADIENT_POINTS - 1)
		var x: Color = ga.sample(y) if ga != null else ca
		var z: Color = gb.sample(y) if gb != null else cb
		cols.append(x.lerp(z, w))
	return _gradient_of(cols)


static func _gradient_of(cols: PackedColorArray) -> Gradient:
	var g: Gradient = Gradient.new()
	var offs: PackedFloat32Array = []
	for i: int in cols.size():
		offs.append(float(i) / float(cols.size() - 1))
	g.offsets = offs
	g.colors = cols
	return g


## The area's `base` with overlay `ov` on top, `weight` of the way: the overlay's light, sun,
## shadow colour and sky; the base's haze colours pulled toward the overlay's by `haze_pull` and
## its strengths times `haze_scale`. `mirror`: the overlay's sun from the other side (dawn).
static func overlay(base: AtmosphereDef, ov: AtmosphereDef, weight: float, mirror: bool = false) -> AtmosphereDef:
	var target: AtmosphereDef = base.duplicate()
	for f: String in LIGHT_FIELDS:
		target.set(f, ov.get(f))
	if mirror:
		target.sun_direction = mirrored(ov.sun_direction)
	target.background = base.background.lerp(ov.background, ov.haze_pull)
	target.foreground = base.foreground.lerp(ov.foreground, ov.haze_pull)
	target.background_gradient = mix_gradient(base.background_gradient, base.background,
		ov.background_gradient, ov.background, ov.haze_pull) if ov.haze_pull > 0.0 else base.background_gradient
	target.background_strength = roundi(base.background_strength * ov.haze_scale)
	target.foreground_strength = roundi(base.foreground_strength * ov.haze_scale)
	if weight >= 1.0:
		return target
	return mix(base, target, weight)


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


## The sun's outline rim at pixel `p` of `img` (fx/light.gdshaderinc rim_outline): opaque here and
## clear within `width` pixels toward the sun (`to_sun`, a unit vector). 0..1.
static func sun_rim_at(img: Image, p: Vector2i, to_sun: Vector2, width: float) -> float:
	var clear: float = 0.0
	for i: int in range(1, 5):
		var q: Vector2i = Vector2i((Vector2(p) + to_sun * width * float(i) * 0.25).round())
		q = q.clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE)
		clear = maxf(clear, 1.0 - img.get_pixelv(q).a)
	return img.get_pixelv(p).a * clear


# ---------------- putting it on a layer ----------------

static var _textures: Dictionary = {}  ## Gradient → its baked GradientTexture1D (a few kept)


## A depth material showing look `l`.
static func material(l: Dictionary) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://fx/depth.gdshader")
	set_look(m, l)
	return m


## A gradient as a small texture for the shader (cached; the cache is cleared when it grows).
static func texture_of(g: Gradient) -> Texture2D:
	if _textures.has(g):
		return _textures[g]
	if _textures.size() > 64:
		_textures.clear()
	var t: GradientTexture1D = GradientTexture1D.new()
	t.gradient = g
	t.width = 64
	_textures[g] = t
	return t


## Puts look `l` on a depth material. `unlit`: the haze only (glow things in a depth layer).
static func set_look(m: ShaderMaterial, l: Dictionary, unlit: bool = false) -> void:
	m.set_shader_parameter(&"color", l.color)
	m.set_shader_parameter(&"amount", l.amount)
	m.set_shader_parameter(&"glow", float(l.get("glow", 0.0)))
	var hg: Gradient = l.get("haze_grad")
	m.set_shader_parameter(&"use_haze_tex", hg != null)
	if hg != null:
		m.set_shader_parameter(&"haze_tex", texture_of(hg))
	var lit: bool = not unlit and l.has("tint") and not neutral(l)
	m.set_shader_parameter(&"lit", lit)
	if lit:
		var lg: Gradient = l.get("light_grad")
		m.set_shader_parameter(&"tint", l.tint)
		m.set_shader_parameter(&"use_light_tex", lg != null)
		if lg != null:
			m.set_shader_parameter(&"light_tex", texture_of(lg))
		m.set_shader_parameter(&"brightness", l.brightness)
		m.set_shader_parameter(&"saturation", l.saturation)
		m.set_shader_parameter(&"shadow", l.shadow)
		m.set_shader_parameter(&"shadow_color", l.get("shadow_color", Color.BLACK))
		m.set_shader_parameter(&"line_lum", l.line_lum)
		m.set_shader_parameter(&"line_sat", l.line_sat)
	var sun: float = 0.0 if unlit else float(l.get("sun_strength", 0.0))
	m.set_shader_parameter(&"sun_strength", sun)
	if sun > 0.0:
		m.set_shader_parameter(&"sun_dir", l.sun_dir)
		m.set_shader_parameter(&"sun_color", l.sun_color)
		m.set_shader_parameter(&"sun_rim", l.sun_rim)
		m.set_shader_parameter(&"line_lum", l.line_lum)
		m.set_shader_parameter(&"line_sat", l.line_sat)
	if m.shader != null and m.shader.resource_path == CLOUD_SHADER:
		set_cloud_look(m, l)


## The cloud shader's own part of a look: its colours and the sun's rim on every layer.
static func set_cloud_look(m: ShaderMaterial, l: Dictionary) -> void:
	m.set_shader_parameter(&"cloud_under", l.get("cloud_under", Color.WHITE))
	m.set_shader_parameter(&"cloud_tint", l.get("cloud_tint", Color.WHITE))
	m.set_shader_parameter(&"cloud_rim", float(l.get("cloud_rim", 1.0)))
	m.set_shader_parameter(&"cloud_sunset", float(l.get("cloud_sunset", 0.0)))
	m.set_shader_parameter(&"cloud_night", float(l.get("cloud_night", 0.0)))
	m.set_shader_parameter(&"rim_strength", float(l.get("rim_strength", 0.0)))
	m.set_shader_parameter(&"rim_dir", l.get("sun_dir", Vector2(-1, 0)))
	m.set_shader_parameter(&"rim_color", l.get("sun_color", Color.WHITE))


## Nodes in this group skip the light step, with their children (lamps, windows, shots, effects).
const GLOW: StringName = &"glow"


## Draws `item` and its descendants with `m` (null: use their own materials again). Descendant
## branches with glow, glow masks or their own material are left alone. Changes go through the
## RenderingServer so the editor never saves the atmosphere overrides into the scene.
static func tint(item: CanvasItem, m: ShaderMaterial) -> void:
	RenderingServer.canvas_item_set_material(item.get_canvas_item(), m.get_rid() if m != null else RID())
	_use_parent(item, m != null)


static func _use_parent(item: Node, on: bool) -> void:
	for n: Node in item.get_children():
		if not n is CanvasItem or n.is_in_group(GLOW) or is_masked(n):
			continue
		var c: CanvasItem = n
		if c.material != null and not c.use_parent_material:
			continue
		RenderingServer.canvas_item_set_use_parent_material(c.get_canvas_item(), on or c.use_parent_material)
		_use_parent(c, on)


## `item` draws with its own depth material with a glow mask (`masked` on): the area keeps its look
## up to date, and the mask's white parts skip the light and brighten with `glow`.
static func is_masked(item: Node) -> bool:
	var m: ShaderMaterial = (item as CanvasItem).material as ShaderMaterial if item is CanvasItem else null
	return m != null and m.shader != null and m.shader.resource_path == "res://fx/depth.gdshader" \
		and m.get_shader_parameter(&"masked") == true
