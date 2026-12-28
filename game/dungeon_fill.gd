class_name DungeonFill
extends RefCounted
## What goes in a dungeon's rooms (plans/dungeons.md DG4): which enemies, which relics a vault
## offers. Only rules: no nodes. Each draws from its own stream of the run's
## seed, so changing one never changes the others or the layout.


## The kinds of enemy this room uses: `kinds_min`–`kinds_max` of one style, a big one in at most one
## place. `visit` (1: the first time you're there) gives others each time it fills up. Empty for
## rooms without a budget.
static func cast(def: DungeonDef, layout: DungeonLayout, room: int, visit: int, dungeon: int, danger: float) -> Array[DungeonFoe]:
	var out: Array[DungeonFoe] = []
	var money: int = budget(def, layout, room, danger)
	if money <= 0 or def.foes.is_empty():
		return out
	var rng: RandomNumberGenerator = DungeonLayout.stream(layout.run_seed, "cast:%d:%d" % [room, visit])
	var style: DungeonFoe.Style = DungeonFoe.Style.RUSH if rng.randf() < 0.5 else DungeonFoe.Style.SHOOT
	var kinds: int = rng.randi_range(def.kinds_min, maxi(def.kinds_min, def.kinds_max))
	while out.size() < kinds:
		var can: Array[DungeonFoe] = def.foes.filter(func(f: DungeonFoe) -> bool:
			return f.style == style and f.cost <= money and f.ready(dungeon, danger) and not out.has(f) \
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
static func foes(def: DungeonDef, layout: DungeonLayout, room: int, visit: int, dungeon: int, danger: float) -> Array[DungeonFoe]:
	var out: Array[DungeonFoe] = []
	var money: int = budget(def, layout, room, danger)
	var left: int = money
	var count: int = 0
	var most: int = def.crowd_at(danger)
	var kinds: Array[DungeonFoe] = cast(def, layout, room, visit, dungeon, danger)
	var rng: RandomNumberGenerator = DungeonLayout.stream(layout.run_seed, "enemies:%d:%d" % [room, visit])
	var first: Array[DungeonFoe] = kinds.duplicate()
	first.sort_custom(func(a: DungeonFoe, b: DungeonFoe) -> bool: return a.cost > b.cost)
	while true:
		var can: Array[DungeonFoe] = kinds.filter(func(f: DungeonFoe) -> bool:
			return f.cost <= left and count + f.pack <= most and out.count(f) < f.limit(money))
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
static func wave(def: DungeonDef, room: DungeonRoomDef, kinds: Array[DungeonFoe], dungeon: int, danger: float) -> WaveDef:
	var w: WaveDef = WaveDef.new()
	w.endless = false
	w.duration = maxf(1.0, room.wave_time)
	w.start_delay = 3.0
	w.build_up_time = w.duration * 0.6
	w.count_max = clampi(roundi(room.wave_count * danger), 1, def.crowd_at(danger))
	w.tear_gap_min = 0.25
	w.tear_gap_max = 0.8
	var from: Array[DungeonFoe] = kinds.filter(func(f: DungeonFoe) -> bool: return f.in_waves)
	if from.is_empty() and not kinds.is_empty():
		from = def.foes.filter(func(f: DungeonFoe) -> bool: return f.style == kinds[0].style and f.in_waves and f.cost <= 4 and f.ready(dungeon, danger))
	for f: DungeonFoe in from:
		w.mix.append(_entry(f))
	return w


## The kinds that come during the guardian's fight, more of them in each dungeon: cheap ones that rush
## you at first (the guardian does the shooting), then any that do, then the ones that shoot too. One
## shielded kind at most.
static func guardian_cast(def: DungeonDef, layout: DungeonLayout, dungeon: int, danger: float) -> Array[DungeonFoe]:
	var out: Array[DungeonFoe] = []
	var rng: RandomNumberGenerator = DungeonLayout.stream(layout.run_seed, "guardian cast")
	while out.size() < 2 + mini(dungeon, 4):
		var can: Array[DungeonFoe] = def.foes.filter(func(f: DungeonFoe) -> bool:
			return f.in_waves and not f.big and f.cost <= 2 + 2 * dungeon and f.ready(dungeon, danger) and not out.has(f) \
				and (f.style == DungeonFoe.Style.RUSH or dungeon >= def.guardian_wild_from) \
				and not (f.from_dungeon > 1 and out.any(func(o: DungeonFoe) -> bool: return o.from_dungeon > 1)))
		if can.is_empty():
			break
		out.append(_weighted(can, rng))
	return out


## The guardian's fight: more and more out of tears until it's dead (null: none come).
static func guardian_wave(def: DungeonDef, layout: DungeonLayout, dungeon: int, danger: float) -> WaveDef:
	var kinds: Array[DungeonFoe] = guardian_cast(def, layout, dungeon, danger)
	var most: int = def.guardian_crowd_at(dungeon)
	if kinds.is_empty() or most <= 0:
		return null
	var w: WaveDef = WaveDef.new()
	w.endless = true
	var hurry: float = clampf((dungeon - 1) / 4.0, 0.0, 1.0)  # (the first dungeon to the fifth)
	w.start_delay = lerpf(4.0, 2.0, hurry)
	w.build_up_time = def.guardian_build_up * lerpf(1.0, 0.6, hurry)
	w.count_max = most
	w.count_curve = Curve.new()  # (none at first in dungeon 1, half of them in the fifth)
	w.count_curve.add_point(Vector2(0.0, hurry * 0.5), 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	w.count_curve.add_point(Vector2.ONE, 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	w.tear_gap_min = lerpf(1.0, 0.15, hurry)
	w.tear_gap_max = lerpf(2.0, 0.45, hurry)
	for f: DungeonFoe in kinds:
		var e: WaveEntry = _entry(f)
		if f.from_dungeon > 1:  # shielded: a few among the rest, or they'd be all that's left
			e.weight = minf(e.weight, 0.3)
		w.mix.append(e)
	if dungeon >= def.guardian_wild_from:
		var bigs: Array = def.foes.filter(func(f: DungeonFoe) -> bool:  # (ones that fly to you)
			return f.big and f.style == DungeonFoe.Style.RUSH and f.where == DungeonFoe.Where.AIR and f.ready(dungeon, danger))
		DungeonLayout.shuffle(bigs, DungeonLayout.stream(layout.run_seed, "guardian big"))
		for i: int in mini(def.guardian_big_at.size(), 1 + dungeon - def.guardian_wild_from):
			if bigs.is_empty():
				break
			var el: WaveElite = WaveElite.new()
			el.enemy = (bigs[i % bigs.size()] as DungeonFoe).enemy
			el.at = def.guardian_big_at[i]
			w.elites.append(el)
	return w


static func _entry(f: DungeonFoe) -> WaveEntry:
	var e: WaveEntry = WaveEntry.new()
	e.enemy = f.enemy
	e.weight = f.wave_weight
	e.own_per_tear = true
	e.per_tear_min = f.pack
	e.per_tear_max = f.pack + (1 if f.cost <= 4 else 0)
	return e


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

const BREAKABLES_CLEAR: float = 170.0  ## breakables keep this far from doors, hazards, offers and springs
const CLUSTERS_APART: float = 380.0
const IN_CLUSTER: float = 14.0  ## between two side by side
const MARGIN: float = 40.0  ## from the area's edge


## The things to break in a room, in small groups along its terrain: { def, at, turn }. More where
## nobody fights (the entry, vaults, the rest room), none with the guardian. The same every time
## you're there. `clear`: places to keep free.
static func breakables(def: DungeonDef, layout: DungeonLayout, room: int, size: Vector2, clear: PackedVector2Array, solids: Solids) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var here: DungeonRoomDef = layout.rooms[room].def
	if def.breakables.is_empty() or here.kind == DungeonRoomDef.Kind.GUARDIAN:
		return out
	var rng: RandomNumberGenerator = DungeonLayout.stream(layout.run_seed, "breakables:%d" % room)
	var want: int = roundi(here.cells.x * here.cells.y * (def.clusters_quiet if here.budget <= 0 else def.clusters_fight))
	var starts: PackedVector2Array = []
	for i: int in want * 40:
		if starts.size() >= want:
			break
		var p: Vector2 = Vector2(rng.randf() * size.x, rng.randf() * size.y)
		if solids.has_point_fast(p):
			continue
		var edge: Dictionary = solids.nearest_edge(p, 280.0)
		if edge.is_empty():
			continue
		var from: Vector2 = solids.edge_point(edge).point
		if Array(starts).any(func(q: Vector2) -> bool: return q.distance_to(from) < CLUSTERS_APART):
			continue
		var n: int = rng.randi_range(def.cluster_min, maxi(def.cluster_min, def.cluster_max))
		var got: int = 0
		var last: BreakableDef = null
		for k: int in n:
			var on: Dictionary = solids.edge_point(edge)
			var can: Array[BreakableDef] = def.breakables.filter(func(b: BreakableDef) -> bool: return b.takes(on.normal))
			if can.is_empty():
				break
			var pick: BreakableDef = last if can.has(last) and rng.randf() < 0.6 else _weighted_breakable(can, rng)
			var at: Vector2 = pick.centre(on.point, on.normal)
			if _has_room(pick, at, on, size, clear, solids, out):
				out.append({ "def": pick, "at": at, "turn": pick.out_of(on.normal).angle() + PI / 2.0 })
				got += 1
			last = pick
			solids.crawl(edge, pick.radius * 2.0 + IN_CLUSTER, 1)
		if got > 0:
			starts.append(from)
	return out


static func _weighted_breakable(from: Array[BreakableDef], rng: RandomNumberGenerator) -> BreakableDef:
	var total: float = 0.0
	for b: BreakableDef in from:
		total += b.weight
	var at: float = rng.randf() * total
	for b: BreakableDef in from:
		at -= b.weight
		if at <= 0.0:
			return b
	return from.back()


## In the open, clear of what's there already, with flat enough terrain under it.
static func _has_room(b: BreakableDef, at: Vector2, on: Dictionary, size: Vector2, clear: PackedVector2Array, solids: Solids, others: Array[Dictionary]) -> bool:
	if not Rect2(Vector2.ZERO, size).grow(-MARGIN).has_point(at):
		return false
	for q: Vector2 in clear:
		if q.distance_to(at) < BREAKABLES_CLEAR:
			return false
	for o: Dictionary in others:
		if (o.at as Vector2).distance_to(at) < (o.def as BreakableDef).radius + b.radius:
			return false
	var up: Vector2 = b.out_of(on.normal)
	var side: Vector2 = up.orthogonal() * b.radius
	for k: float in [-0.8, 0.0, 0.8]:
		if solids.has_point_fast(at + side * k) or solids.has_point_fast(at + side * k + up * b.radius * 1.2):
			return false
		if b.hang <= 0.0 and not solids.has_point_fast(at + side * k - up * b.radius * 1.5):
			return false
	return true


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
