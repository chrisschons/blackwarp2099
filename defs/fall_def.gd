@tool
class_name FallDef
extends Resource
## How a waterfall looks (plans/waterfall.md): flat colour, cel shaded. A Waterfall piece picks one
## (`look`); content/falls/water.tres is water, lava will be another. Nothing in the piece or
## fx/fall.gdshader is water-only: tones, speeds and options all come from here.
## WF1b: one foam field (a few noise layers riding the flow, averaged, plus white edge, lip and
## bottom terms) cut hard into white foam over a see-through base.
## The static functions are the shader's maths (fx/fall.gdshaderinc), kept here so they can be tested.

enum Tone { BASE, FOAM, CRUST, INK, UNDER }

## The edge foam is this share of `edge_foam` at the lip, full from PINCH_Y px down.
const PINCH: float = 0.3
const PINCH_Y: float = 40.0

@export_group("Tones")
@export var foam: Color = Color("#eaf8f6")
## The water between the foam, at base_alpha (see-through), fading to clear over top_fade px
## below the lip.
@export var base: Color = Color("#3f8fa6")
@export_range(0, 1, 0.01) var base_alpha: float = 0.35
@export_range(0, 400, 1, "suffix:px") var top_fade: float = 60.0

@export_group("Flow")
## How fast it leaves the lip (px/s) and how fast it speeds up as it falls (px/s²).
@export_range(0, 2000, 1, "suffix:px/s") var speed: float = 160.0
@export_range(0, 4000, 1, "suffix:px/s²") var accel: float = 900.0

@export_group("Foam")
## How many noise layers are averaged into the field (1: a single noise; more: the bits join up).
@export_range(1, 3, 1) var foam_layers: int = 3
## White where the field is past this (higher: less foam).
@export_range(0, 1, 0.01) var foam_cut: float = 0.6
## A foam blob's size across and tall at the lip (px; it stretches as the fall speeds up).
@export_range(1, 200, 0.5, "suffix:px") var foam_width: float = 9.0
@export_range(2, 600, 1, "suffix:px") var foam_length: float = 40.0
## The second and third layers drift sideways this many px per px fallen (left and right).
@export_range(0, 1, 0.005) var layer_drift: float = 0.06
## The white sides: the field rises within this many px of each side (pinched near the lip).
@export_range(0, 60, 0.5, "suffix:px") var edge_foam: float = 7.0
## How far the sides waver (px).
@export_range(0, 40, 0.5, "suffix:px") var edge_wobble: float = 4.0
## The white lip: the field rises within this many px below the lip and breaks into the flow.
@export_range(0, 80, 0.5, "suffix:px") var lip_band: float = 12.0
## The bottom: the field rises over this many px above the end, solid white at the end (WF2's
## foam sits on it).
@export_range(0, 120, 0.5, "suffix:px") var foam_band: float = 22.0

@export_group("Where it lands")
## Looped at the bottom (another look swaps them: lava has embers, smoke and glowing splashes).
## Their emitters' boxes are fitted to the bottom's width. Unlit effects glow.
## Foam: a churning flat shape at the base (water or terrain).
@export var foam_effect: EffectDef
## Mist: big faint shapes rising and drifting with the wind (more for wider falls), at mist_alpha.
@export var mist_effect: EffectDef
@export_range(0, 1, 0.01) var mist_alpha: float = 0.5
## Spray: droplets thrown out from the base, falling back.
@export var spray_effect: EffectDef
## Landing on terrain (no water under it): splashes off the ground.
@export var landing_effect: EffectDef
## The foam band on the water: flat patches leaving the base both ways, shrinking away. This many a
## second per 100 px of the bottom's width, this fast (px/s), living this long, this big (px).
@export_range(0, 60, 0.5) var band_rate: float = 10.0
@export_range(0, 400, 1, "suffix:px/s") var band_speed: float = 40.0
@export_range(0.1, 10, 0.05, "suffix:s") var band_life: float = 2.2
@export_range(1, 60, 0.5, "suffix:px") var band_size: float = 9.0
## Drawn-only ripples on the water around the base (px; never pushes its springs).
@export_range(0, 10, 0.1, "suffix:px") var stir: float = 1.2

