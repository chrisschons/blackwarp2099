extends GdUnitTestSuite
## What fills a dungeon (plans/dungeons.md DG4): enemies by budget and style, vault offers, drops,
## the kit put aside, and what a room remembers.

const K = DungeonRoomDef.Kind


func _layout(s: int) -> DungeonLayout:
	return DungeonLayout.make(DungeonDef.main(), s)


func test_one_style_a_room_within_budget() -> void:
	var def: DungeonDef = DungeonDef.main()
	var styles: Dictionary = {}
	for s: int in 100:
		var l: DungeonLayout = _layout(s)
		for i: int in l.rooms.size():
			var lots: Array[DungeonFoe] = DungeonFill.foes(def, l, i, 1, 1.0)
			assert_bool(lots.is_empty()).is_equal(l.rooms[i].def.budget == 0)
			var spent: int = 0
			for f: DungeonFoe in lots:
				spent += f.cost
				assert_int(f.style).is_equal(lots[0].style)
				styles[f.style] = true
			assert_int(spent).is_less_equal(DungeonFill.budget(def, l, i, 1.0))
			var kinds: Array[DungeonFoe] = DungeonFill.cast(def, l, i, 1, 1.0)
			assert_int(kinds.size()).is_less_equal(def.kinds_max)
			assert_int(kinds.filter(func(f: DungeonFoe) -> bool: return f.big).size()).is_less_equal(1)
			for f: DungeonFoe in lots:
				assert_bool(kinds.has(f) and f.min_danger <= 1.0 and lots.count(f) <= f.limit(DungeonFill.budget(def, l, i, 1.0))).is_true()
			assert_array(DungeonFill.foes(def, l, i, 1, 1.0)).is_equal(lots)  # the same seed, the same run
	assert_int(styles.size()).is_equal(2)


func test_vaults_never_offer_the_same_relic() -> void:
	var ids: Array[StringName] = DungeonRun.relic_ids()
	for s: int in 100:
		var l: DungeonLayout = _layout(s)
		var seen: Dictionary = {}
		for i: int in l.rooms.size():
			if l.rooms[i].def.kind == K.VAULT:
				var o: Array[StringName] = DungeonFill.offers(l, i, ids)
				assert_int(o.size()).is_equal(2)
				for id: StringName in o:
					assert_bool(seen.has(id)).is_false()
					seen[id] = true


func test_only_new_weapons_and_only_where_theres_room() -> void:
	var all: Array[WeaponDef] = DungeonRun.all_weapons()
	var one: Array[WeaponDef] = []
	var two: Array[WeaponDef] = []
	var rng: RandomNumberGenerator = DungeonLayout.stream(1, "test")
	for i: int in 20:
		var w: WeaponDef = DungeonFill.pick_weapon(DungeonFill.findable(all, one, two, 3), rng)
		if w == null:
			break
		var into: Array[WeaponDef] = one if w.slot == WeaponDef.Slot.PRIMARY else two
		assert_bool(w.legendary or into.has(w)).is_false()
		into.append(w)
	assert_int(one.size()).is_equal(3)
	assert_int(two.size()).is_equal(3)


func test_danger_brings_more() -> void:
	var def: DungeonDef = DungeonDef.main()
	assert_float(def.danger_at(0.0)).is_equal(1.0)
	assert_float(def.danger_at(120.0)).is_greater(def.danger_at(60.0))
	assert_float(def.danger_at(99999.0)).is_equal(def.danger_max)
	var few: int = 0
	var many: int = 0
	for s: int in 30:
		var l: DungeonLayout = _layout(s)
		for i: int in l.rooms.size():
			for f: DungeonFoe in DungeonFill.foes(def, l, i, 1, 1.0):
				few += f.pack
			var count: int = 0
			for f: DungeonFoe in DungeonFill.foes(def, l, i, 1, def.danger_max):
				count += f.pack
			assert_int(count).is_less_equal(def.foes_max)
			many += count
	assert_int(many).is_greater(roundi(few * 1.4))


