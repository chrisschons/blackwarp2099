extends GdUnitTestSuite
## The dungeon generator (plans/dungeons.md DG1): every seed gives a layout that holds together,
## has the rooms it should, stays short, and comes out the same every time.

const SEEDS: int = 1000
const LONGEST: float = 600.0  ## 10 minutes
const K = DungeonRoomDef.Kind


func _count(l: DungeonLayout, kind: DungeonRoomDef.Kind) -> int:
	return l.rooms.filter(func(r: DungeonLayout.Placed) -> bool: return r.def.kind == kind).size()


func test_every_door_is_on_its_room() -> void:
	var ids: Dictionary = {}
	for r: DungeonRoomDef in DungeonDef.main().rooms:
		assert_bool(ids.has(r.id)).override_failure_message("two rooms called %s" % r.id).is_false()
		ids[r.id] = true
		assert_int(r.doors.size()).is_greater_equal(2)
		for d: String in r.doors:
			assert_bool(r.door_ok(d)).override_failure_message("%s: bad door %s" % [r.id, d]).is_true()


func test_a_door_opens_onto_the_next_cell() -> void:
	var r: DungeonRoomDef = DungeonRoomDef.new()
	r.cells = Vector2i(3, 2)
	assert_vector(r.door_out("L1")).is_equal(Vector2i(-1, 1))
	assert_vector(r.door_out("R0")).is_equal(Vector2i(3, 0))
	assert_vector(r.door_out("T2")).is_equal(Vector2i(2, -1))
	assert_vector(r.door_out("B0")).is_equal(Vector2i(0, 2))
	assert_bool(r.door_ok("R2")).is_false()  # only two rows
	assert_bool(r.door_ok("X0")).is_false()


func test_every_seed_holds_together() -> void:
	var def: DungeonDef = DungeonDef.main()
	var bad: PackedStringArray = []
	for s: int in SEEDS:
		var l: DungeonLayout = DungeonLayout.make(def, s)
		if l == null:
			bad.append("seed %d: no layout" % s)
			continue
		for p: String in l.problems():
			bad.append("seed %d: %s" % [s, p])
		if l.seconds_full() > LONGEST or l.seconds_full() < l.seconds_direct():
			bad.append("seed %d: %d s in full, %d s direct" % [s, l.seconds_full(), l.seconds_direct()])
	assert_array(bad).is_empty()


func test_every_seed_has_the_right_rooms() -> void:
	var def: DungeonDef = DungeonDef.main()
	var bad: PackedInt32Array = []
	for s: int in SEEDS:
		var l: DungeonLayout = DungeonLayout.make(def, s)
		var between: int = l.path.size() - 2
		var right: bool = _count(l, K.ENTRY) == 1 and _count(l, K.GUARDIAN) == 1 and _count(l, K.LONG) == 1 \
			and _count(l, K.TALL) == 1 and _count(l, K.ARENA) == 1 and _count(l, K.VAULT) == 2 \
			and _count(l, K.REST) == 1 and between >= def.path_min and between <= def.path_max \
			and l.loop_count() <= def.loops_max
		if not right:
			bad.append(s)
	assert_array(bad).is_empty()


func test_same_seed_same_layout() -> void:
	var def: DungeonDef = DungeonDef.main()
	var different: Dictionary = {}
	for s: int in 50:
		var one: String = DungeonLayout.make(def, s).describe()
		randi()  # (the global random numbers must not matter)
		assert_str(DungeonLayout.make(def, s).describe()).is_equal(one)
		different[one] = true
	assert_int(different.size()).is_equal(50)


func test_streams_are_apart() -> void:
	var a: int = DungeonLayout.stream(7, "layout").randi()
	assert_int(DungeonLayout.stream(7, "layout").randi()).is_equal(a)
	assert_int(DungeonLayout.stream(7, "enemies").randi()).is_not_equal(a)


func test_through_works_both_ways() -> void:
	var l: DungeonLayout = DungeonLayout.make(DungeonDef.main(), 3)
	for link: DungeonLayout.Link in l.links:
		assert_array(l.through(link.a, link.a_door)).is_equal([link.b, link.b_door])
		assert_array(l.through(link.b, link.b_door)).is_equal([link.a, link.a_door])
	for i: int in l.rooms.size():
		for d: String in l.open_doors(i):
			assert_array(l.through(i, d)).is_empty()


func test_too_few_rooms_gives_none() -> void:  # no crash, no endless loop
	assert_object(DungeonLayout.make(DungeonDef.new(), 1)).is_null()
