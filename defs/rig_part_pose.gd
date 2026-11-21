@tool
class_name RigPartPose
extends Resource
## One part in a RigPose: the channels it sets (the rest are left at the part's rest).

@export var part: StringName = &""
@export var set_x: bool = false:
	set(v):
		set_x = v
		notify_property_list_changed()
@export var x: float = 0.0
@export var set_y: bool = false:
	set(v):
		set_y = v
		notify_property_list_changed()
@export var y: float = 0.0
@export var set_rot: bool = false:
	set(v):
		set_rot = v
		notify_property_list_changed()
@export_range(-6.2832, 6.2832, 0.01) var rot: float = 0.0
@export var set_scale: bool = false:
	set(v):
		set_scale = v
		notify_property_list_changed()
@export_range(0, 4, 0.01) var scale: float = 1.0


## A channel's value in this pose, or `base` when it doesn't set it.
func value(channel: String, base: float) -> float:
	match channel:
		"x": return x if set_x else base
		"y": return y if set_y else base
		"rot": return rot if set_rot else base
		_: return scale if set_scale else base


func _validate_property(property: Dictionary) -> void:
	var n: String = property.name
	if n in ["x", "y", "rot", "scale"] and not get("set_" + n):
		property.usage = PROPERTY_USAGE_STORAGE  # hidden until switched on


static func from_dict(id: String, d: Dictionary) -> RigPartPose:
	var p: RigPartPose = RigPartPose.new()
	p.part = StringName(id)
	for k: String in ["x", "y", "rot", "scale"]:
		if d.has(k):
			p.set("set_" + k, true)
			p.set(k, float(d[k]))
	return p
