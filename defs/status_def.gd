@tool
class_name StatusDef
extends Resource
## A status an enemy can carry (port of content/statuses/*.json and effects/status.js). Every
## number at 0 means off. Files live in content/statuses/<id>.tres; `StatusDef.find(id)` loads one.

const DIR: String = "res://content/statuses"
static var _cache: Dictionary = {}

@export var name: String = ""
## Its marker and tint colour.
@export var color: Color = Color.WHITE
@export_range(0, 30, 0.1, "suffix:s") var time: float = 3.0
## Applying it again adds a stack, up to this (1: it just refreshes the time).
@export_range(1, 20, 1) var max_stacks: int = 1

@export_group("Damage over time")
## Damage per second per stack, landing four times a second.
@export_range(0, 20, 0.05) var dps: float = 0.0
## ×this while the enemy moves faster than `moving_above` (bleed). 1: no change.
@export_range(1, 10, 0.1) var moving_multiplier: float = 1.0
@export_range(0, 500, 5, "suffix:px/s") var moving_above: float = 40.0
## Catches on other enemies this close (burn). 0: doesn't spread.
@export_range(0, 300, 1, "suffix:px") var spread_within: float = 0.0

@export_group("Effects")
## Frozen solid (doesn't move or act); can't be refrozen for `freeze_guard` after it thaws.
@export var freezes: bool = false
@export_range(0, 10, 0.1, "suffix:s") var freeze_guard: float = 0.0
## Takes this much more damage (weak). 1: normal.
@export_range(1, 5, 0.05) var takes: float = 1.0
## Everything about it runs at this fraction of its speed (ink). 1: normal.
@export_range(0, 1, 0.05) var slow: float = 1.0
## Leaves an ink blob this big (plus its radius) when it dies with this on, for `leaves_life`. 0: none.
@export_range(0, 300, 1, "suffix:px") var leaves_reach: float = 0.0
@export_range(0, 30, 0.1, "suffix:s") var leaves_life: float = 0.0
## Hits on it arc on to one enemy within this, for `arc_share` of the damage (shock). 0: none.
@export_range(0, 1000, 5, "suffix:px") var arc_reach: float = 0.0
@export_range(0, 1, 0.05) var arc_share: float = 0.0
@export_range(0, 2, 0.05, "suffix:s") var arc_cooldown: float = 0.25
## Stops chasing and can't hurt the player (confuse).
@export var confuses: bool = false

@export_group("Look")
## Tints the enemy toward `color` by this much. 0: no tint.
@export_range(0, 1, 0.05) var tint: float = 0.0
## Flickering flames on it (burn), in `color` with tips of `flame_tip`.
@export var flames: bool = false
@export var flame_tip: Color = Color("#ffcf6a")


## Damage one quarter-second tick does with this many stacks on an enemy moving this fast.
func tick_damage(stacks: int, speed: float) -> float:
	return dps * stacks * 0.25 * (moving_multiplier if speed > moving_above else 1.0)


## The status with this id (its file name), or null.
static func find(id: StringName) -> StatusDef:
	if not _cache.has(id):
		var path: String = DIR.path_join("%s.tres" % id)
		_cache[id] = load(path) if ResourceLoader.exists(path) else null
	return _cache[id]
