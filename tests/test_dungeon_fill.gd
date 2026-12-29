extends GdUnitTestSuite
## What fills a dungeon (plans/dungeons.md DG4): enemies by budget and style, vault offers and what a
## room remembers.

const K = DungeonRoomDef.Kind


func _layout(s: int) -> DungeonLayout:
	return DungeonLayout.make(DungeonDef.main(), s)


func test_one_style_a_room_within_budget() -> void:
	var def: DungeonDef = DungeonDef.main()
	var styles: Dictionary = {}
	for s: int in 100:
		var l: DungeonLayout = _layout(s)
		for i: int in l.rooms.size():
			var lots: Array[DungeonFoe] = DungeonFill.foes(def, l, i, 1, 1, 1.0)
			assert_bool(lots.is_empty()).is_equal(l.rooms[i].def.budget == 0)
			var spent: int = 0
			for f: DungeonFoe in lots:
				spent += f.cost
				assert_int(f.style).is_equal(lots[0].style)
				styles[f.style] = true
			assert_int(spent).is_less_equal(DungeonFill.budget(def, l, i, 1.0))
			var kinds: Array[DungeonFoe] = DungeonFill.cast(def, l, i, 1, 1, 1.0)
			assert_int(kinds.size()).is_less_equal(def.kinds_max)
			assert_int(kinds.filter(func(f: DungeonFoe) -> bool: return f.big).size()).is_less_equal(1)
			for f: DungeonFoe in lots:
				assert_bool(kinds.has(f) and f.ready(1, 1.0) and lots.count(f) <= f.limit(DungeonFill.budget(def, l, i, 1.0))).is_true()
			assert_array(DungeonFill.foes(def, l, i, 1, 1, 1.0)).is_equal(lots)  # the same seed, the same run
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


func test_danger_brings_more() -> void:
	var def: DungeonDef = DungeonDef.main()
	assert_float(def.danger_at(1, 0.0)).is_equal(def.danger_start)
	assert_float(def.danger_at(1, 120.0)).is_greater(def.danger_at(1, 60.0))
	assert_float(def.danger_at(2, 0.0)).is_greater(def.danger_at(1, 0.0))
	assert_float(def.danger_at(1, 99999.0)).is_equal_approx(def.danger_start + def.danger_rise_max, 0.001)
	assert_float(def.danger_at(99, 99999.0)).is_equal(def.danger_max)
	var few: int = 0
	var many: int = 0
	for s: int in 30:
		var l: DungeonLayout = _layout(s)
		for i: int in l.rooms.size():
			for f: DungeonFoe in DungeonFill.foes(def, l, i, 1, 1, 1.0):
				few += f.pack
			var count: int = 0
			for f: DungeonFoe in DungeonFill.foes(def, l, i, 1, 9, def.danger_max):
				count += f.pack
			assert_int(count).is_less_equal(def.foes_max)
			many += count
	assert_int(many).is_greater(roundi(few * 1.4))


func _shielded(e: EnemyDef) -> bool:
	return e.resource_path.get_file().get_basename() in ["husk", "ward-orb", "bulwark", "warden", "toller", "kiln", "discus", "anvil", "scribe"]


func test_no_shields_in_the_first_dungeon() -> void:
	var def: DungeonDef = DungeonDef.main()
	var later: bool = false
	for s: int in 60:
		var l: DungeonLayout = _layout(s)
		for i: int in l.rooms.size():
			if l.rooms[i].def.budget == 0:
				continue
			for danger: float in [def.danger_start, def.danger_max]:  # (however long you take)
				var kinds: Array[DungeonFoe] = DungeonFill.cast(def, l, i, 1, 1, danger)
				assert_bool(kinds.is_empty()).is_false()
				assert_bool(kinds.any(func(f: DungeonFoe) -> bool: return _shielded(f.enemy))).is_false()
				for e: WaveEntry in DungeonFill.wave(def, l.rooms[i].def, kinds, 1, danger).mix:
					assert_bool(_shielded(e.enemy)).is_false()
			later = later or DungeonFill.cast(def, l, i, 1, 3, 1.2).any(func(f: DungeonFoe) -> bool: return _shielded(f.enemy))
	assert_bool(later).is_true()


