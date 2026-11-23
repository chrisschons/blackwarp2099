@tool
class_name WaveEntry
extends Resource
## One kind of enemy in a wave's mix: how often it's picked (by weight, among the entries active
## at that time), when it's in (seconds into the wave), and optionally how many come out of one
## of its tears.

@export var enemy: EnemyDef:
	set(v):
		enemy = v
		_rename()
## How often it's picked against the others active then: 3 is three times as often as 1.
@export_range(0, 20, 0.1, "or_greater") var weight: float = 1.0:
	set(v):
		weight = v
		_rename()
## In the mix from this many seconds into the wave.
@export_range(0, 3600, 1, "or_greater", "suffix:s") var from: float = 0.0:
	set(v):
		from = v
		_rename()
## Out of the mix from this many seconds in. 0: to the end of the wave.
@export_range(0, 3600, 1, "or_greater", "suffix:s") var until: float = 0.0:
	set(v):
		until = v
		_rename()

@export_group("Per tear")
## On: this kind uses its own count per tear (swarmers in big groups, darters alone). Off: the
## wave's per-tear min and max.
@export var own_per_tear: bool = false:
	set(v):
		own_per_tear = v
		notify_property_list_changed()
@export_range(1, 20, 1) var per_tear_min: int = 1
@export_range(1, 20, 1) var per_tear_max: int = 3


func _validate_property(property: Dictionary) -> void:
	var n: String = property.name
	if (n == "per_tear_min" or n == "per_tear_max") and not own_per_tear:
		property.usage = PROPERTY_USAGE_STORAGE  # kept, but hidden while off


## In the mix at time t (seconds into the wave)?
func active(t: float) -> bool:
	return enemy != null and weight > 0.0 and t >= from and (until <= 0.0 or t < until)


## The enemy's name (its file name if it has none).
func label() -> String:
	return WaveEntry.enemy_label(enemy)


## When it's in, e.g. "0 s–end", "20–45 s".
func window() -> String:
	var a: String = str(roundi(from))
	return "%s s–end" % a if until <= 0.0 else "%s–%d s" % [a, roundi(until)]


static func enemy_label(def: EnemyDef) -> String:
	if def == null:
		return "(no enemy)"
	if def.name != "":
		return def.name
	return def.resource_path.get_file().get_basename()


## So the folded entry in a wave's list says what it is (editor only).
func _rename() -> void:
	if Engine.is_editor_hint():
		resource_name = "%s ×%s, %s" % [label(), str(snappedf(weight, 0.1)).trim_suffix(".0"), window()]