@export_group("Through it")
## A body in the fall blocks the water: a gap below it `gap_size` × its radius to each side, with
## the same white wobbly flowing edge as the fall's sides; nothing is cut in the top `cut_from` px.
@export_range(0.3, 4, 0.05) var gap_size: float = 2.4
## The gap's top starts this × the body's radius above its centre (0: at its centre).
@export_range(0, 3, 0.05) var gap_lift: float = 0.5
@export_range(0, 400, 1, "suffix:px") var cut_from: float = 40.0
## The water closes back in below a body: the gap narrows on a curve and shuts this far below it
## (px; a rounded point, not a flat end).
@export_range(10, 2000, 1, "suffix:px") var gap_reach: float = 280.0
## The gap's top is an arch, not a flat line: it comes down toward the walls by this × the gap's half
## width (at the body while it's there, and as the water closes in after it leaves; 0: flat).
@export_range(0, 4, 0.05) var gap_round: float = 1.0
## While a body's in the fall, the water splashes off its top this often (enter_effect, smaller).
@export_range(0.02, 1, 0.01, "suffix:s") var splash_every: float = 0.08
## Played where a body goes in or comes out of the sheet (and smaller while it's in it), and where a
## shot crosses it.
@export var enter_effect: EffectDef
## Churning on top of a body while it's in the fall, drawn over it (fitted to its width; empty: none).
@export var body_foam_effect: EffectDef
@export var shot_effect: EffectDef

@export_group("Wind")
## The bottom sways this many px per px/s of the area's wind (the top stays put), at most sway_max.
@export_range(0, 2, 0.01) var sway: float = 0.25
@export_range(0, 400, 1, "suffix:px") var sway_max: float = 60.0

@export_group("Far")
## On back layers it's the shader only (no particles): a flat mist this tall at the bottom instead.
@export_range(0, 200, 1, "suffix:px") var far_mist: float = 36.0

@export_group("Wet")
## While the area's wet (rain), the fall is up to this much wider and runs this much faster.
@export_range(0, 2, 0.01) var wet_width: float = 0.2
@export_range(0, 2, 0.01) var wet_speed: float = 0.3

@export_group("Sound")
## A looping roar (a SoundDef id), heard within roar_range px of the fall (more for bigger falls),
## loudest beside it.
@export var roar: StringName = &"waterfall_roar"
@export_range(0, 5000, 10, "suffix:px") var roar_range: float = 900.0
@export_range(0, 2, 0.01) var roar_volume: float = 1.0

@export_group("Under layer")
## A faster, fainter layer under the foam in `light` (0: off).
@export_range(0, 1, 0.01) var under_alpha: float = 0.0
@export var light: Color = Color("#9fe0e6")
## Its speed, × the flow's.
@export_range(0.1, 4, 0.05) var under_speed: float = 1.6

@export_group("Crust")
## Dark patches drifting down with the flow (lava; 0: none).
@export_range(0, 1, 0.01) var crust: float = 0.0
@export var crust_color: Color = Color("#2a1410")
@export_range(4, 200, 1, "suffix:px") var crust_size: float = 40.0

@export_group("Ink")
## Ink on the sides (screen px; 0: off).
@export_range(0, 8, 0.25, "suffix:px") var outline: float = 0.0
@export var ink: Color = Color("#0b1016")

