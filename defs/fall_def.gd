@tool
class_name FallDef
extends Resource
## How a waterfall looks (plans/waterfall.md): flat colour, cel shaded. A Waterfall piece picks one
## (`look`); content/falls/water.tres is water, lava will be another. Nothing in the piece or
## fx/fall.gdshader is water-only: tones, speeds and options all come from here.
## The static functions are the shader's maths (fx/fall.gdshader), kept here so they can be tested.

enum Tone { BASE, LIGHT, DARK, FOAM, CRUST, INK }

@export_group("Tones")
@export var base: Color = Color("#3f8fa6")
@export var light: Color = Color("#9fe0e6")
@export var dark: Color = Color("#24566e")
@export var foam: Color = Color("#eaf8f6")
## Share of streaks drawn light / dark (the rest are base).
@export_range(0, 1, 0.01) var light_share: float = 0.35
@export_range(0, 1, 0.01) var dark_share: float = 0.2

@export_group("Flow")
## How fast it leaves the lip (px/s) and how fast it speeds up as it falls (px/s²).
@export_range(0, 2000, 1, "suffix:px/s") var speed: float = 160.0
@export_range(0, 4000, 1, "suffix:px/s²") var accel: float = 900.0

@export_group("Streaks")
## A streak column's width and a streak's length at the lip (px; it grows as the fall speeds up).
@export_range(1, 60, 0.5, "suffix:px") var streak_width: float = 5.0
@export_range(2, 400, 1, "suffix:px") var streak_length: float = 36.0
## How much of each streak's cell is drawn (the rest is base).
@export_range(0.05, 1, 0.01) var streak_fill: float = 0.5
## How far the sides waver (px).
@export_range(0, 40, 0.5, "suffix:px") var edge_wobble: float = 4.0

@export_group("Lip")
## The lighter curling band at the top (px tall; 0: none), with a thin dark curl under it.
@export_range(0, 80, 0.5, "suffix:px") var lip_band: float = 10.0
@export_range(0, 1, 0.01) var lip_curl: float = 0.3

@export_group("Bottom")
## A ragged foam band where it lands (px; WF2 adds the particles).
@export_range(0, 80, 0.5, "suffix:px") var foam_band: float = 14.0

@export_group("Crust")
## Dark patches drifting down with the flow (lava; 0: none).
@export_range(0, 1, 0.01) var crust: float = 0.0
@export var crust_color: Color = Color("#2a1410")
@export_range(4, 200, 1, "suffix:px") var crust_size: float = 40.0

@export_group("Ink")
## Ink on the sides (px; 0: off).
@export_range(0, 8, 0.25, "suffix:px") var outline: float = 1.5
@export var ink: Color = Color("#0b1016")

@export_group("Options")
## Self-lit: skips the area's light (lava). Water leaves it off and darkens at night.
@export var glow: bool = false
## Bends what's behind it (px; 0: off). Heat haze for lava; water leaves it off.
@export_range(0, 40, 0.5, "suffix:px") var refract: float = 0.0
## How much of what's behind shows through (only with refract on).
@export_range(0, 1, 0.01) var clear: float = 0.0


## The flow's speed (px/s) `y` px below the lip: a falling body, v² = v0² + 2ay.
static func speed_at(y: float, v0: float, a: float) -> float:
	return sqrt(maxf(v0 * v0 + 2.0 * a * maxf(y, 0.0), 0.0))


## How long the flow takes to fall `y` px from the lip (s). The streaks are drawn at
## (travel_time(y) − time), so each one rides the flow and stretches as it speeds up.
static func travel_time(y: float, v0: float, a: float) -> float:
	y = maxf(y, 0.0)
	if a <= 0.0001:
		return y / maxf(v0, 0.0001)
	return (speed_at(y, v0, a) - v0) / a


## Which tone a streak pixel is: `r` is the streak cell's random value (0..1), `inside` whether the
## pixel is in the drawn part of the cell. Light streaks for the top light_share, dark for the bottom
## dark_share, base otherwise (and between streaks).
static func streak_tone(r: float, inside: bool, light_share: float, dark_share: float) -> Tone:
	if not inside:
		return Tone.BASE
	if r >= 1.0 - light_share:
		return Tone.LIGHT
	if r < dark_share:
		return Tone.DARK
	return Tone.BASE


## The tone at a pixel: ink at the sides, the lip band and its curl, foam at the bottom, crust,
## else the streak's. `edge` is px from the nearest side, `y` px below the lip, `bottom` px above
## where it ends (all as the shader works them out, wobble included); `crusty` whether the crust
## noise is past its cut.
func tone_at(edge: float, y: float, bottom: float, r: float, inside: bool, crusty: bool) -> Tone:
	if outline > 0.0 and edge < outline:
		return Tone.INK
	if bottom < foam_band:
		return Tone.FOAM
	if y < lip_band:
		return Tone.LIGHT
	if y < lip_band * (1.0 + lip_curl):
		return Tone.DARK
	if crust > 0.0 and crusty:
		return Tone.CRUST
	return streak_tone(r, inside, light_share, dark_share)


func color_of(t: Tone) -> Color:
	match t:
		Tone.LIGHT:
			return light
		Tone.DARK:
			return dark
		Tone.FOAM:
			return foam
		Tone.CRUST:
			return crust_color
		Tone.INK:
			return ink
	return base


## Whether the area's light reaches the fall (not when it glows).
func takes_light() -> bool:
	return not glow


## Its settings on a fall material (fx/fall.gdshader).
func apply(m: ShaderMaterial) -> void:
	m.set_shader_parameter(&"base_color", base)
	m.set_shader_parameter(&"light_color", light)
	m.set_shader_parameter(&"dark_color", dark)
	m.set_shader_parameter(&"foam_color", foam)
	m.set_shader_parameter(&"light_share", light_share)
	m.set_shader_parameter(&"dark_share", dark_share)
	m.set_shader_parameter(&"speed", speed)
	m.set_shader_parameter(&"accel", accel)
	m.set_shader_parameter(&"streak_width", streak_width)
	m.set_shader_parameter(&"streak_length", streak_length)
	m.set_shader_parameter(&"streak_fill", streak_fill)
	m.set_shader_parameter(&"edge_wobble", edge_wobble)
	m.set_shader_parameter(&"lip_band", lip_band)
	m.set_shader_parameter(&"lip_curl", lip_curl)
	m.set_shader_parameter(&"foam_band", foam_band)
	m.set_shader_parameter(&"crust", crust)
	m.set_shader_parameter(&"crust_color", crust_color)
	m.set_shader_parameter(&"crust_size", crust_size)
	m.set_shader_parameter(&"outline", outline)
	m.set_shader_parameter(&"ink_color", ink)
	m.set_shader_parameter(&"self_lit", not takes_light())
	m.set_shader_parameter(&"refract", refract)
	m.set_shader_parameter(&"clear", clear)