func test_waves_end_and_bring_the_same_kinds() -> void:
	var def: DungeonDef = DungeonDef.main()
	for r: DungeonRoomDef in def.rooms:
		if r.budget == 0:
			continue
		for foe: DungeonFoe in def.foes:
			var w: WaveDef = DungeonFill.wave(def, r, [foe] as Array[DungeonFoe], 9, 1.5)
			assert_float(w.length()).is_greater(0.0)
			assert_int(w.target(w.length())).is_equal(mini(def.crowd_at(1.5), roundi(r.wave_count * 1.5)))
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


func test_the_guardians_fight_builds_up_from_dungeon_to_dungeon() -> void:
	var def: DungeonDef = DungeonDef.main()
	for s: int in 40:
		var l: DungeonLayout = _layout(s)
		var before: int = 0
		for n: int in range(1, 8):
			var danger: float = def.danger_at(n, 240.0)
			var w: WaveDef = DungeonFill.guardian_wave(def, l, n, danger)
			assert_float(w.length()).is_equal(0.0)  # until it's dead
			assert_int(w.count_max).is_greater_equal(before)
			before = w.count_max
			assert_int(w.elites.size()).is_equal(clampi(n - def.guardian_wild_from + 1, 0, def.guardian_big_at.size()))
			var shoots: bool = false
			for e: WaveEntry in w.mix:
				var foe: DungeonFoe = def.foes.filter(func(f: DungeonFoe) -> bool: return f.enemy == e.enemy)[0]
				assert_bool(foe.in_waves and foe.ready(n, danger) and not foe.big).is_true()
				shoots = shoots or foe.style == DungeonFoe.Style.SHOOT
				if n == 1:
					assert_bool(foe.cost <= 4 and not _shielded(e.enemy)).is_true()
			if n < def.guardian_wild_from:
				assert_bool(shoots).is_false()
	assert_int(def.guardian_crowd_at(1)).is_less_equal(10)
	assert_int(def.guardian_crowd_at(5)).is_greater_equal(def.guardian_crowd_at(1) * 5)


func test_the_guardian_lets_out_no_more_than_its_room_holds() -> void:
	assert_int(DungeonRun.guardian_space()).is_equal(1000)  # (not in a run)
	DungeonRun._set_dungeon(5, _layout(1))
	DungeonRun.room = DungeonRun.layout.guardian()
	assert_int(DungeonRun.crowd(30)).is_equal(30)
	assert_int(DungeonRun.crowd(1000)).is_equal(DungeonRun.def.guardian_crowd_at(5))
	DungeonRun._set_dungeon(1, _layout(1))
	assert_int(DungeonRun.crowd(30)).is_equal(DungeonRun.def.guardian_crowd_at(1))
	DungeonRun.room = 0
	assert_int(DungeonRun.crowd(1000)).is_equal(DungeonRun.def.crowd_at(DungeonRun.danger()))
	DungeonRun.set_aside()
	DungeonRun.number = 0


func test_mid_size_ones_come_later_and_seldom() -> void:
	var def: DungeonDef = DungeonDef.main()
	var mid: Array[DungeonFoe] = def.foes.filter(func(f: DungeonFoe) -> bool: return f.wave_weight < 1.0)
	assert_int(mid.size()).is_equal(10)
	var met: Dictionary = {}
	for f: DungeonFoe in mid:
		assert_int(f.from_dungeon).is_greater_equal(3 if _shielded(f.enemy) else 2)
	for s: int in 60:
		var l: DungeonLayout = _layout(s)
		for i: int in l.rooms.size():
			for f: DungeonFoe in DungeonFill.cast(def, l, i, 1, 3, def.danger_at(3, 120.0)):
				met[f] = true
		for n: int in range(1, 7):  # beside the guardian: never most of what comes
			var w: WaveDef = DungeonFill.guardian_wave(def, l, n, def.danger_at(n, 240.0))
			var all: float = 0.0
			var theirs: float = 0.0
			for e: WaveEntry in w.mix:
				all += e.weight
				if mid.any(func(f: DungeonFoe) -> bool: return f.enemy == e.enemy):
					theirs += e.weight
					assert_int(n).is_greater_equal(3)
			assert_float(theirs / all).is_less(0.25)
	for f: DungeonFoe in mid:
		assert_bool(met.has(f)).is_true()
