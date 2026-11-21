@tool
class_name RigAim
extends Resource
## An aim constraint: turns a part toward the player, along the host's heading, or up.

enum Target { PLAYER, HEADING, UP }

@export var part: StringName = &""
@export var target: Target = Target.PLAYER
## How fast it turns toward what it aims at (per second).
@export_range(0, 60, 0.1) var speed: float = 6.0
## Its own turn limits (else the part's own, if it has them).
@export var has_limits: bool = false:
	set(v):
		has_limits = v
		notify_property_list_changed()
@export var limits: Vector2 = Vector2(-1.0, 1.0)
## Turns the aim (radians): a part drawn pointing another way.
@export_range(-6.2832, 6.2832, 0.01) var offset: float = 0.0


func _validate_property(property: Dictionary) -> void:
	if property.name == "limits" and not has_limits:
		property.usage = PROPERTY_USAGE_STORAGE


static func from_dict(d: Dictionary) -> RigAim:
	var a: RigAim = RigAim.new()
	a.part = StringName(d.get("part", ""))
	a.target = { "player": Target.PLAYER, "heading": Target.HEADING, "up": Target.UP }.get(str(d.get("target", "player")), Target.PLAYER)
	a.speed = float(d.get("speed", 6.0))
	var lim: Array = d.get("limits", [])
	if lim.size() == 2:
		a.has_limits = true
		a.limits = Vector2(lim[0], lim[1])
	a.offset = float(d.get("offset", 0.0))
	return a
