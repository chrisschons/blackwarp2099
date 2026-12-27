class_name SuperRecipe
extends RefCounted
## Which super your summons make (plans/super-attacks.md). Copies count, not slots:
## - `base`: the type held most, the attack itself (on a tie, the one picked up first);
## - `size`: 1 from one copy of it, 2 from two, 3 from four;
## - `layers`: every other type held, each adding its effect;
## - `level`: every copy held, more damage each.
## Bombs and drills are built so far (BUILT, SIZE_BUILT): other types count toward the level but
## make nothing of their own yet. With neither held it's the default, the crystal barrage, which grows
## with the level.

const BUILT: Array[WeaponDef.Family] = [WeaponDef.Family.BOMB, WeaponDef.Family.DRILL]
const SIZE_BUILT: int = 2
## The super when nothing held makes its own.
const DEFAULT: WeaponDef.Family = WeaponDef.Family.SHARD
const NAMES: Dictionary = {
	WeaponDef.Family.BOMB: ["Bombing run", "Carpet bombing"],
	WeaponDef.Family.DRILL: ["Giant drill", "Twin drills"],
	DEFAULT: ["Crystal barrage"],
}
const LAYER_NAMES: Dictionary = {
	WeaponDef.Family.BOMB: "bombs",
	WeaponDef.Family.DRILL: "drills",
}

var base: WeaponDef.Family = DEFAULT
var size: int = 1
var layers: Array[WeaponDef.Family] = []
var level: int = 0
## Family → its weapons held, one entry per copy, taking turns (A, B, A for two of A and one of B).
var kinds: Dictionary = {}


## The super these specials make: one entry per slot in the order picked up, and how many copies
## of each.
static func of(specials: Array[WeaponDef], copies: Array[int]) -> SuperRecipe:
	var r: SuperRecipe = SuperRecipe.new()
	var held_as: Dictionary = {}  # family → [[weapon, copies]], in the order picked up
	for i: int in specials.size():
		var w: WeaponDef = specials[i]
		var n: int = copies[i] if i < copies.size() else 1
		if w == null or n <= 0:
			continue
		r.level += n
		if BUILT.has(w.family):
			(held_as.get_or_add(w.family, []) as Array).append([w, n])
	if held_as.is_empty():
		return r
	var most: int = 0
	for f: WeaponDef.Family in held_as:
		r.kinds[f] = _take_turns(held_as[f])
		if (r.kinds[f] as Array).size() > most:  # (a tie keeps the earlier one)
			most = (r.kinds[f] as Array).size()
			r.base = f
	r.size = mini(size_for(most), SIZE_BUILT)
	for f: WeaponDef.Family in held_as:
		if f != r.base:
			r.layers.append(f)
	return r


## The super the run's summons make now.
static func held() -> SuperRecipe:
	var copies: Array[int] = []
	for w: WeaponDef in Run.specials:
		copies.append(Run.copies(w))
	return of(Run.specials, copies)


static func size_for(copies: int) -> int:
	return 3 if copies >= 4 else (2 if copies >= 2 else 1)


func has_layer(f: WeaponDef.Family) -> bool:
	return layers.has(f)


## Its damage, × the usual numbers.
func power() -> float:
	return Tune.super_damage * (1.0 + Tune.super_damage_per_level * maxi(0, level - 1))


## "Carpet bombing + drills".
func title() -> String:
	var out: String = NAMES[base][size - 1]
	for f: WeaponDef.Family in layers:
		out += " + " + LAYER_NAMES[f]
	return out


static func _take_turns(held_list: Array) -> Array[WeaponDef]:
	var out: Array[WeaponDef] = []
	var most: int = 0
	for pair: Array in held_list:
		most = maxi(most, pair[1])
	for turn: int in most:
		for pair: Array in held_list:
			if turn < pair[1]:
				out.append(pair[0])
	return out
