@tool
class_name WaveElite
extends Resource
## A one-off arrival in a wave (the heavy dummy, the midboss): comes in at `at` seconds, whatever
## the count. Never recycled.

@export var enemy: EnemyDef:
	set(v):
		enemy = v
		_rename()
## Seconds into the wave (from the end of its start delay).
@export_range(0, 3600, 1, "or_greater", "suffix:s") var at: float = 0.0:
	set(v):
		at = v
		_rename()


## e.g. "bigdummy at 60 s".
func label() -> String:
	return "%s at %d s" % [WaveEntry.enemy_label(enemy), roundi(at)]


## So the folded elite in a wave's list says what it is (editor only).
func _rename() -> void:
	if Engine.is_editor_hint():
		resource_name = label()