@export_group("Brush")
## Brushy edges: strokes along the flow at the sides (and gaps' walls), in the foam colour, thick at
## the edge and breaking up brush_width px in and brush_out px out (both 0: off). How wide and how
## long a stroke is.
@export_range(0, 80, 0.5, "suffix:px") var brush_width: float = 0.0
@export_range(0, 40, 0.5, "suffix:px") var brush_out: float = 0.0
@export_range(0.5, 20, 0.1, "suffix:px") var brush_thin: float = 3.0
@export_range(4, 400, 1, "suffix:px") var brush_long: float = 70.0
## How solid the strokes are at the edge: 0 a few, 0.5 broken strokes, 1 a solid band.
@export_range(0, 1, 0.01) var brush_fill: float = 0.5

@export_group("Halftone")
## Halftone over the base: a dot grid in the sheet's own space whose dots grow with slowly drifting
## smooth noise. `dots`: the biggest dot (share of a cell; 0: off); its colour; the grid's spacing and
## angle; the noise's patch size and how it moves (px/s; (0, −12): slowly upward); how much the
## noise rides the flow as well (0: not at all).
@export_range(0, 1, 0.01) var dots: float = 0.0
@export var dot_color: Color = Color.BLACK
@export_range(2, 40, 0.5, "suffix:px") var dot_size: float = 7.0
@export_range(0, 90, 1, "suffix:°") var dot_angle: float = 45.0
@export_range(10, 1000, 1, "suffix:px") var dot_scale: float = 90.0
## How much of the base the dots cover: 0 a few sparse patches, 0.5 about half, 1 nearly all.
@export_range(0, 1, 0.01) var dot_density: float = 0.5
@export var dot_drift: Vector2 = Vector2(0, -12)
@export_range(0, 1, 0.01) var dot_flow: float = 0.0

@export_group("Stars")
## A twinkling starfield in the base, fixed to the screen (the tear's stars, no fog): the fall reads
## as a window it pours past. Under the halftone dots. Layers 1–3; stars per screen height.
@export var stars: bool = false
@export_range(1, 3, 1) var star_layers: int = 3
@export_range(1, 60, 0.5) var star_density: float = 12.0
@export var star_cool: Color = Color(0.85, 0.92, 1.0)
@export var star_pink: Color = Color(1.0, 0.6, 0.85)
## The stars move with the halftone's dot_drift × this (2: twice as fast; 0: fixed to the screen).
@export_range(0, 10, 0.1) var star_drift: float = 2.0
## (Falls) the stars seen through the flow, bent like through water: how far, screen px (0: straight).
@export_range(0, 60, 0.5, "suffix:px") var star_refract: float = 14.0

@export_group("Oil")
## The oil film on the fall (plans/oil-and-tears.md OS2; content/oil/slick.tres). Empty: none (water).
@export var film: OilFilmDef
## How strongly the film covers the fall below the creep line.
@export_range(0, 1, 0.01) var film_strength: float = 0.9
## The slick climbs this share of the fall's length up from the bottom, in ragged fingers dipping
## down by `creep_fingers` (share of that height) that wander at `creep_speed`.
@export_range(0, 1, 0.01) var creep_height: float = 0.35
@export_range(0, 1, 0.01) var creep_fingers: float = 0.5
@export_range(0, 2, 0.01) var creep_speed: float = 0.15
## The bottom share of the fall that blends into the pool's own top (no join).
@export_range(0, 0.5, 0.005) var seam: float = 0.12

@export_group("Options")
## Self-lit: skips the area's light (lava). Water leaves it off and darkens at night.
@export var glow: bool = false
## Bends what's behind it (px; 0: off). Heat haze for lava; water leaves it off.
@export_range(0, 40, 0.5, "suffix:px") var refract: float = 0.0
## 0: the bend is a round wobble; 1: vertical shear (what's behind dragged up and down in thin
## columns riding the flow).
@export_range(0, 1, 0.01) var refract_shear: float = 0.0
## How much of what's behind shows through the opaque parts (only with refract on; the see-through
## parts already show it, bent, by their alpha).
@export_range(0, 1, 0.01) var clear: float = 0.0


## The flow's speed (px/s) `y` px below the lip: a falling body, v² = v0² + 2ay.
static func speed_at(y: float, v0: float, a: float) -> float:
	return sqrt(maxf(v0 * v0 + 2.0 * a * maxf(y, 0.0), 0.0))


