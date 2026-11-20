@tool
class_name WaveEntry
extends Resource
## One kind of enemy in a wave's mix: how often it's picked (by weight, among the entries active
## at that time) and when it's in (seconds into the wave; `until` 0 = to the end).

@export var enemy: EnemyDef
@export_range(0, 20, 0.1, "or_greater") var weight: float = 1.0
@export_range(0, 3600, 1, "or_greater", "suffix:s") var from: float = 0.0
## 0: to the end of the wave.
@export_range(0, 3600, 1, "or_greater", "suffix:s") var until: float = 0.0


## In the mix at time t (seconds into the wave)?
func active(t: float) -> bool:
	return enemy != null and weight > 0.0 and t >= from and (until <= 0.0 or t < until)
