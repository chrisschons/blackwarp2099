class_name DungeonFill
extends RefCounted
## What goes in a dungeon's rooms (plans/dungeons.md DG4): which enemies, which relics a vault
## offers, which weapon drops. Only rules: no nodes. Each draws from its own stream of the run's
## seed, so changing one never changes the others or the layout.


## The enemies for this room, in order: lots of one style bought with its budget, which grows with
## the doors between it and the entry. Empty for rooms without a budget.
static func foes(def: DungeonDef, layout: DungeonLayout, room: int) -> Array[DungeonFoe]:
	var out: Array[DungeonFoe] = []
	var left: int = budget(def, layout, room)
	if left <= 0 or def.foes.is_empty():
		return out
	var rng: RandomNumberGenerator = DungeonLayout.stream(layout.run_seed, "enemies:%d" % room)
	var style: DungeonFoe.Style = def.foes[rng.randi_range(0, def.foes.size() - 1)].style
	while true:
		var can: Array[DungeonFoe] = def.foes.filter(func(f: DungeonFoe) -> bool: return f.style == style and f.cost <= left)
		if can.is_empty():
			return out
		var f: DungeonFoe = can[rng.randi_range(0, can.size() - 1)]
		left -= f.cost
		out.append(f)
	return out


static func budget(def: DungeonDef, layout: DungeonLayout, room: int) -> int:
	var steps: int = layout.steps_from(0)[room]
	return roundi(layout.rooms[room].def.budget * (1.0 + def.budget_growth * maxi(0, steps - 1)))


## The two relics this vault offers; never the same one twice in a run.
static func offers(layout: DungeonLayout, room: int, ids: Array[StringName]) -> Array[StringName]:
	var pool: Array = ids.duplicate()
	DungeonLayout.shuffle(pool, DungeonLayout.stream(layout.run_seed, "rewards"))
	var nth: int = 0
	for i: int in room:
		if layout.rooms[i].def.kind == DungeonRoomDef.Kind.VAULT:
			nth += 1
	var out: Array[StringName] = []
	for i: int in 2:
		if nth * 2 + i < pool.size():
			out.append(pool[nth * 2 + i])
	return out


## The weapons that could drop now: not a legendary, not one you have, and only for a slot with room.
static func findable(all: Array[WeaponDef], primaries: Array[WeaponDef], specials: Array[WeaponDef], most: int) -> Array[WeaponDef]:
	return all.filter(func(w: WeaponDef) -> bool:
		var have: Array[WeaponDef] = primaries if w.slot == WeaponDef.Slot.PRIMARY else specials
		return not w.legendary and have.size() < most and not have.has(w))


## One of them, the slot first (there are far more specials than primaries). Null: nothing to find.
static func pick_weapon(can: Array[WeaponDef], rng: RandomNumberGenerator) -> WeaponDef:
	if can.is_empty():
		return null
	var slot: WeaponDef.Slot = WeaponDef.Slot.PRIMARY if rng.randf() < 0.5 else WeaponDef.Slot.SPECIAL
	var of_slot: Array[WeaponDef] = can.filter(func(w: WeaponDef) -> bool: return w.slot == slot)
	var from: Array[WeaponDef] = of_slot if not of_slot.is_empty() else can
	return from[rng.randi_range(0, from.size() - 1)]
