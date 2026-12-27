extends GdUnitTestSuite
## The dungeon map (plans/dungeons.md DG3): it shows what you've found and nothing else.


func _layout(s: int) -> DungeonLayout:
	return DungeonLayout.make(DungeonDef.main(), s)


func test_at_the_start_only_the_entry_and_its_doors() -> void:
	for s: int in 100:
		var l: DungeonLayout = _layout(s)
		var k: Dictionary = DungeonMap.known(l, { 0: true })
		assert_array(k.rooms).is_equal([0])
		assert_array(k.links).is_empty()
		assert_int((k.stubs as Array).size()).is_equal(l.neighbours(0).size())


func test_a_stub_for_every_way_on_and_no_other() -> void:  # exploring room by room
	for s: int in 100:
		var l: DungeonLayout = _layout(s)
		var visited: Dictionary = { 0: true }
		while true:
			var k: Dictionary = DungeonMap.known(l, visited)
			for link: DungeonLayout.Link in k.links:
				assert_bool(visited.has(link.a) and visited.has(link.b)).is_true()
			for stub: Array in k.stubs:  # from a room you know to one you don't
				assert_bool(visited.has(stub[0])).is_true()
				assert_bool(visited.has(l.through(stub[0], stub[1])[0])).is_false()
			if (k.stubs as Array).is_empty():
				break
			var next: Array = k.stubs[0]
			visited[l.through(next[0], next[1])[0]] = true
		assert_int(visited.size()).is_equal(l.rooms.size())  # following stubs finds every room
		assert_int((DungeonMap.known(l, visited).links as Array).size()).is_equal(l.links.size())


func test_both_sides_of_a_door_meet_on_the_map() -> void:
	var l: DungeonLayout = _layout(5)
	for link: DungeonLayout.Link in l.links:
		assert_vector(DungeonMap.door_on_grid(l, link.a, link.a_door)).is_equal(DungeonMap.door_on_grid(l, link.b, link.b_door))
		var r: DungeonRoomDef = l.rooms[link.a].def  # and it's where the door is in the room
		assert_vector(DungeonMap.on_grid(l, link.a, DungeonDoor.place_in(r, link.a_door))) \
			.is_equal(DungeonMap.door_on_grid(l, link.a, link.a_door))


func test_bounds_hold_every_known_room() -> void:
	var l: DungeonLayout = _layout(5)
	var b: Rect2 = DungeonMap.known_bounds(l, [0, 1, 2])
	for i: int in 3:
		assert_bool(b.encloses(Rect2(l.rooms[i].rect()))).is_true()
