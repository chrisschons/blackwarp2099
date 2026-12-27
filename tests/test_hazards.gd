extends GdUnitTestSuite
## Hazards in the dungeon's terrain (plans/dungeons.md, "Hazards"): their timing, where they fit, and
## how many a run and a room get.


func _box() -> Solids:  # a floor at y 1000, a ceiling at y 0 and a pillar at x 600
	var s: Solids = Solids.new()
	s.add(PackedVector2Array([Vector2(0, 1000), Vector2(2000, 1000), Vector2(2000, 1100), Vector2(0, 1100)]))
	s.add(PackedVector2Array([Vector2(0, -100), Vector2(2000, -100), Vector2(2000, 0), Vector2(0, 0)]))
	s.add(PackedVector2Array([Vector2(600, 0), Vector2(700, 0), Vector2(700, 1000), Vector2(600, 1000)]))
	return s


func test_every_hazard_warns_before_it_goes_off() -> void:
	for h: HazardDef in DungeonDef.main().hazards:
		if h.kind == HazardDef.Kind.SPIKE or h.kind == HazardDef.Kind.TENTACLES:
			continue  # (their own: SPIKE_WAIT, the arm's wind_up)
		assert_float(h.warn).is_greater_equal(0.8)
		assert_int(h.phase_at(h.idle * 0.5).phase).is_equal(HazardDef.Phase.IDLE)
		assert_int(h.phase_at(h.idle + h.warn * 0.5).phase).is_equal(HazardDef.Phase.WARN)
		assert_int(h.phase_at(h.idle + h.warn + h.active * 0.5).phase).is_equal(HazardDef.Phase.ACTIVE)
		assert_int(h.phase_at(h.cycle() * 3.0 + h.idle * 0.5).phase).is_equal(HazardDef.Phase.IDLE)


func test_a_pillar_shelters() -> void:
	var h: HazardDef = HazardDef.new()
	h.width = 200.0
	h.length = 1500.0
	var strips: PackedFloat32Array = DungeonHazard.strips_for(h, _box(), Vector2(100, 500), PI / 2.0)  # from the left, going right
	for l: float in strips:
		assert_float(l).is_between(490.0, 510.0)


func test_only_where_it_fits() -> void:
	var h: HazardDef = HazardDef.new()
	h.length = 800.0
	h.length_min = 700.0
	assert_bool(DungeonHazard.fits(h, _box(), Vector2(300, 1000), 0.0)).is_true()
	h.on_floor = false
	assert_bool(DungeonHazard.fits(h, _box(), Vector2(300, 1000), 0.0)).is_false()
	assert_bool(DungeonHazard.fits(h, _box(), Vector2(700, 500), -PI / 2.0)).is_false()  # facing right into the pillar


func test_a_run_uses_a_few_kinds_and_a_room_a_few_hazards() -> void:
	var def: DungeonDef = DungeonDef.main()
	var spots: Dictionary = {}
	for r: DungeonRoomDef in def.rooms:
		var room: Area = (load(DungeonRun.scene_path(r.id)) as PackedScene).instantiate()
		var list: Array[Dictionary] = []
		for n: Node in room.find_children("*", "DungeonSpot"):
			if (n as DungeonSpot).kind == DungeonSpot.Kind.HAZARD:
				list.append({ "at": (n as DungeonSpot).position, "turn": (n as DungeonSpot).rotation })
		assert_bool(list.size() >= 4).is_equal(r.budget > 0)
		spots[r.id] = list
		room.free()
	var seen: Dictionary = {}
	for s: int in 100:
		var l: DungeonLayout = DungeonLayout.make(def, s)
		var kinds: Array[HazardDef] = DungeonFill.hazard_kinds(def, l)
		assert_int(kinds.size()).is_between(1, 3)
		for i: int in l.rooms.size():
			var here: Array[Dictionary] = spots[l.rooms[i].def.id]
			var made: Array[Dictionary] = DungeonFill.hazards(def, l, i, here, Solids.new())
			assert_int(made.size()).is_less_equal(3)
			assert_array(DungeonFill.hazards(def, l, i, here, Solids.new())).is_equal(made)
			for m: Dictionary in made:
				assert_bool(kinds.has(m.def)).is_true()
				seen[m.def] = true
	assert_int(seen.size()).is_greater_equal(5)  # (not the arc gate: it needs terrain opposite)
