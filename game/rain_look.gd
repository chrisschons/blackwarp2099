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


## Mist puffs per 100 px of upward edge per second: heavy rain only.
static func mist(def: WeatherDef, rain: float) -> float:
	return _def(def).mist_max * smoothstep(0.6, 1.0, rain)


## Drips per 100 px of downward edge per second: they follow how wet things are, not the rain.
static func drip_rate(def: WeatherDef, wet: float) -> float:
	return _def(def).drip_max * clampf(wet, 0.0, 1.0)


## Splashes and drips per second under one cap: drips keep their share, splashes get what's left.
static func surface_rates(splashes: float, drips: float, cap: float) -> Vector2:
	var d: float = minf(maxf(drips, 0.0), cap)
	return Vector2(minf(maxf(splashes, 0.0), cap - d), d)


## The hardest a rain poke on water may ever be (px per step), whatever the weather says.
const POKE_LIMIT: float = 0.5


## Rain pokes on water per 100 px of surface per second.
static func water_poke_rate(def: WeatherDef, rain: float) -> float:
	return _def(def).water_pokes * clampf(rain, 0.0, 1.0)


## How hard one poke is (px per step), never over POKE_LIMIT.
static func water_poke(def: WeatherDef, rain: float) -> float:
	return minf(_def(def).water_poke_max, POKE_LIMIT) * clampf(rain, 0.0, 1.0)


## Small splashes on water per 100 px of surface per second.
static func water_splash_rate(def: WeatherDef, rain: float) -> float:
	return _def(def).water_splashes * clampf(rain, 0.0, 1.0)


## How big one is (the effects' power): bigger drops, bigger splashes.
static func water_splash_power(def: WeatherDef, rain: float, bias: float = 0.0) -> float:
	return 0.06 + 0.16 * size(def, rain, bias)


## The rain's sound: how loud overall (0 dry).
static func loudness(rain: float) -> float:
	if rain <= 0.0:
		return 0.0
	return smoothstep(0.0, 0.08, rain) * clampf(0.35 + 0.65 * rain, 0.0, 1.0)


## Where the three loops (light patter, steady rain, heavy roar) sit on the rain scale.
const LOOP_AT: Vector3 = Vector3(0.12, 0.45, 0.85)


## The three loops' gains at this rain: crossfaded so their powers add up to loudness² (a steady
## loudness across each crossfade).
static func loop_gains(rain: float) -> Vector3:
	var w: Vector3
	if rain <= LOOP_AT.x:
		w = Vector3(1, 0, 0)
	elif rain <= LOOP_AT.y:
		var t: float = (rain - LOOP_AT.x) / (LOOP_AT.y - LOOP_AT.x)
		w = Vector3(1.0 - t, t, 0)
	elif rain <= LOOP_AT.z:
		var t: float = (rain - LOOP_AT.y) / (LOOP_AT.z - LOOP_AT.y)
		w = Vector3(0, 1.0 - t, t)
	else:
		w = Vector3(0, 0, 1)
	var l: float = loudness(rain)
	return Vector3(sqrt(w.x), sqrt(w.y), sqrt(w.z)) * l


## The low-pass on the rain's sound for an area this exposed (Hz): open outdoors, muffled when
## sheltered.
static func muffle_hz(exposure: float) -> float:
	return 20000.0 if exposure >= 0.99 else lerpf(600.0, 6000.0, clampf(exposure, 0.0, 1.0))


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
		"darkness": darkness(d, rain), "blur": blur(d, rain),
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
	var f: float = RainBand.fade(b, float(s.get("rain", 1.0)))
	out.density = minf(1.0, s.density * b.density) * f
	out.thickness = s.thickness * b.thickness
	out.opacity = minf(s.opacity * b.opacity, b.opacity_max) * f
	out.shutter = s.shutter * b.length
	out.length = s.length * b.length
	out.soft = b.soft
	var ink: Color = s.ink
	out.ink = Color(ink.darkened(b.ink_dark), ink.a)
	return out