## How long the flow takes to fall `y` px from the lip (s). The foam is drawn at
## (travel_time(y) − time), so it rides the flow and stretches as it speeds up.
static func travel_time(y: float, v0: float, a: float) -> float:
	y = maxf(y, 0.0)
	if a <= 0.0001:
		return y / maxf(v0, 0.0001)
	return (speed_at(y, v0, a) - v0) / a


## A falloff: 1 at d = 0, 0 from d = width on, rising sharply (squared). 0 when width is 0.
static func rise(d: float, width: float) -> float:
	if width <= 0.0:
		return 0.0
	var t: float = clampf(1.0 - d / width, 0.0, 1.0)
	return t * t


## The white sides' term `edge` px in from a side, `y` px below the lip (pinched near the lip).
func edge_term(edge: float, y: float) -> float:
	return rise(edge, edge_foam * lerpf(PINCH, 1.0, smoothstep(0.0, PINCH_Y, y)))


## The foam field (0..1): the noise samples averaged, plus the sides', lip's and bottom's terms.
## `edge` px from the nearest side, `y` px below the lip, `bottom` px above the end.
func foam_field(samples: PackedFloat32Array, edge: float, y: float, bottom: float) -> float:
	var avg: float = 0.0
	for s: float in samples:
		avg += s
	avg /= maxf(samples.size(), 1)
	return clampf(avg + edge_term(edge, y) + rise(y, lip_band) + rise(bottom, foam_band), 0.0, 1.0)


## The tone at a pixel: ink at the sides, foam past the cut, crust, else the see-through base.
func tone_at(edge: float, field: float, crusty: bool) -> Tone:
	if outline > 0.0 and edge < outline:
		return Tone.INK
	if field > foam_cut:
		return Tone.FOAM
	if crust > 0.0 and crusty:
		return Tone.CRUST
	return Tone.BASE


## The base's alpha `y` px below the lip: base_alpha, faded to 0 at the lip over top_fade.
func base_alpha_at(y: float) -> float:
	if top_fade <= 0.0:
		return base_alpha
	return base_alpha * smoothstep(0.0, top_fade, y)


## A tone's alpha at `y` (foam, ink and crust are opaque).
func alpha_of(t: Tone, y: float) -> float:
	match t:
		Tone.BASE:
			return base_alpha_at(y)
		Tone.UNDER:
			return under_alpha
	return 1.0


func color_of(t: Tone) -> Color:
	match t:
		Tone.FOAM:
			return foam
		Tone.CRUST:
			return crust_color
		Tone.INK:
			return ink
		Tone.UNDER:
			return light
	return base


## The bottom's effects for where it lands: "water", "ground" or "" (nothing under it), as
## { slot: EffectDef } for the ones set.
func bottom_effects(lands: String) -> Dictionary:
	var out: Dictionary = {}
	if lands == "":
		return out
	for k: String in ["foam", "mist", "spray"]:
		var e: EffectDef = get(k + "_effect")
		if e != null:
			out[k] = e
	if lands == "ground" and landing_effect != null:
		out["landing"] = landing_effect
	return out


## A copy of `e` whose box and line emitters are `width` px wide (the fall's bottom).
static func fit_effect(e: EffectDef, width: float) -> EffectDef:
	var c: EffectDef = e.duplicate(true)
	for L: EffectLayer in c.layers:
		if L.kind == EffectLayer.Kind.EMITTER and (L.from == EffectLayer.From.BOX or L.from == EffectLayer.From.LINE):
			L.from_size.x = width
	return c


## A foam band patch: { x (signed px from the base), v (px/s, outward), age, life, size }.
static func new_patch(side: float, speed_px: float, life_s: float, size_px: float, start: float) -> Dictionary:
	return { "x": side * start, "v": side * speed_px, "age": 0.0, "life": life_s, "size": size_px }


