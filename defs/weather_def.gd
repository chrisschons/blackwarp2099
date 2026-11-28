@tool
class_name WeatherDef
extends Resource
## A weather (plans/rain.md). RN1: how its rain looks at each intensity `rain` (0 dry, ~0.15
## drizzle, ~0.4 moderate, ~0.7 heavy, 1 the worst it gets). RainLook turns these into the rain
## shader's settings. RN3 adds the weather's shape over time.
##
## Drop size drives most of it: size = rain ^ size_curve (0 the finest drizzle, 1 the biggest
## drops). Fall speed, thickness, opacity and drift go from their fine value to their big value
## with size; density has its own curve.

@export_group("Drops")
## How fast drops grow with `rain` (under 1: they get big early; over 1: they stay fine longer).
@export_range(0.2, 3, 0.05) var size_curve: float = 0.8
## The share of the grid's cells holding a drop at rain 1. density = density_max × rain ^ density_curve.
@export_range(0, 1, 0.01) var density_max: float = 0.8
@export_range(0.2, 3, 0.05) var density_curve: float = 0.7
## Fall speed of the finest and of the biggest drops (real rain: about 2 and 8 m/s).
@export_range(50, 4000, 10, "suffix:px/s") var fall_speed_min: float = 500.0
@export_range(50, 4000, 10, "suffix:px/s") var fall_speed_max: float = 1400.0
## How long the eye "exposes" a drop: streak length = fall speed × shutter (about 1/30 s).
@export_range(0.005, 0.1, 0.001, "suffix:s") var shutter: float = 0.033
## Streak thickness of the finest and the biggest drops.
@export_range(0.2, 8, 0.1, "suffix:px") var thickness_min: float = 0.8
@export_range(0.2, 8, 0.1, "suffix:px") var thickness_max: float = 2.6
@export_range(0, 1, 0.01) var opacity_min: float = 0.35
@export_range(0, 1, 0.01) var opacity_max: float = 0.9
## How much of the wind across a drop takes (1: all of it): the finest drops (max) are pushed
## more than the biggest (min), so drizzle slants more than a downpour in the same wind.
@export_range(0, 2, 0.01) var drift_min: float = 0.5
@export_range(0, 2, 0.01) var drift_max: float = 1.0

@export_group("Over time")
## The phases in order (RN3). After the last one the weather is over.
@export var phases: Array[WeatherPhase] = []
## Even a steady rain gets harder and softer: the rain × (1 ± pulse_amount × slow noise).
@export_range(0, 1, 0.01) var pulse_amount: float = 0.2
## Roughly how long one harder-softer swing takes.
@export_range(0.1, 10, 0.1, "suffix:min") var pulse_minutes: float = 1.5
@export var pulse_seed: float = 3.7

@export_group("Look")
## The streak's ink.
@export var ink: Color = Color(0.09, 0.1, 0.15, 0.9)
## A paper-coloured edge around the ink, so rain reads on dark backgrounds too (alpha 0: none).
@export var edge: Color = Color(0.9, 0.92, 0.97, 0.6)
@export_range(0, 4, 0.1, "suffix:px") var edge_width: float = 0.8

@export_group("Sky")
## How far a full rain pulls the light toward `storm_light` (RainLook.darkness: × smoothstep of
## the rain). 0: the rain never darkens the light.
@export_range(0, 1, 0.01) var darkness_max: float = 0.8
## How bright the light gets under the heaviest rain (the light step's luminance; day is about 1).
## Light already this dark or darker (night, caves) is left as it is, so rain darkens the day only.
@export_range(0, 1, 0.01) var storm_light: float = 0.55
## The storm's colour on the light (multiplied into the tint), the darks it deepens toward, how
## much they deepen, and the grey the sky turns. All weighted by how much day there is to darken.
@export var storm_tint: Color = Color(0.8, 0.86, 0.94)
@export var storm_shadow: Color = Color(0.08, 0.1, 0.16, 1)
@export_range(0, 1, 0.01) var storm_shade: float = 0.35
@export var storm_sky: Color = Color(0.5, 0.55, 0.62)
## The layers behind the play layer (depth < 0) blur by up to this much at rain 1 (px at 720 high),
## from `blur_from` on (RainLook.blur).
@export_range(0, 12, 0.1, "suffix:px") var blur_max: float = 2.5
@export_range(0, 1, 0.01) var blur_from: float = 0.25

@export_group("Sheets")
## Above this `rain`, the gusts carry sheets: density and lean × the gust factor, growing to
## `sheet_max` at rain 1 (RainLook.sheet_strength).
@export_range(0, 1, 0.01) var sheet_from: float = 0.55
@export_range(0, 2, 0.01) var sheet_max: float = 1.0
## A faint wash of the haze colour where a sheet is, so it reads as a wall of water.
@export_range(0, 1, 0.01) var veil: float = 0.25
## The veil as halftone dots instead of a wash.
@export var veil_halftone: bool = false

