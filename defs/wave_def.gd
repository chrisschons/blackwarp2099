@tool
class_name WaveDef
extends Resource
## A wave: enemies coming out of Warp tears in growing numbers (played by WaveSpawner). Files in
## content/waves/. Times are seconds into the wave, counted from the end of `quiet`.

## Seconds the wave runs (then `finished`). 0: endless.
@export_range(0, 3600, 1, "or_greater", "suffix:s") var length: float = 0.0
## Seconds of nothing before it starts.
@export_range(0, 30, 0.1, "suffix:s") var quiet: float = 2.0

@export_group("Count")
## How many should be alive: x 0–1 is 0–`ramp_time`, y 0–1 is 0–`alive_max`. After `ramp_time`
## it holds the curve's end. None: a straight ramp.
@export var alive: Curve
@export_range(0, 600, 1, "or_greater", "suffix:s") var ramp_time: float = 120.0
@export_range(0, 200, 1, "or_greater") var alive_max: int = 20
## Seconds between tears while below the target.
@export_range(0, 10, 0.05, "suffix:s") var gap_min: float = 0.5
@export_range(0, 10, 0.05, "suffix:s") var gap_max: float = 1.2
## How many come out of one tear.
@export_range(1, 20, 1) var group_min: int = 1
@export_range(1, 20, 1) var group_max: int = 3

@export_group("Enemies")
@export var mix: Array[WaveEntry] = []
@export var elites: Array[WaveElite] = []


## How many should be alive at time t.
func target(t: float) -> int:
	return target_at(t, alive, ramp_time, alive_max)


## The pick at time t for a roll in [0, 1). Null if nothing is in the mix then.
func pick(t: float, roll: float) -> EnemyDef:
	return pick_from(mix, t, roll)


## The count at time t: the curve (or a straight ramp) over ramp_time, holding its end after.
static func target_at(t: float, curve: Curve, ramp: float, most: int) -> int:
	var x: float = 1.0 if ramp <= 0.0 else clampf(t / ramp, 0.0, 1.0)
	var y: float = curve.sample(x) if curve != null else x
	return maxi(0, roundi(y * most))


## Weighted pick among the entries active at t. roll in [0, 1).
static func pick_from(entries: Array[WaveEntry], t: float, roll: float) -> EnemyDef:
	var total: float = 0.0
	for e: WaveEntry in entries:
		if e != null and e.active(t):
			total += e.weight
	if total <= 0.0:
		return null
	var at: float = roll * total
	var last: WaveEntry = null
	for e: WaveEntry in entries:
		if e == null or not e.active(t):
			continue
		last = e
		at -= e.weight
		if at < 0.0:
			return e.enemy
	return last.enemy