## Steps a patch: it moves outward, slowing a little, and shrinks to nothing over its life (flat:
## it fades by shrinking). Returns false when it's gone.
static func step_patch(p: Dictionary, dt: float) -> bool:
	p.age += dt
	p.x += p.v * dt
	p.v *= maxf(0.0, 1.0 - 0.4 * dt)
	return p.age < p.life


## A patch's drawn size now.
static func patch_size(p: Dictionary) -> float:
	return p.size * clampf(1.0 - p.age / maxf(p.life, 0.0001), 0.0, 1.0)


## The gap under a body (plans/waterfall-gap.md) is its path in the flow's own space. Each parcel
## of water only falls, so it has a fixed phase `travel(y) − time`. A body's trail is samples
## { x, y, s } (the sheet's UV space; s its phase: travel(y) − t when it was there), oldest first,
## phases falling. Water at phase sp passed the body's height when the body's phase was sp: the gap
## is the trail at sp, as wide as the body, measured sideways. Catmull-Rom between the samples keeps
## it one smooth curve. The shader (fx/fall.gdshaderinc, trail_at / the gap loop) does the same.


## Catmull-Rom through p0..p3 at u (0: p1, 1: p2).
static func catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, u: float) -> Vector2:
	var u2: float = u * u
	return 0.5 * (2.0 * p1 + (p2 - p0) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u2 * u)


## Where the body was (x, y) when its phase was sp: on the smooth curve through its trail; clamped
## to the trail's ends.
static func gap_center(trail: Array, sp: float) -> Vector2:
	var n: int = trail.size()
	if n == 0:
		return Vector2.ZERO
	if n == 1 or sp >= float(trail[0].s):
		return Vector2(trail[0].x, trail[0].y)
	if sp <= float(trail[n - 1].s):
		return Vector2(trail[n - 1].x, trail[n - 1].y)
	var i: int = 0
	while i < n - 2 and float(trail[i + 1].s) > sp:
		i += 1
	var a: Dictionary = trail[maxi(i - 1, 0)]
	var b: Dictionary = trail[i]
	var c: Dictionary = trail[i + 1]
	var d: Dictionary = trail[mini(i + 2, n - 1)]
	var u: float = (float(b.s) - sp) / maxf(float(b.s) - float(c.s), 0.000001)
	return catmull(Vector2(a.x, a.y), Vector2(b.x, b.y), Vector2(c.x, c.y), Vector2(d.x, d.y), u)


## The gap's distance at (x, y) in the sheet's UV space (px; negative inside), for a body of half
## width r with this trail: sideways from its curve, widened by how far it swept sideways while the
## water passed it, narrowing to nothing `reach` below it; closed above the newest sample (water that
## hasn't reached it, or passed after it left) and below the oldest (passed before it came).
## `tr` is travel(y), `time` the clock, `v` the flow's speed at y.
static func gap_distance(trail: Array, r: float, x: float, y: float, tr: float, time: float, v: float, reach: float,
		round_k: float = 0.0) -> float:
	var n: int = trail.size()
	if n == 0:
		return INF
	var sp: float = tr - time
	# (Water that passed earlier has a larger phase: below the newest sample's phase it hasn't reached
	# the body yet, or passed after it left; above the oldest's it passed before the body came.)
	var top: float = (float(trail[n - 1].s) - sp) * v
	var bot: float = (sp - float(trail[0].s)) * v
	var c: Vector2 = gap_center(trail, sp)
	var h: float = r / maxf(v, 1.0)
	var wide: float = 0.5 * absf(gap_center(trail, sp + h).x - gap_center(trail, sp - h).x)
	var w: float = (r + wide) * sqrt(clampf(1.0 - (y - c.y) / maxf(reach, 1.0), 0.0, 1.0))
	# The top arches: at the centre line, lower toward the walls.
	var k: float = clampf(absf(x - c.x) / maxf(w, 0.0001), 0.0, 1.0)
	top += round_k * (r + wide) * k * k
	return maxf(maxf(absf(x - c.x) - w, top), bot)


