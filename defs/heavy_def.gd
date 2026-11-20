@tool
class_name HeavyDef
extends Resource
## The beast's heavy: tap for the strike, keep holding to block (every heavy blocks).
## What every heavy shares is here; the strike's shape and its numbers are in `behaviour`.
## Every number at 0 means off.

## The heavies in the order the loadout lists them (the JS order); other files follow by name.
const ORDER: Array[String] = ["punch", "swipe", "longswipe", "ram", "uppercut", "slam"]
const DIR: String = "res://content/heavies"

@export var name: String = ""
@export var color: Color = Color("#ece4d0")
## Its own code (Punch, Swipe, Long swipe, Ram, Uppercut, Shockwave): who the strike reaches, what lasts after it, how it's drawn.
@export var behaviour: HeavyBehaviour

@export_group("Strike")
@export_range(0, 2, 0.01, "suffix:s") var cooldown: float = 0.0
@export_range(0, 50, 0.1, "or_greater") var damage: float = 0.0
@export_range(0, 2000, 10, "or_greater") var knock: float = 0.0
@export_range(0, 20, 0.5) var shake: float = 0.0
@export_range(0, 0.3, 0.005, "suffix:s") var hitstop: float = 0.0
## How strongly its hits set off relics (1 = a normal hit; heavies are close and personal).
@export_range(0, 5, 0.05) var proc: float = 1.0

@export_group("Block")
## Hold this long and the strike becomes a block. 0: no block.
@export_range(0, 2, 0.01, "suffix:s") var block_after: float = 0.0
## Speed while blocking (1 = full speed).
@export_range(0, 1, 0.05) var block_slow: float = 1.0
@export_range(0, 200, 1, "suffix:px") var block_reach: float = 0.0
@export_range(0, 50, 0.1) var block_damage: float = 0.0


## Every heavy's .tres, in ORDER, then the rest by file name.
static func paths() -> Array[String]:
	var found: Array[String] = []
	for f: String in DirAccess.get_files_at(DIR):
		if f.ends_with(".tres") or f.ends_with(".tres.remap"):
			found.append(DIR.path_join(f.trim_suffix(".remap")))
	found.sort()
	var out: Array[String] = []
	for id: String in ORDER:
		var path: String = DIR.path_join(id + ".tres")
		if path in found:
			out.append(path)
	for path: String in found:
		if path not in out:
			out.append(path)
	return out
