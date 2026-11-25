@tool
class_name LightBenchDef
extends Resource
## The Workshop Light bench's settings (plans/light.md L0): the line key's thresholds, the three
## times of day, and one point light. Bench only; nothing in the game reads it. L1 copies the
## numbers that work into AtmosphereDef and the presets.

enum LineMode { BLACK, HOLD, BLEED }

@export_group("Line key")
## Luminance: fully line below x, not line above y.
@export var line_lum: Vector2 = AtmosphereDef.LINE_LUM
## Saturation (max − min channel), the same way: lines are colourless, dark fills aren't.
@export var line_sat: Vector2 = AtmosphereDef.LINE_SAT

@export_group("Times of day")
@export var day: LightStep = LightStep.make(Color.WHITE, 1.0, 1.0, 0.0)
@export var dusk: LightStep = LightStep.make(Color("#ffb88a"), 0.85, 0.9, 0.25)
@export var night: LightStep = LightStep.make(Color("#7f8fd6"), 0.45, 0.55, 0.5)

@export_group("Light")
@export var light_on: bool = true
@export var light_color: Color = Color("#ffd9a0")
@export_range(0, 3, 0.05) var strength: float = 0.8
## Picture pixels.
@export_range(10, 3000, 1) var radius: float = 500.0
## The lit band on the picture's own edge facing the light (picture pixels; 0: off).
@export_range(0, 40, 0.5) var rim_width: float = 6.0
## How far to look toward the light for a line; the fill just inside it is lit (0: off).
@export_range(0, 40, 0.5) var line_dist: float = 6.0
@export_range(1, 3, 1) var bands: int = 3
## The share of each band that is halftone fringe into the next (0: hard edges).
@export_range(0, 1, 0.05) var edge: float = 0.25
## Halftone dot size, screen pixels.
@export_range(2, 24, 0.5) var dot_size: float = 6.0
## Lines under this light: black (as drawn), colour-hold (they take the light's colour, darkened
## by `hold`), or bleed (the light spills over them).
@export var line_mode: LineMode = LineMode.BLACK
@export_range(0, 1, 0.05) var hold: float = 0.4


## The light step at `t`: 0 day, 1 dusk, 2 night, blended between.
func step_at(t: float) -> LightStep:
	var u: float = clampf(t, 0.0, 2.0)
	return LightStep.blend(day, dusk, u) if u <= 1.0 else LightStep.blend(dusk, night, u - 1.0)


## Every uniform of fx/light_bench.gdshader except view and light_uv.
func set_on(m: ShaderMaterial, t: float) -> void:
	m.set_shader_parameter(&"line_lum", line_lum)
	m.set_shader_parameter(&"line_sat", line_sat)
	step_at(t).set_on(m)
	m.set_shader_parameter(&"light_on", light_on)
	m.set_shader_parameter(&"light_color", light_color)
	m.set_shader_parameter(&"strength", strength)
	m.set_shader_parameter(&"radius", radius)
	m.set_shader_parameter(&"rim_width", rim_width)
	m.set_shader_parameter(&"line_dist", line_dist)
	m.set_shader_parameter(&"bands", float(bands))
	m.set_shader_parameter(&"edge", edge)
	m.set_shader_parameter(&"dot_size", dot_size)
	m.set_shader_parameter(&"line_mode", int(line_mode))
	m.set_shader_parameter(&"hold", hold)
