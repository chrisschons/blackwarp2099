@tool
class_name RainResponse
extends Resource
## How a looping effect changes in the rain (first for the smoke column): put one on an
## AmbientEffect's `rain_response`. The emitter eases its own `rain` toward the area's rain
## (Area.rain_now) over `ease_seconds` and rewrites a private copy of its effect from the original
## (apply). At rain 0 the effect is exactly the original. One resource can serve every smoke emitter
## (content/effects/smoke-rain.tres).
##
## Each curve maps rain (0–1, x) to how far toward its rainy value a setting goes (0–1, y). Empty:
## straight (the steam's: an ease in from `steam_from`).

@export_range(0.1, 20, 0.1, "suffix:s") var ease_seconds: float = 4.0

@export_group("Height")
## The column's reach (rise speed × life) at rain 1, as a share of its dry reach. It never goes
## below this: the column stays a landmark.
@export_range(0.05, 1, 0.01) var height_min: float = 0.4
@export var height_curve: Curve

@export_group("Life")
## Puffs' life at rain 1, as a share: the top of the plume fades sooner, the base stays dense (the
## rate doesn't change). The rise speed makes up the rest of the height (height ÷ life).
@export_range(0.05, 1, 0.01) var life_min: float = 0.6
@export var life_curve: Curve

@export_group("Spread")
## The emitter's arc and radius at rain 1 (× the dry ones), and its wind and flow drift: the plume
## flattens and hugs the ground.
@export_range(1, 5, 0.05) var spread_max: float = 1.8
@export_range(1, 5, 0.05) var wind_max: float = 1.35
@export var spread_curve: Curve

@export_group("Steam")
## Above `steam_from` the smoke's colours blend toward `steam_color` (pale grey-white), up to
## `steam_max` at the base and `steam_top` × that at the top of each puff's life.
@export_range(0, 1, 0.01) var steam_from: float = 0.5
@export var steam_color: Color = Color(0.9, 0.91, 0.93, 1)
@export_range(0, 1, 0.01) var steam_max: float = 0.85
@export_range(0, 1, 0.01) var steam_top: float = 0.3
@export var steam_curve: Curve


## A curve's value at rain (straight when there's no curve).
static func along(c: Curve, rain: float) -> float:
	var r: float = clampf(rain, 0.0, 1.0)
	return clampf(c.sample(r), 0.0, 1.0) if c != null else r


## The column's reach now (1 dry, never under height_min).
func height(rain: float) -> float:
	return maxf(height_min, lerpf(1.0, height_min, along(height_curve, rain)))


func life(rain: float) -> float:
	return lerpf(1.0, life_min, along(life_curve, rain))


## × the rise speed (and lift): what the height needs with the shorter life.
func rise(rain: float) -> float:
	return height(rain) / maxf(life(rain), 0.01)


func spread(rain: float) -> float:
	return lerpf(1.0, spread_max, along(spread_curve, rain))


func wind(rain: float) -> float:
	return lerpf(1.0, wind_max, along(spread_curve, rain))


## How much steam (0 at or under steam_from).
func steam(rain: float) -> float:
	if rain <= steam_from:
		return 0.0
	var k: float = (minf(rain, 1.0) - steam_from) / maxf(1.0 - steam_from, 0.0001)
	return steam_max * (clampf(steam_curve.sample(k), 0.0, 1.0) if steam_curve != null else smoothstep(0.0, 1.0, k))


## `rain` eased toward `target` over `seconds` (exponential: most of the way in that time).
static func eased(rain: float, target: float, delta: float, seconds: float) -> float:
	return lerpf(rain, target, 1.0 - exp(-3.0 * delta / maxf(seconds, 0.01)))


## The original's emitter layers, changed for `rain`, written into `live` (a deep copy of it with
## the same layers in the same order). At rain 0 the copy matches the original.
func apply(original: EffectDef, live: EffectDef, rain: float) -> void:
	var h: float = rise(rain)
	var l: float = life(rain)
	var s: float = spread(rain)
	var w: float = wind(rain)
	var st: float = steam(rain)
	for i: int in mini(original.layers.size(), live.layers.size()):
		var a: EffectLayer = original.layers[i]
		var b: EffectLayer = live.layers[i]
		if a.kind != EffectLayer.Kind.EMITTER:
			continue
		b.speed = a.speed * h
		b.speed_plus = a.speed_plus * h
		b.gravity = a.gravity * h
		b.life = a.life * l
		b.life_plus = a.life_plus * l
		b.arc = minf(a.arc * s, TAU)
		b.from_radius = a.from_radius * s
		b.wind = a.wind * w
		b.flow_strength = a.flow_strength * w
		if a.colors != null and b.colors != null:
			steamed(a.colors, b.colors, st, steam_color, steam_top)


## `to`'s colours: `from`'s blended toward `color` by `amount` at the base (offset 0), `top` ×
## that at the end of life.
static func steamed(from: Gradient, to: Gradient, amount: float, color: Color, top: float) -> void:
	var cs: PackedColorArray = from.colors.duplicate()
	for i: int in cs.size():
		var k: float = amount * lerpf(1.0, top, from.offsets[i])
		cs[i] = Color(cs[i].lerp(color, k), cs[i].a)
	to.offsets = from.offsets
	to.colors = cs
