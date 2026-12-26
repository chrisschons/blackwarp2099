class_name DungeonFill
extends RefCounted
## What goes in a dungeon's rooms (plans/dungeons.md DG4): which enemies, which relics a vault
## offers, which weapon drops. Only rules: no nodes. Each draws from its own stream of the run's
## seed, so changing one never changes the others or the layout.


## The kinds of enemy this room uses: `kinds_min`–`kinds_max` of one style, a big one in at most one
## place. `visit` (1: the first time you're there) gives others each time it fills up. Empty for
## rooms without a budget.
static func cast(def: DungeonDef, layout: DungeonLayout, room: int, visit: int, danger: float) -> Array[DungeonFoe]:
	var out: Array[DungeonFoe] = []
	var money: int = budget(def, layout, room, danger)
	if money <= 0 or def.foes.is_empty():
		return out
	var rng: RandomNumberGenerator = DungeonLayout.stream(layout.run_seed, "cast:%d:%d" % [room, visit])
	var style: DungeonFoe.Style = DungeonFoe.Style.RUSH if rng.randf() < 0.5 else DungeonFoe.Style.SHOOT
	var kinds: int = rng.randi_range(def.kinds_min, maxi(def.kinds_min, def.kinds_max))
	while out.size() < kinds:
		var can: Array[DungeonFoe] = def.foes.filter(func(f: DungeonFoe) -> bool:
			return f.style == style and f.cost <= money and f.min_danger <= danger and not out.has(f) \
				and not (f.big and out.any(func(o: DungeonFoe) -> bool: return o.big)))
		if can.is_empty():
			break
		out.append(_weighted(can, rng))
	return out


static func _weighted(from: Array[DungeonFoe], rng: RandomNumberGenerator) -> DungeonFoe:
	var total: float = 0.0
	for f: DungeonFoe in from:
		total += f.weight
	var at: float = rng.randf() * total
	for f: DungeonFoe in from:
		at -= f.weight
		if at <= 0.0:
			return f
	return from.back()


## The enemies waiting in this room, in order: one lot of each of its cast (the dearest first), then
## more of them until the budget is spent.
static func foes(def: DungeonDef, layout: DungeonLayout, room: int, visit: int, danger: float) -> Array[DungeonFoe]:
	var out: Array[DungeonFoe] = []
	var money: int = budget(def, layout, room, danger)
	var left: int = money
	var count: int = 0
	var kinds: Array[DungeonFoe] = cast(def, layout, room, visit, danger)
	var rng: RandomNumberGenerator = DungeonLayout.stream(layout.run_seed, "enemies:%d:%d" % [room, visit])
	var first: Array[DungeonFoe] = kinds.duplicate()
	first.sort_custom(func(a: DungeonFoe, b: DungeonFoe) -> bool: return a.cost > b.cost)
	while true:
		var can: Array[DungeonFoe] = kinds.filter(func(f: DungeonFoe) -> bool:
			return f.cost <= left and count + f.pack <= def.foes_max and out.count(f) < f.limit(money))
		if can.is_empty():
			return out
		var f: DungeonFoe = _weighted(can, rng)
		if not first.is_empty():
			f = first.pop_front()
			if not can.has(f):
				continue
		left -= f.cost
		count += f.pack
		out.append(f)
	return out


## A room's budget: more with the doors between it and the entry, and with the danger.
static func budget(def: DungeonDef, layout: DungeonLayout, room: int, danger: float) -> int:
	var steps: int = layout.steps_from(0)[room]
	return roundi(layout.rooms[room].def.budget * (1.0 + def.budget_growth * maxi(0, steps - 1)) * danger)


## The waves that follow: the same kinds, out of tears. (None of them comes out of tears: any of the
## style that do.)
static func wave(def: DungeonDef, room: DungeonRoomDef, kinds: Array[DungeonFoe], danger: float) -> WaveDef:
	var w: WaveDef = WaveDef.new()
	w.endless = false
	w.duration = maxf(1.0, room.wave_time)
	w.start_delay = 3.0
	w.build_up_time = w.duration * 0.6
	w.count_max = mini(def.foes_max, roundi(room.wave_count * danger))
	w.tear_gap_min = 0.25
	w.tear_gap_max = 0.8
	var from: Array[DungeonFoe] = kinds.filter(func(f: DungeonFoe) -> bool: return f.in_waves)
	if from.is_empty() and not kinds.is_empty():
		from = def.foes.filter(func(f: DungeonFoe) -> bool: return f.style == kinds[0].style and f.in_waves and f.cost <= 4)
	for f: DungeonFoe in from:
		var e: WaveEntry = WaveEntry.new()
		e.enemy = f.enemy
		e.own_per_tear = true
		e.per_tear_min = f.pack
		e.per_tear_max = f.pack + (1 if f.cost <= 4 else 0)
		w.mix.append(e)
	return w


## The kinds of hazard this run uses.
static func hazard_kinds(def: DungeonDef, layout: DungeonLayout) -> Array[HazardDef]:
	var out: Array[HazardDef] = []
	var rng: RandomNumberGenerator = DungeonLayout.stream(layout.run_seed, "hazards")
	var all: Array = def.hazards.duplicate()
	DungeonLayout.shuffle(all, rng)
	for h: HazardDef in all.slice(0, rng.randi_range(def.hazard_kinds_min, def.hazard_kinds_max)):
		out.append(h)
	return out


## The hazards of a room, where they go: { def, at (which of `spots`), offset (where in its cycle it
## starts) }. `spots`: places on the terrain, each { at, turn }. The same every time you're there.
static func hazards(def: DungeonDef, layout: DungeonLayout, room: int, spots: Array[Dictionary], solids: Solids) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng: RandomNumberGenerator = DungeonLayout.stream(layout.run_seed, "hazards:%d" % room)
	var kinds: Array[HazardDef] = hazard_kinds(def, layout)
	if kinds.is_empty() or layout.rooms[room].def.budget <= 0 or rng.randf() >= def.hazard_rooms:
		return out
	var left: Array = range(spots.size())
	DungeonLayout.shuffle(left, rng)
	var want: int = rng.randi_range(def.hazards_min, def.hazards_max)
	for i: int in left:
		if out.size() >= want:
			break
		var here: Dictionary = spots[i]
		if out.any(func(o: Dictionary) -> bool: return (spots[o.at].at as Vector2).distance_to(here.at) < HAZARDS_APART):
			continue
		var can: Array = kinds.filter(func(h: HazardDef) -> bool:
			return out.filter(func(o: Dictionary) -> bool: return o.def == h).size() < h.most and DungeonHazard.fits(h, solids, here.at, here.turn))
		if can.is_empty():
			continue
		var pick: HazardDef = can[rng.randi_range(0, can.size() - 1)]
		out.append({ "def": pick, "at": i, "offset": rng.randf() * pick.cycle() })
	return out


const HAZARDS_APART: float = 480.0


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
