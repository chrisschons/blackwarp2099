extends Node
## The current run (autoload `Run`): the loadout, the Surge meter, and the ink and scrap picked
## up this run. Cleared when the run ends (death or leaving). What persists lives in `Progress`.

signal changed

## What `take` did with a weapon.
enum Took { ADDED, STACKED, FULL, REFUSED }

## True once a run has begun (its loadout set).
var active: bool = false
## One entry per slot, in pickup order: a copy stacks on its slot (see `copies`), a swap goes to
## the end. At most Tune.primaries_max / specials_max kinds of each.
var primaries: Array[WeaponDef] = []
var specials: Array[WeaponDef] = []
## Weapon key → how many of it are stacked in its slot.
var _copies: Dictionary = {}
var beast: BeastDef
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
	primaries = []
	specials = []
	for w: WeaponDef in start_primaries + start_specials:
		_put(w, 1)
	active = true
	changed.emit()


## Start a run with this slot's weapons if none has begun yet (a scene's slots seed the first run).
func ensure(slot: StringName, defaults: Array[WeaponDef]) -> void:
	if not active:
		active = true
		primaries = []
		specials = []
		_copies = {}
	var list: Array[WeaponDef] = primaries if slot == &"primary" else specials
	if list.is_empty() and not defaults.is_empty():
		for w: WeaponDef in defaults:
			_put(w, 1)
		changed.emit()


# ---------------- slots and stacks ----------------

## The list a weapon goes in.
func slots_for(w: WeaponDef) -> Array[WeaponDef]:
	return primaries if w.slot == WeaponDef.Slot.PRIMARY else specials


static func slots_max(w: WeaponDef) -> int:
	return Tune.primaries_max if w.slot == WeaponDef.Slot.PRIMARY else Tune.specials_max


## How many of `w` are stacked (0: not carried).
func copies(w: WeaponDef) -> int:
	return int(_copies.get(_key(w), 0)) if w != null else 0


## Every summon carried, copies included: the level the specials share.
func summon_level() -> int:
	var n: int = 0
	for w: WeaponDef in specials:
		n += copies(w)
	return n


## What taking `w` would do, without doing it.
func would_take(w: WeaponDef) -> Took:
	if w == null:
		return Took.REFUSED
	if copies(w) > 0:
		return Took.REFUSED if w.legendary else Took.STACKED
	return Took.FULL if slots_for(w).size() >= slots_max(w) else Took.ADDED


## Pick up `n` copies of `w`: they stack if you carry it, else go in a free slot. FULL (nothing
## changes): the slots are taken, so ask which one goes and call `replace`.
func take(w: WeaponDef, n: int = 1) -> Took:
	var took: Took = would_take(w)
	if took == Took.ADDED or took == Took.STACKED:
		_put(w, n)
		changed.emit()
	return took


## Give up `old` (its whole stack) for `n` copies of `w`. Returns how many copies of `old` went
## (0: it wasn't carried, or `w` can't go in its place, so nothing changed).
func replace(old: WeaponDef, w: WeaponDef, n: int = 1) -> int:
	var had: int = copies(old)
	if had == 0 or w == null or old.slot != w.slot or copies(w) > 0:
		return 0
	_drop(old)
	_put(w, n)
	changed.emit()
	return had


## Set how many of `w` are carried (0: gone). A new one needs a free slot. For the P screen.
func set_copies(w: WeaponDef, n: int) -> void:
	if w == null:
		return
	n = mini(n, 1) if w.legendary else n
	if n <= 0:
		_drop(w)
	elif copies(w) > 0:
		_copies[_key(w)] = n
	elif would_take(w) == Took.ADDED:
		_put(w, n)
	changed.emit()


## A stacked primary's fire rate: each copy after the first adds Tune.stack_fire_rate.
func stack_rate(w: WeaponDef) -> float:
	return 1.0 + Tune.stack_fire_rate * maxi(0, copies(w) - 1)


## The loadout as plain data (weapon files and copies), and back (`from_save`).
func to_save() -> Dictionary:
	var out: Dictionary = { "primaries": [], "specials": [], "beast": beast.resource_path if beast != null else "",
		"relics": {}, "surge": surge }
	for w: WeaponDef in primaries:
		out.primaries.append([w.resource_path, copies(w)])
	for w: WeaponDef in specials:
		out.specials.append([w.resource_path, copies(w)])
	for id: StringName in relics:
		out.relics[String(id)] = relics[id]
	return out


## Files that are gone are skipped.
func from_save(d: Dictionary) -> void:
	end()
	for key: String in ["primaries", "specials"]:
		var rows: Variant = d.get(key, [])
		if not rows is Array:
			continue
		for row: Variant in rows:
			if row is Array and row.size() == 2 and ResourceLoader.exists(str(row[0])):
				var w: WeaponDef = load(str(row[0])) as WeaponDef
				if w != null:
					_put(w, maxi(1, int(row[1])))
	# (A save from before the rename has it as "heavy", in content/heavies.)
	var h: String = str(d.get("beast", d.get("heavy", ""))).replace("/heavies/", "/beasts/")
	if h != "" and ResourceLoader.exists(h):
		beast = load(h) as BeastDef
	var r: Variant = d.get("relics", {})
	if r is Dictionary:
		for id: Variant in r:
			if RelicDef.find(StringName(str(id))) != null:
				relics[StringName(str(id))] = int(r[id])
	surge = clampf(float(d.get("surge", 0.0)), 0.0, 1.0)
	active = not primaries.is_empty() or not specials.is_empty()
	changed.emit()


## Two loads of one file are the same weapon; an unsaved one is only itself.
static func _key(w: WeaponDef) -> Variant:
	return w.resource_path if w.resource_path != "" else w


static func _same(a: WeaponDef, b: WeaponDef) -> bool:
	return a == b or (a.resource_path != "" and a.resource_path == b.resource_path)


func _put(w: WeaponDef, n: int) -> void:
	var took: Took = would_take(w)
	if took == Took.STACKED:
		_copies[_key(w)] = copies(w) + n
	elif took == Took.ADDED:
		_copies[_key(w)] = 1 if w.legendary else n
		slots_for(w).append(w)


func _drop(w: WeaponDef) -> void:
	var list: Array[WeaponDef] = slots_for(w)
	list.assign(list.filter(func(x: WeaponDef) -> bool: return not _same(x, w)))
	_copies.erase(_key(w))


## What the stat relics carried add to `key` (fire_rate, damage, bullet_speed, charge_speed,
## move_speed): each copy adds its share; diminishing ones less with each copy.
func stat(key: StringName) -> float:
	return RelicDef.sum_stat(relics, key)


## How many times the player's shots ricochet (the Ricochet relic).
func ricochet() -> int:
	var n: int = 0
	for id: StringName in relics:
		var r: RelicDef = RelicDef.find(id)
		if r != null and relics[id] > 0 and r.action == RelicDef.Action.RICOCHET:
			n = maxi(n, r.ricochet)
	return n


## One more of this relic (found, or taken from a vault).
func add_relic(id: StringName) -> void:
	relics[id] = relics.get(id, 0) + 1
	if not Progress.unlocked_relics.has(String(id)):
		Progress.unlocked_relics.append(String(id))
	Events.relic_found.emit(id)
	changed.emit()


## The run is over: drop the loadout and everything picked up.
func end() -> void:
	active = false
	primaries = []
	specials = []
	_copies = {}
	beast = null
	relics = {}
	surge = 0.0
	surging = false
	ink = 0
	scrap = 0
	changed.emit()