## How dark the rain makes the light (0–1 of the way to the weather's `storm_light`).
static func darkness(def: WeatherDef, rain: float) -> float:
	return _def(def).darkness_max * smoothstep(0.0, 1.0, clampf(rain, 0.0, 1.0))


## How much the layers behind the play layer blur (px at 720 high): 0 up to `blur_from`.
static func blur(def: WeatherDef, rain: float) -> float:
	var d: WeatherDef = _def(def)
	if rain <= d.blur_from:
		return 0.0
	return d.blur_max * clampf((rain - d.blur_from) / maxf(1.0 - d.blur_from, 0.0001), 0.0, 1.0)


## How bright an atmosphere's light step is: the tint's luminance × the light gradient's (its
## middle) × the brightness. A plain day is 1.
static func daylight(a: AtmosphereDef) -> float:
	var lum: float = a.light_tint.get_luminance() * a.light_brightness
	if a.light_gradient != null:
		lum *= a.light_gradient.sample(0.5).get_luminance()
	return lum


## How much day there is for the rain to darken: 0 at `storm_light` or darker, 1 at full day.
static func day_share(lum: float, storm_light: float) -> float:
	return clampf((lum - storm_light) / maxf(1.0 - storm_light, 0.01), 0.0, 1.0)


const SKY_FIELDS: Array[StringName] = [&"sky_top", &"sky_middle", &"sky_horizon"]


## The area's air with the rain on top: `haze` more background haze (0–1 of full) and a little
## less colour; `darkness` (RainLook.darkness) pulls bright light down toward the weather's
## `storm_light`, greys the tint, deepens the darks, dims the sun and greys the sky. Light already
## at or under `storm_light` (night, caves) keeps its brightness and colour.
static func rained(base: AtmosphereDef, haze: float, darkness: float = 0.0, def: WeatherDef = null) -> AtmosphereDef:
	if haze <= 0.0 and darkness <= 0.0:
		return base
	var out: AtmosphereDef = base.duplicate()
	out.background_strength = mini(100, base.background_strength + roundi(haze * 100.0))
	out.light_saturation = base.light_saturation * (1.0 - 0.6 * haze)
	var dark: float = clampf(darkness, 0.0, 1.0)
	if dark <= 0.0:
		return out
	var d: WeatherDef = _def(def)
	var lum: float = daylight(base)
	var w: float = dark * day_share(lum, d.storm_light)
	if w <= 0.0:
		return out
	out.light_tint = base.light_tint.lerp(base.light_tint * d.storm_tint, w)
	out.light_shadow = lerpf(base.light_shadow, maxf(base.light_shadow, d.storm_shade), w)
	out.shadow_color = base.shadow_color.lerp(d.storm_shadow, w)
	out.sun_strength = base.sun_strength * (1.0 - w)
	for f: StringName in SKY_FIELDS:
		var c: Color = base.get(f)
		var rgb: Color = Color(c.r, c.g, c.b).lerp(d.storm_sky, w) if c.a > 0.0 else d.storm_sky
		out.set(f, Color(rgb, maxf(c.a, w)))
	# The brightness lands the light on its target, counting what the tint already took.
	var target: float = lerpf(lum, d.storm_light, dark)
	var tinted: float = daylight(out)
	if tinted > 0.0001:
		out.light_brightness = base.light_brightness * target / tinted
	return out


## The bench's and the HUD's readout of the settings.
static func describe(s: Dictionary) -> String:
	return "rain %.2f   size %.2f   density %.2f   fall %d px/s   streak %.0f px   thick %.1f px   opacity %.2f   lean %.1f°   splash %.1f   haze +%.2f   dark %.2f   blur %.1f px" % [
		s.rain, s.size, s.density, roundi(s.fall_speed), s.length, s.thickness, s.opacity, rad_to_deg(s.slant),
		s.splash_rate, s.haze, s.get("darkness", 0.0), s.get("blur", 0.0)]