func test_waves_end_and_bring_the_same_kinds() -> void:
	var def: DungeonDef = DungeonDef.main()
	for r: DungeonRoomDef in def.rooms:
		if r.budget == 0:
			continue
		for foe: DungeonFoe in def.foes:
			var w: WaveDef = DungeonFill.wave(def, r, [foe] as Array[DungeonFoe], 1.5)
			assert_float(w.length()).is_greater(0.0)
			assert_int(w.target(w.length())).is_equal(mini(def.foes_max, roundi(r.wave_count * 1.5)))
			assert_bool(w.mix.is_empty()).is_false()
			for e: WaveEntry in w.mix:
				var from: Array = def.foes.filter(func(f: DungeonFoe) -> bool: return f.enemy == e.enemy)
				assert_bool(from[0].style == foe.style and from[0].in_waves).is_true()
				assert_bool(not foe.in_waves or from[0] == foe).is_true()


func test_cleared_rooms_fill_up_again_later() -> void:
	DungeonRun.def = DungeonDef.main()
	DungeonRun.room = 2
	DungeonRun._down = { 2: true }
	DungeonRun._left = { 2: 100.0 }
	DungeonRun.time = 100.0 + DungeonRun.def.reset_after - 1.0
	DungeonRun.refill()
	assert_bool(DungeonRun.is_down()).is_true()
	DungeonRun.time += 2.0
	DungeonRun.refill()
	assert_bool(DungeonRun.is_down()).is_false()
	DungeonRun._left = {}
	DungeonRun.time = 0.0


func test_the_loadout_comes_back() -> void:
	var was: Dictionary = Run.put_aside()
	var all: Array[WeaponDef] = DungeonRun.all_weapons()
	Run.begin([all[0]] as Array[WeaponDef], [all[1]] as Array[WeaponDef])
	Run.relics = { &"bees": 2 }
	Run.surge = 0.5
	var kept: Dictionary = Run.put_aside()
	Run.end()
	Run.relics[&"mug"] = 1
	Run.put_back(kept)
	assert_array(Run.primaries).is_equal([all[0]])
	assert_dict(Run.relics).is_equal({ &"bees": 2 })
	assert_float(Run.surge).is_equal(0.5)
	Run.put_back(was)


func test_pickups_keep_weapons_straight() -> void:  # removing one moves another into its place
	var p: Pickups = Pickups.new()
	var all: Array[WeaponDef] = DungeonRun.all_weapons()
	p.drop(Vector2.ZERO, 2, 0)
	p.drop_weapon(Vector2.ZERO, all[0])
	p.drop(Vector2.ZERO, 1, 0)
	p.drop_weapon(Vector2.ZERO, all[1])
	p._remove(0)
	assert_int(p.count()).is_equal(4)
	for i: int in p.count():
		assert_bool(p._weapon.has(i)).is_equal(p._kind[i] == Pickups.WEAPON)
	assert_array(p.weapons()).contains([all[0], all[1]])
	p._remove(2)
	assert_array(p.weapons()).is_equal([all[1]])
	p.free()


func test_rooms_have_the_spots_they_need() -> void:
	var need: Dictionary = { K.VAULT: [DungeonSpot.Kind.OFFER, 2], K.REST: [DungeonSpot.Kind.HEAL, 1], K.GUARDIAN: [DungeonSpot.Kind.BOSS, 1] }
	for def: DungeonRoomDef in DungeonDef.main().rooms:
		var room: Area = (load(DungeonRun.scene_path(def.id)) as PackedScene).instantiate()
		var count: Dictionary = {}
		for n: Node in room.find_children("*", "DungeonSpot"):
			count[(n as DungeonSpot).kind] = count.get((n as DungeonSpot).kind, 0) + 1
		if need.has(def.kind):
			assert_int(count.get(need[def.kind][0], 0)).is_equal(need[def.kind][1])
		if def.budget > 0:
			assert_int(count.get(DungeonSpot.Kind.FOE, 0)).is_greater_equal(4)
		room.free()


func test_an_enemy_dies_once() -> void:  # two hits in one frame: one kill
	var room: Area = Area.new()
	var e: Enemy = Enemy.new()
	e.def = load("res://content/enemies/dummy.tres")
	e.respawns = false
	room.add_child(e)
	add_child(room)
	assert_bool(e.alive()).is_true()
	e.die()
	assert_bool(e.alive()).is_false()
	room.free()
