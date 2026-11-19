extends Node
## The current run (autoload `Run`): the loadout, the Surge meter, and the ink and scrap picked
## up this run. Cleared when the run ends (death or leaving). What persists lives in `Progress`.

signal changed

## True once a run has begun (its loadout set).
var active: bool = false
var primaries: Array[WeaponDef] = []
var specials: Array[WeaponDef] = []
var heavy: HeavyDef
## Relic id (its file name) → how many carried.
var relics: Dictionary = {}
## True during Surge (T2.5): relic-made hits can set off relics then.
var surging: bool = false
## Surge meter, 0 to 1 (T2).
var surge: float = 0.0
var ink: int = 0
var scrap: int = 0


## Start a run with this loadout.
func begin(start_primaries: Array[WeaponDef], start_specials: Array[WeaponDef]) -> void:
	end()
	primaries = start_primaries.duplicate()
	specials = start_specials.duplicate()
	active = true
	changed.emit()


## Start a run with this slot's weapons if none has begun yet (a scene's slots seed the first run).
func ensure(slot: StringName, defaults: Array[WeaponDef]) -> void:
	if not active:
		active = true
		primaries = []
		specials = []
	var list: Array[WeaponDef] = primaries if slot == &"primary" else specials
	if list.is_empty() and not defaults.is_empty():
		list.append_array(defaults)
		changed.emit()


## What the stat relics carried add to `key` (fire_rate, damage, bullet_speed, charge_speed,
## move_speed): each copy adds its share; diminishing ones less with each copy.
func stat(key: StringName) -> float:
	var out: float = 0.0
	for id: StringName in relics:
		var r: RelicDef = RelicDef.find(id)
		if r != null and relics[id] > 0:
			out += float(r.get(key)) * RelicDef.copies(relics[id], r.stack_mode)
	return out


## How many times the player's shots ricochet (the Ricochet relic).
func ricochet() -> int:
	var n: int = 0
	for id: StringName in relics:
		var r: RelicDef = RelicDef.find(id)
		if r != null and relics[id] > 0 and r.action == RelicDef.Action.RICOCHET:
			n = maxi(n, r.ricochet)
	return n


## The run is over: drop the loadout and everything picked up.
func end() -> void:
	active = false
	primaries = []
	specials = []
	heavy = null
	relics = {}
	surge = 0.0
	surging = false
	ink = 0
	scrap = 0
	changed.emit()
