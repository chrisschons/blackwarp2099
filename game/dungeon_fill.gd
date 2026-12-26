class_name DungeonFill
extends RefCounted
## What goes in a dungeon's rooms (plans/dungeons.md DG4): which enemies, which relics a vault
## offers, which weapon drops. Only rules: no nodes. Each draws from its own stream of the run's
## seed, so changing one never changes the others or the layout.


## The enemies waiting in this room, in order: lots of one style bought with its budget. `visit` (1:
## the first time you're there) gives a different mix each time it fills up. Empty for rooms without
## a budget.
static func foes(def: DungeonDef, layout: DungeonLayout, room: int, visit: int, danger: float) -> Array[DungeonFoe]:
	var out: Array[DungeonFoe] = []
	var left: int = budget(def, layout, room, danger)
	var count: int = 0
	if left <= 0 or def.foes.is_empty():
		return out
	var rng: RandomNumberGenerator = DungeonLayout.stream(layout.run_seed, "enemies:%d:%d" % [room, visit])
	var style: DungeonFoe.Style = def.foes[rng.randi_range(0, def.foes.size() - 1)].style
	while true:
		var can: Array[DungeonFoe] = def.foes.filter(func(f: DungeonFoe) -> bool: return f.style == style and f.cost <= left and count + f.pack <= def.foes_max)
		if can.is_empty():
			return out
		var f: DungeonFoe = can[rng.randi_range(0, can.size() - 1)]
		left -= f.cost
		count += f.pack
		out.append(f)
	return out


## A room's budget: more with the doors between it and the entry, and with the danger.
static func budget(def: DungeonDef, layout: DungeonLayout, room: int, danger: float) -> int:
	var steps: int = layout.steps_from(0)[room]
	return roundi(layout.rooms[room].def.budget * (1.0 + def.budget_growth * maxi(0, steps - 1)) * danger)


## The waves that follow: the same style, out of tears.
static func wave(def: DungeonDef, room: DungeonRoomDef, style: DungeonFoe.Style, danger: float) -> WaveDef:
	var w: WaveDef = WaveDef.new()
	w.endless = false
	w.duration = maxf(1.0, room.wave_time)
	w.start_delay = 3.0
	w.build_up_time = w.duration * 0.6
	w.count_max = roundi(room.wave_count * danger)
	w.tear_gap_min = 0.25
	w.tear_gap_max = 0.8
	for f: DungeonFoe in def.foes:
		if f.style != style or not f.in_waves:
			continue
		var e: WaveEntry = WaveEntry.new()
		e.enemy = f.enemy
		e.own_per_tear = true
		e.per_tear_min = f.pack
		e.per_tear_max = f.pack + 2
		w.mix.append(e)
	return w


## The run's guardian.
static func guardian(def: DungeonDef, layout: DungeonLayout) -> EnemyDef:
	if def.guardians.is_empty():
		return null
	return def.guardians[DungeonLayout.stream(layout.run_seed, "guardian").randi_range(0, def.guardians.size() - 1)]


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