## Keeps a trail's phases falling (newest last): a body diving faster than the water would push one
## above the one before it; that part just closes up.
static func clamp_phases(trail: Array) -> void:
	for i: int in range(1, trail.size()):
		trail[i].s = minf(float(trail[i].s), float(trail[i - 1].s) - 0.0001)


## How far the sheet is swayed `y` px below the lip when the bottom is `bottom_sway` px over.
static func sway_at(y: float, len: float, bottom_sway: float) -> float:
	var u: float = clampf(y / maxf(len, 1.0), 0.0, 1.0)
	return bottom_sway * u * u


## The bottom's sway for a wind of `wind_x` px/s (sideways).
func sway_for(wind_x: float) -> float:
	return clampf(wind_x * sway, -sway_max, sway_max)


## × the width and × the speed at wetness `wet` (0..1).
func wet_width_k(wet: float) -> float:
	return 1.0 + wet_width * clampf(wet, 0.0, 1.0)


func wet_speed_k(wet: float) -> float:
	return 1.0 + wet_speed * clampf(wet, 0.0, 1.0)


## The roar's gain (linear) `dist` px from the fall, for a fall `size_k` × a medium one: 0 past the
## range (which grows with size), rising to size_k × roar_volume beside it.
func roar_gain(dist: float, size_k: float) -> float:
	var reach: float = roar_range * clampf(sqrt(size_k), 0.5, 2.5)
	if dist >= reach or reach <= 0.0:
		return 0.0
	var u: float = 1.0 - maxf(dist, 0.0) / reach
	return u * u * roar_volume * clampf(size_k, 0.2, 2.0)


## Whether the area's light reaches the fall (not when it glows).
func takes_light() -> bool:
	return not glow


## Its settings on a fall material (fx/fall.gdshader).
func apply(m: ShaderMaterial) -> void:
	m.set_shader_parameter(&"foam_color", foam)
	m.set_shader_parameter(&"base_color", base)
	m.set_shader_parameter(&"base_alpha", base_alpha)
	m.set_shader_parameter(&"top_fade", top_fade)
	m.set_shader_parameter(&"speed", speed)
	m.set_shader_parameter(&"accel", accel)
	m.set_shader_parameter(&"foam_layers", foam_layers)
	m.set_shader_parameter(&"foam_cut", foam_cut)
	m.set_shader_parameter(&"foam_width", foam_width)
	m.set_shader_parameter(&"foam_length", foam_length)
	m.set_shader_parameter(&"layer_drift", layer_drift)
	m.set_shader_parameter(&"edge_foam", edge_foam)
	m.set_shader_parameter(&"edge_wobble", edge_wobble)
	m.set_shader_parameter(&"lip_band", lip_band)
	m.set_shader_parameter(&"foam_band", foam_band)
	m.set_shader_parameter(&"under_alpha", under_alpha)
	m.set_shader_parameter(&"light_color", light)
	m.set_shader_parameter(&"under_speed", under_speed)
	m.set_shader_parameter(&"crust", crust)
	m.set_shader_parameter(&"crust_color", crust_color)
	m.set_shader_parameter(&"crust_size", crust_size)
	m.set_shader_parameter(&"outline", outline)
	m.set_shader_parameter(&"ink_color", ink)
	m.set_shader_parameter(&"self_lit", not takes_light())
	m.set_shader_parameter(&"refract", refract)
	m.set_shader_parameter(&"clear", clear)
	m.set_shader_parameter(&"refract_shear", refract_shear)
	m.set_shader_parameter(&"gap_reach", gap_reach)
	m.set_shader_parameter(&"gap_round", gap_round)
	m.set_shader_parameter(&"mist_alpha", mist_alpha)
	for n: String in ["brush_width", "brush_out", "brush_thin", "brush_long", "brush_fill"]:
		m.set_shader_parameter(StringName(n), get(n))
	apply_space(m)
	m.set_shader_parameter(&"star_refract", star_refract)
	m.set_shader_parameter(&"film_on", film != null)
	if film != null:
		film.apply(m)
	m.set_shader_parameter(&"film_strength", film_strength)
	m.set_shader_parameter(&"creep_height", creep_height)
	m.set_shader_parameter(&"creep_fingers", creep_fingers)
	m.set_shader_parameter(&"creep_speed", creep_speed)
	m.set_shader_parameter(&"seam", seam)


