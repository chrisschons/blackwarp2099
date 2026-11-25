@tool
class_name DayKey
extends Resource
## One keyframe of the day cycle (DayCycleDef): the look (`atmosphere`) at `hour`.

@export_range(0, 24, 0.25, "suffix:h") var hour: float = 12.0:
	set(v):
		hour = v
		emit_changed()
@export var atmosphere: AtmosphereDef:
	set(v):
		atmosphere = v
		emit_changed()


static func make(h: float, a: AtmosphereDef) -> DayKey:
	var k: DayKey = DayKey.new()
	k.hour = h
	k.atmosphere = a
	return k
