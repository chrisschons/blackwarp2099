@tool
class_name EnemyDef
extends Resource
## One kind of enemy. Only the settings for its `brain` show in the inspector.

enum Brain { STILL, HOVER, SWARM }

@export var name: String = ""
@export var color: Color = Color.WHITE

@export_group("Body")
@export_range(0, 1000, 0.5, "or_greater") var hp: float = 1.0
@export_range(1, 200, 0.5, "or_greater", "suffix:px") var radius: float = 10.0
## 0: can't be knocked back.
@export_range(0, 10, 0.05, "or_greater") var mass: float = 1.0
@export_range(0, 20, 0.5) var touch_damage: float = 0.0
## Seconds until it comes back after dying. 0: stays dead.
@export_range(0, 30, 0.1, "suffix:s") var respawn: float = 0.0

@export_group("Drops")
## Ink drops when it dies (experience).
@export_range(0, 50, 1) var ink: int = 0
## Scrap pieces when it dies (currency).
@export_range(0, 50, 1) var scrap: int = 0

@export_group("Brain")
@export var brain: Brain = Brain.STILL:
	set(v):
		brain = v
		notify_property_list_changed()
@export_range(0, 1000, 5, "suffix:px/s") var speed: float = 0.0

@export_subgroup("Hover")
## Figure-eight size (x, y) around home.
@export var hover_size: Vector2 = Vector2.ZERO
## Speed round the path on each axis, in radians per second.
@export var hover_rate: Vector2 = Vector2.ZERO
## How hard it pulls back onto the path.
@export_range(0, 20, 0.1) var hover_pull: float = 0.0

@export_subgroup("Swarm")
## Notices the player within this distance.
@export_range(0, 2000, 10, "suffix:px") var sight: float = 0.0
@export_range(0, 20, 0.1) var seek_push: float = 0.0
@export_range(0, 5000, 50) var jitter: float = 0.0
## Keeps this far from its pack.
@export_range(0, 200, 1, "suffix:px") var apart: float = 0.0
@export_range(0, 2000, 10) var apart_push: float = 0.0
## Top speed, as a multiple of `speed`.
@export_range(0, 3, 0.05) var speed_max: float = 0.0


func _validate_property(property: Dictionary) -> void:
	var hover: Array[String] = ["Hover", "hover_size", "hover_rate", "hover_pull"]
	var swarm: Array[String] = ["Swarm", "sight", "seek_push", "jitter", "apart", "apart_push", "speed_max"]
	if (brain != Brain.HOVER and property.name in hover) or (brain != Brain.SWARM and property.name in swarm):
		_hide(property)
	if brain != Brain.SWARM and property.name == "speed":
		_hide(property)


## Hidden fields still save; hidden group headers aren't properties at all.
func _hide(property: Dictionary) -> void:
	var is_group: bool = property.usage & (PROPERTY_USAGE_GROUP | PROPERTY_USAGE_SUBGROUP) != 0
	property.usage = PROPERTY_USAGE_NONE if is_group else PROPERTY_USAGE_NO_EDITOR
