class_name BenchStats
extends RefCounted
## One lane's numbers on the Workshop bench (Live): damage, DPS over a recent window and since
## the start, kills, shots, relic procs, and time to kill the dummy row (a round runs from the
## row appearing to its last dummy dying). Times are Live's own clock, in seconds.

## DPS "now" is the damage over this many seconds.
const WINDOW: float = 3.0

var started: float = 0.0
var damage: float = 0.0
var kills: int = 0
var shots: int = 0
var procs: Dictionary = {}  ## relic id → hits it made
var rounds: Array[float] = []  ## each finished round's time to kill
var _hits: Array[Vector2] = []  ## (t, damage) within the window
var _round_at: float = -1.0


func _init(t: float = 0.0) -> void:
	started = t


func hit(t: float, dmg: float, relic: StringName = &"") -> void:
	damage += dmg
	_hits.append(Vector2(t, dmg))
	if relic != &"":
		procs[relic] = procs.get(relic, 0) + 1


func start_round(t: float) -> void:
	_round_at = t


func end_round(t: float) -> void:
	if _round_at >= 0.0:
		rounds.append(t - _round_at)
	_round_at = -1.0


func in_round() -> bool:
	return _round_at >= 0.0


## Damage per second over the last WINDOW seconds (or since the start, if that's shorter).
func dps_now(t: float) -> float:
	while not _hits.is_empty() and _hits[0].x < t - WINDOW:
		_hits.pop_front()
	var sum: float = 0.0
	for h: Vector2 in _hits:
		sum += h.y
	return sum / clampf(t - started, 0.001, WINDOW)


func dps_all(t: float) -> float:
	return damage / maxf(t - started, 0.001)


## The average time to kill the row (0 before the first round ends).
func ttk_avg() -> float:
	if rounds.is_empty():
		return 0.0
	var s: float = 0.0
	for r: float in rounds:
		s += r
	return s / rounds.size()


## What Live sends the tab.
func summary(t: float) -> Dictionary:
	return { "dps": dps_now(t), "dps_all": dps_all(t), "damage": damage, "kills": kills, "shots": shots,
		"ttk": rounds[-1] if not rounds.is_empty() else 0.0, "ttk_avg": ttk_avg(), "rounds": rounds.size(),
		"procs": procs.duplicate(), "time": t - started }
