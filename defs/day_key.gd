@tool
class_name DayKey
extends Resource
## One keyframe of the day cycle (DayCycleDef) at `hour`: the area's own atmosphere (its day,
## `atmosphere` empty) or an overlay on top of it (dusk, night) by `weight`.

@export_range(0, 24, 0.25, "suffix:h") var hour: float = 12.0:
	set(v):
		hour = v
		emit_changed()
## The overlay (content/atmospheres/dusk.tres, night.tres). Empty: the area's own atmosphere.
@export var atmosphere: AtmosphereDef:
	set(v):
		atmosphere = v
		emit_changed()
## How much of the overlay at this key (0: the area's own).
@export_range(0, 1, 0.01) var weight: float = 1.0:
	set(v):
		weight = v
		emit_changed()
## The overlay's sun from the other side (dawn: dusk's light mirrored).
@export var mirror_sun: bool = false:
	set(v):
		mirror_sun = v
		emit_changed()


static func make(h: float, a: AtmosphereDef, w: float = 1.0, mirror: bool = false) -> DayKey:
	var k: DayKey = DayKey.new()
	k.hour = h
	k.atmosphere = a
	k.weight = w
	k.mirror_sun = mirror
	return k


## This key's look on `base`: base itself, or base with the overlay on top.
func look_on(base: AtmosphereDef) -> AtmosphereDef:
	if atmosphere == null or weight <= 0.0:
		return base
	return AtmosphereDef.overlay(base, atmosphere, weight, mirror_sun)