## The noise level a brush stroke needs `d` px inside the edge (negative: outside), for strokes
## reaching `width` px in and `out_px` out, `fill` solid at the edge: lowest at the edge, past 1 at
## either end.
static func brush_cut(d: float, width: float, out_px: float, fill: float = 0.5) -> float:
	var b0: float = lerpf(0.85, 0.2, fill)
	if d >= 0.0:
		return lerpf(b0, 1.02, clampf(d / maxf(width, 0.001), 0.0, 1.0))
	return lerpf(b0, 1.02, clampf(-d / maxf(out_px, 0.001), 0.0, 1.0))


## The space look's names (fx/space.gdshaderinc): its stars and halftone.
const SPACE: PackedStringArray = ["stars", "star_layers", "star_density", "star_cool", "star_pink", "star_drift", "dots", "dot_color",
	"dot_size", "dot_angle", "dot_scale", "dot_density", "dot_drift", "dot_flow"]


## Its stars and halftone on any material with fx/space.gdshaderinc (a fall, or water: Water.space_from).
func apply_space(m: ShaderMaterial) -> void:
	for n: String in SPACE:
		m.set_shader_parameter(StringName(n), get(n))


## The halftone dot's radius (share of a cell) where the noise is `n` (0..1), for `amount` (dots)
## and `density` (dot_density).
static func dot_radius(n: float, amount: float, density: float = 0.5) -> float:
	var lo: float = 0.55 - 0.5 * density
	return amount * 0.75 * smoothstep(lo, lo + 0.5, n)


# ---------------- oil (OS2): the creep and the seam (fx/fall.gdshaderinc's twins) ----------------

## The film fades out over this many px above the creep line.
const CREEP_BAND: float = 24.0
## The film is squashed this much along the flow (so it reads stretched down the fall).
const FILM_SQUASH: float = 0.25


## The creep line's height above the bottom (px) at x, time t, for a fall `len` long, at creep
## `height` (share; 0: none), `fingers` and `speed`. Never above height × len: the fingers dip down.
static func creep_line(x: float, t: float, len: float, height: float, fingers: float, speed: float) -> float:
	if height <= 0.0:
		return 0.0
	var n: float = OilFilmDef.vnoise(Vector2(x / 14.0, t * speed)) * 0.6 \
		+ OilFilmDef.vnoise(Vector2(x / 5.0 + 9.1, t * speed * 1.7)) * 0.4
	var breathe: float = 0.5 + 0.5 * sin(t * 0.4)
	return height * len * (1.0 - fingers * n) * (1.0 - 0.08 * breathe)


## How much film shows `above` px over the bottom under a creep line at `line` px: 1 below it,
## fading to 0 over CREEP_BAND above it. No line: 0.
static func film_share(above: float, line: float) -> float:
	if line <= 0.0:
		return 0.0
	return 1.0 - smoothstep(line, line + CREEP_BAND, above)


## The fall's colour `above` px over its bottom blended into the pool's `pool` over the bottom
## `seam_share` × `len` px: the pool's own colour at the very bottom.
static func seamed(fall: Color, pool: Color, above: float, seam_share: float, len: float) -> Color:
	if seam_share <= 0.0:
		return fall
	var s: float = 1.0 - clampf(above / maxf(seam_share * len, 1.0), 0.0, 1.0)
	return fall.lerp(pool, s)
