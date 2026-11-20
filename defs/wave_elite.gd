@tool
class_name WaveElite
extends Resource
## A one-off arrival in a wave (the heavy dummy, the midboss): comes in at `at` seconds, whatever
## the count.

@export var enemy: EnemyDef
@export_range(0, 3600, 1, "or_greater", "suffix:s") var at: float = 0.0
