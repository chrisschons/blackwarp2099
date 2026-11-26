class_name RainLook
extends RefCounted
## Rain intensity (0–1) → the rain shader's settings (plans/rain.md RN1). Plain static curves of
## the WeatherDef's values, so they're testable and the bench and the game agree.

const DEFAULT: WeatherDef = preload("res://content/weather/steady-rain.tres")


static func _def(def: WeatherDef) -> WeatherDef:
	return def if def != null else DEFAULT


## Drop size: 0 the finest drizzle, 1 the biggest drops.
static func size(def: WeatherDef, rain: float) -> float:
	if rain <= 0.0:
		return 0.0
	return pow(minf(rain, 1.0), _def(def).size_curve)


## The share of the shader's cells holding a drop (0 when dry).
static func density(def: WeatherDef, rain: float) -> float:
	if rain <= 0.0:
		return 0.0
	var d: WeatherDef = _def(def)
	return d.density_max * pow(minf(rain, 1.0), d.density_curve)


static func fall_speed(def: WeatherDef, rain: float) -> float:
	var d: WeatherDef = _def(def)
	return lerpf(d.fall_speed_min, d.fall_speed_max, size(d, rain))


## A streak is as long as the drop falls in one shutter.
static func length(speed: float, shutter: float) -> float:
	return speed * shutter


static func thickness(def: WeatherDef, rain: float) -> float:
	var d: WeatherDef = _def(def)
	return lerpf(d.thickness_min, d.thickness_max, size(d, rain))


static func opacity(def: WeatherDef, rain: float) -> float:
	var d: WeatherDef = _def(def)
	return lerpf(d.opacity_min, d.opacity_max, size(d, rain))


## How much of the wind across the drops take: more for fine drops.
static func drift(def: WeatherDef, rain: float) -> float:
	var d: WeatherDef = _def(def)
	return lerpf(d.drift_max, d.drift_min, size(d, rain))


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
static func settings(def: WeatherDef, rain: float, wind_x: float) -> Dictionary:
	var d: WeatherDef = _def(def)
	var speed: float = fall_speed(d, rain)
	var lean: float = slant(wind_x, speed, drift(d, rain))
	return {
		"rain": rain, "size": size(d, rain), "density": density(d, rain), "fall_speed": speed,
		"length": length(speed, d.shutter), "thickness": thickness(d, rain), "opacity": opacity(d, rain),
		"drift": drift(d, rain), "slant": lean, "splash_rate": splash_rate(d, rain), "haze": haze_add(d, rain),
		"ink": d.ink, "edge": d.edge, "edge_width": d.edge_width, "shutter": d.shutter,
	}


## The settings onto a rain shader material (the moving parts, fall and shear, are the caller's).
static func set_on(m: ShaderMaterial, s: Dictionary) -> void:
	m.set_shader_parameter(&"density", s.density)
	m.set_shader_parameter(&"fall_speed", s.fall_speed)
	m.set_shader_parameter(&"shutter", s.shutter)
	m.set_shader_parameter(&"thickness", s.thickness)
	m.set_shader_parameter(&"slant", tan(s.slant))
	m.set_shader_parameter(&"opacity", s.opacity)
	m.set_shader_parameter(&"ink", s.ink)
	m.set_shader_parameter(&"edge", s.edge)
	m.set_shader_parameter(&"edge_width", s.edge_width)


## The bench's and the HUD's readout of the settings.
static func describe(s: Dictionary) -> String:
	return "rain %.2f   size %.2f   density %.2f   fall %d px/s   streak %.0f px   thick %.1f px   opacity %.2f   lean %.1f°   splash %.1f   haze +%.2f" % [
		s.rain, s.size, s.density, roundi(s.fall_speed), s.length, s.thickness, s.opacity, rad_to_deg(s.slant),
		s.splash_rate, s.haze]
