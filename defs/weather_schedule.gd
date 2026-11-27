@tool
class_name WeatherSchedule
extends Resource
## When it rains (plans/rain.md RN3): dry spells of `dry_min`–`dry_max` real minutes, then one of
## `weathers` picked by `weights`. WorldWeather follows it.

@export_range(0, 240, 0.5, "suffix:min") var dry_min: float = 12.0
@export_range(0, 240, 0.5, "suffix:min") var dry_max: float = 30.0
@export var weathers: Array[WeatherDef] = []
## One per weather (missing: 1).
@export var weights: PackedFloat32Array = []


## A dry spell's length (seconds) for `roll` in 0–1.
func dry_for(roll: float) -> float:
	return lerpf(dry_min, maxf(dry_min, dry_max), clampf(roll, 0.0, 1.0)) * 60.0


## The weather for `roll` in 0–1, by weight (null when there are none).
func pick(roll: float) -> WeatherDef:
	if weathers.is_empty():
		return null
	var total: float = 0.0
	for i: int in weathers.size():
		total += _weight(i)
	var at: float = clampf(roll, 0.0, 0.9999) * total
	for i: int in weathers.size():
		at -= _weight(i)
		if at < 0.0:
			return weathers[i]
	return weathers[-1]


func _weight(i: int) -> float:
	return maxf(0.0, weights[i]) if i < weights.size() else 1.0