@export_group("Wind")
## While it rains the wind gets this much stronger (px/s at rain 1) and gustier (gust strength at
## rain 1), through Area.wind(): grass, smoke and water feel the storm too.
@export_range(0, 1000, 1, "suffix:px/s") var wind_boost: float = 120.0
@export_range(0, 1, 0.01) var gust_boost: float = 0.4
## For areas with no wind of their own: the storm's direction and gusts.
@export_range(-180, 180, 1, "suffix:°") var wind_direction: float = 0.0
@export_range(20, 5000, 10, "suffix:px") var gust_scale: float = 600.0
@export_range(0, 2000, 10, "suffix:px/s") var gust_speed: float = 240.0

@export_group("Surfaces")
## Splashes per 100 px of upward-facing edge per second at rain 1 (RN4).
@export_range(0, 50, 0.1) var splash_max: float = 6.0
## A faint mist along the edges in heavy rain: puffs per 100 px per second at rain 1 (none under 0.6).
@export_range(0, 10, 0.05) var mist_max: float = 0.5
## Drips under overhangs per 100 px of downward-facing edge per second when soaked (they follow
## `wet`, so they go on a while after the rain stops).
@export_range(0, 50, 0.1) var drip_max: float = 4.0
## How long rain takes to soak things (wet 0 → 1 in moderate rain), and to dry off after.
@export_range(0.05, 30, 0.05, "suffix:min") var soak_minutes: float = 1.0
@export_range(0.05, 60, 0.05, "suffix:min") var dry_minutes: float = 4.0
## Rain on water: tiny pokes per 100 px of surface per second at rain 1, each this strong (px per
## step; kept tiny so the water roughens without wobbling).
@export_range(0, 200, 1) var water_pokes: float = 30.0
@export_range(0, 1, 0.01) var water_poke_max: float = 0.25
## Small splashes (a few droplets and a ring) on the surface per 100 px per second at rain 1; they
## get bigger with the drops.
@export_range(0, 50, 0.1) var water_splashes: float = 3.0
## Haze added to the far layers at rain 1 (RN3).
@export_range(0, 1, 0.01) var haze_max: float = 0.25


# ---------------- over time (RN3) ----------------

## How long the weather lasts (seconds).
static func length(def: WeatherDef) -> float:
	var total: float = 0.0
	for p: WeatherPhase in def.phases:
		total += p.minutes * 60.0
	return total


## The phase at t seconds in (-1: before or after).
static func phase_index(def: WeatherDef, t: float) -> int:
	if t < 0.0:
		return -1
	var acc: float = 0.0
	for i: int in def.phases.size():
		acc += def.phases[i].minutes * 60.0
		if t < acc:
			return i
	return -1


## When the phase at t ends (seconds; t itself when there's none).
static func phase_end(def: WeatherDef, t: float) -> float:
	var acc: float = 0.0
	for p: WeatherPhase in def.phases:
		acc += p.minutes * 60.0
		if t < acc:
			return acc
	return t


static func phase_name(def: WeatherDef, t: float) -> String:
	var i: int = phase_index(def, t)
	return def.phases[i].name if i >= 0 else ""


## One channel (0 rain level, 1 wind, 2 size bias) at t, eased from phase to phase, 0 before and after.
static func channel(def: WeatherDef, t: float, which: int) -> float:
	if t < 0.0:
		return 0.0
	var acc: float = 0.0
	var prev: float = 0.0
	for p: WeatherPhase in def.phases:
		var dur: float = p.minutes * 60.0
		var v: float = p.level if which == 0 else (p.wind_level() if which == 1 else (p.size_bias if which == 2 else p.cloud_level()))
		if t < acc + dur:
			return lerpf(prev, v, WeatherPhase.eased((t - acc) / maxf(dur, 0.0001), p.ease))
		acc += dur
		prev = v
	return 0.0


## The rain at t seconds into the weather: the phases' level with the slow pulse on top, 0–1.
static func rain_at(def: WeatherDef, t: float) -> float:
	var env: float = channel(def, t, 0)
	if env <= 0.0:
		return 0.0
	var i: int = phase_index(def, t)
	var amt: float = def.pulse_amount * (def.phases[i].pulse if i >= 0 else 1.0)
	var n: float = Rig._noise(t / maxf(def.pulse_minutes * 60.0, 1.0), def.pulse_seed) * 2.0 - 1.0
	return clampf(env * (1.0 + amt * n), 0.0, 1.0)


## The storm's wind at t (0–1; it can lead the rain: a gust front).
static func wind_level_at(def: WeatherDef, t: float) -> float:
	return clampf(channel(def, t, 1), 0.0, 1.0)


## The sky's cloud cover at t (0–1).
static func cloud_cover_at(def: WeatherDef, t: float) -> float:
	return clampf(channel(def, t, 3), 0.0, 1.0)


static func size_bias_at(def: WeatherDef, t: float) -> float:
	return clampf(channel(def, t, 2), 0.0, 1.0)
