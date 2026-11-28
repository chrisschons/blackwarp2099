@tool
class_name WeatherPhase
extends Resource
## One stretch of a weather over time (plans/rain.md RN3): from the previous phase's values (0 before
## the first) to this one's, over `minutes` of real time, eased.

enum Ease { SMOOTH, LINEAR, IN, OUT }

@export var name: String = ""
@export_range(0.05, 120, 0.05, "suffix:min") var minutes: float = 1.0
## The rain at the end of the phase (0–1).
@export_range(0, 1, 0.01) var level: float = 0.3
## The storm's wind at the end (0–1, × the weather's wind_boost and gust_boost). Negative: the same
## as `level`.
@export_range(-1, 1, 0.01) var wind: float = -1.0
## Bigger drops than the level would give (a storm's first fat drops), at the end of the phase.
@export_range(0, 1, 0.01) var size_bias: float = 0.0
## The sky's cloud cover at the end of the phase (0–1; CloudField takes the more of this and its
## own; plans/sky.md SK4). Negative: the same as `level` (clouds come and go with the rain); set it
## higher than the level in the phases around the rain so the clouds arrive first and leave after.
@export_range(-1, 1, 0.01) var cloud_cover: float = -1.0
## × the weather's pulse amount while in this phase.
@export_range(0, 4, 0.05) var pulse: float = 1.0
## SMOOTH: eases in and out. IN: starts slow. OUT: starts fast.
@export var ease: Ease = Ease.SMOOTH


static func make(n: String, mins: float, lvl: float, w: float = -1.0, bias: float = 0.0, p: float = 1.0,
		e: Ease = Ease.SMOOTH) -> WeatherPhase:
	var ph: WeatherPhase = WeatherPhase.new()
	ph.name = n
	ph.minutes = mins
	ph.level = lvl
	ph.wind = w
	ph.size_bias = bias
	ph.pulse = p
	ph.ease = e
	return ph


func wind_level() -> float:
	return level if wind < 0.0 else wind


func cloud_level() -> float:
	return level if cloud_cover < 0.0 else cloud_cover


static func eased(k: float, e: Ease) -> float:
	k = clampf(k, 0.0, 1.0)
	match e:
		Ease.LINEAR:
			return k
		Ease.IN:
			return k * k
		Ease.OUT:
			return 1.0 - (1.0 - k) * (1.0 - k)
	return k * k * (3.0 - 2.0 * k)
