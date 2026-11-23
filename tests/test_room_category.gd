extends GdUnitTestSuite
## Room categories: what a peaceful room allows (no primaries or specials, no spawns; heavies fine),
## and finding whether a node is in one.


func test_rules() -> void:
	assert_bool(Room.weapons_allowed(Room.Category.NORMAL)).is_true()
	assert_bool(Room.spawns_allowed(Room.Category.NORMAL)).is_true()
	assert_bool(Room.weapons_allowed(Room.Category.PEACEFUL)).is_false()
	assert_bool(Room.spawns_allowed(Room.Category.PEACEFUL)).is_false()


func test_peaceful_finds_the_room() -> void:
	var r: Room = auto_free(Room.new())
	var kit: Node = Node.new()
	var deep: Node = Node.new()
	r.add_child(kit)
	kit.add_child(deep)
	assert_bool(Room.peaceful(deep)).is_false()  # rooms start normal
	r.category = Room.Category.PEACEFUL
	assert_bool(Room.peaceful(deep)).is_true()
	var loose: Node = auto_free(Node.new())  # outside any room (the playground)
	assert_bool(Room.peaceful(loose)).is_false()
