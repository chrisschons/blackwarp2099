extends Node
## The current run (autoload `Run`): the loadout, the Surge meter, and the ink and scrap picked
## up this run. Cleared when the run ends (death or leaving). What persists lives in `Progress`.

signal changed

## True once a run has begun (its loadout set).
var active: bool = false
var primaries: Array[WeaponDef] = []
var specials: Array[WeaponDef] = []
## The heavy's id (the heavy itself comes in T1.3).
var heavy: StringName = &"punch"
## Relic id → how many carried. (RelicDef comes in T2; then the keys become RelicDefs.)
var relics: Dictionary = {}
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


## The run is over: drop the loadout and everything picked up.
func end() -> void:
	active = false
	primaries = []
	specials = []
	heavy = &"punch"
	relics = {}
	surge = 0.0
	ink = 0
	scrap = 0
	changed.emit()
