class_name RainLook
extends RefCounted
## Rain intensity (0–1) → the rain shader's settings (plans/rain.md RN1). Plain static curves of
## the WeatherDef's values, so they're testable and the bench and the game agree.

const DEFAULT: WeatherDef = preload("res://content/weather/steady-rain.tres")


static func _def(def: WeatherDef) -> WeatherDef:
	return def if def != null else DEFAULT


## Drop size: 0 the finest drizzle, 1 the biggest drops; `bias` makes them bigger than the rain
## alone would (a storm's first fat drops).
static func size(def: WeatherDef, rain: float, bias: float = 0.0) -> float:
	if rain <= 0.0:
		return 0.0
	return minf(1.0, pow(minf(rain, 1.0), _def(def).size_curve) + maxf(bias, 0.0))


## The share of the shader's cells holding a drop (0 when dry).
static func density(def: WeatherDef, rain: float) -> float:
	if rain <= 0.0:
		return 0.0
	var d: WeatherDef = _def(def)
	return d.density_max * pow(minf(rain, 1.0), d.density_curve)


static func fall_speed(def: WeatherDef, rain: float, bias: float = 0.0) -> float:
	var d: WeatherDef = _def(def)
	return lerpf(d.fall_speed_min, d.fall_speed_max, size(d, rain, bias))


## A streak is as long as the drop falls in one shutter.
static func length(speed: float, shutter: float) -> float:
	return speed * shutter


static func thickness(def: WeatherDef, rain: float, bias: float = 0.0) -> float:
	var d: WeatherDef = _def(def)
	return lerpf(d.thickness_min, d.thickness_max, size(d, rain, bias))


static func opacity(def: WeatherDef, rain: float, bias: float = 0.0) -> float:
	var d: WeatherDef = _def(def)
	return lerpf(d.opacity_min, d.opacity_max, size(d, rain, bias))


## How much of the wind across the drops take: more for fine drops.
static func drift(def: WeatherDef, rain: float, bias: float = 0.0) -> float:
	var d: WeatherDef = _def(def)
	return lerpf(d.drift_max, d.drift_min, size(d, rain, bias))


## The lean (radians from straight down, positive toward +x): the wind across against the fall.
static func slant(wind_x: float, speed: float, drift_share: float) -> float:
	return atan2(wind_x * drift_share, maxf(speed, 1.0))


## Splashes per 100 px of upward-facing edge per second (RN4).
static func splash_rate(def: WeatherDef, rain: float) -> float:
	return _def(def).splash_max * pow(clampf(rain, 0.0, 1.0), 1.5)


## Haze added to the far layers (RN3).
static func haze_add(def: WeatherDef, rain: float) -> float:
	var r: float = clampf(rain, 0.0, 1.0)
	return _def(def).haze_max * r * r


## Every setting at this intensity with this wind across (px/s).
static func settings(def: WeatherDef, rain: float, wind_x: float, bias: float = 0.0) -> Dictionary:
	var d: WeatherDef = _def(def)
	var speed: float = fall_speed(d, rain, bias)
	var lean: float = slant(wind_x, speed, drift(d, rain, bias))
	return {
		"rain": rain, "size": size(d, rain, bias), "density": density(d, rain), "fall_speed": speed,
		"length": length(speed, d.shutter), "thickness": thickness(d, rain, bias), "opacity": opacity(d, rain, bias),
		"drift": drift(d, rain, bias), "slant": lean, "splash_rate": splash_rate(d, rain), "haze": haze_add(d, rain),
		"ink": d.ink, "edge": d.edge, "edge_width": d.edge_width, "shutter": d.shutter,
	}


## The settings onto a rain shader material (the moving parts, fall and shear, are the caller's).
static func set_on(m: ShaderMaterial, s: Dictionary) -> void:
	m.set_shader_parameter(&"density", s.density)
	m.set_shader_parameter(&"fall_speed", s.fall_speed)
	m.set_shader_parameter(&"shutter", s.shutter)
	m.set_shader_parameter(&"thickness", s.thickness)
	m.set_shader_parameter(&"drift", s.drift)
	m.set_shader_parameter(&"soft", float(s.get("soft", 0.0)))
	m.set_shader_parameter(&"opacity", s.opacity)
	m.set_shader_parameter(&"ink", s.ink)
	m.set_shader_parameter(&"edge", s.edge)
	m.set_shader_parameter(&"edge_width", s.edge_width)


## How strongly the gusts carry sheets (0 below `sheet_from`, `sheet_max` at rain 1).
static func sheet_strength(def: WeatherDef, rain: float) -> float:
	var d: WeatherDef = _def(def)
	if rain <= d.sheet_from:
		return 0.0
	return d.sheet_max * smoothstep(0.0, 1.0, (minf(rain, 1.0) - d.sheet_from) / maxf(1.0 - d.sheet_from, 0.0001))


## The settings for one depth band: its multipliers, its opacity never over its cap.
static func band(s: Dictionary, b: RainBand) -> Dictionary:
	var out: Dictionary = s.duplicate()
	out.density = minf(1.0, s.density * b.density)
	out.thickness = s.thickness * b.thickness
	out.opacity = minf(s.opacity * b.opacity, b.opacity_max)
	out.shutter = s.shutter * b.length
	out.length = s.length * b.length
	out.soft = b.soft
	var ink: Color = s.ink
	out.ink = Color(ink.darkened(b.ink_dark), ink.a)
	return out


## The area's air with the rain's haze on top: `haze` more background haze (0–1 of full) and a
## little less colour; `darkness` (0 for now; clouds later) dims the light.
static func rained(base: AtmosphereDef, haze: float, darkness: float = 0.0) -> AtmosphereDef:
	if haze <= 0.0 and darkness <= 0.0:
		return base
	var out: AtmosphereDef = base.duplicate()
	out.background_strength = mini(100, base.background_strength + roundi(haze * 100.0))
	out.light_saturation = base.light_saturation * (1.0 - 0.6 * haze)
	out.light_brightness = base.light_brightness * (1.0 - 0.5 * clampf(darkness, 0.0, 1.0))
	return out


## The bench's and the HUD's readout of the settings.
static func describe(s: Dictionary) -> String:
	return "rain %.2f   size %.2f   density %.2f   fall %d px/s   streak %.0f px   thick %.1f px   opacity %.2f   lean %.1f°   splash %.1f   haze +%.2f" % [
		s.rain, s.size, s.density, roundi(s.fall_speed), s.length, s.thickness, s.opacity, rad_to_deg(s.slant),
		s.splash_rate, s.haze]
