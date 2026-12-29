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

@export_group("Combo")
## What a combo does, in a line (shown where you find it).
@export var caption: String = ""
## The combo moves that can follow this strike, in the order they land. Each is a heavy of its own
## (content/combos) and only joins in once it's been found (Progress.unlocked_combos).
@export var chain: Array[HeavyDef] = []
## This many of its own strikes come first.
@export_range(1, 5) var chain_after: int = 2
## How long after a strike is ready again the next press still carries the combo on.
@export_range(0, 2, 0.01, "suffix:s") var chain_window: float = 0.4

@export_group("Block")
## Hold this long and the strike becomes a block. 0: no block.
@export_range(0, 2, 0.01, "suffix:s") var block_after: float = 0.0
## Speed while blocking (1 = full speed).
@export_range(0, 1, 0.05) var block_slow: float = 1.0
@export_range(0, 200, 1, "suffix:px") var block_reach: float = 0.0
@export_range(0, 50, 0.1) var block_damage: float = 0.0


## Its file name: how a found combo is remembered.
func id() -> String:
	return resource_path.get_file().get_basename()


## The strikes in order, with the combo moves in `found`: its own first, then those, whatever order
## they were found in. Nothing found: just its own.
func moves(found: Array[String]) -> Array[HeavyDef]:
	var out: Array[HeavyDef] = []
	for i: int in chain_after:
		out.append(self)
	for m: HeavyDef in chain:
		if m.id() in found:
			out.append(m)
	return out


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
