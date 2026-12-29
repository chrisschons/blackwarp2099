extends GdUnitTestSuite
## Area categories: what a peaceful room allows (no primaries or specials, no spawns; Beast attacks fine),
## and finding whether a node is in one.


func test_rules() -> void:
	assert_bool(Area.weapons_allowed(Area.Category.NORMAL)).is_true()
	assert_bool(Area.spawns_allowed(Area.Category.NORMAL)).is_true()
	assert_bool(Area.weapons_allowed(Area.Category.PEACEFUL)).is_false()
	assert_bool(Area.spawns_allowed(Area.Category.PEACEFUL)).is_false()


func test_peaceful_finds_the_room() -> void:
	var r: Area = auto_free(Area.new())
	var kit: Node = Node.new()
	var deep: Node = Node.new()
	r.add_child(kit)
	kit.add_child(deep)
	assert_bool(Area.peaceful(deep)).is_false()  # rooms start normal
	r.category = Area.Category.PEACEFUL
	assert_bool(Area.peaceful(deep)).is_true()
	var loose: Node = auto_free(Node.new())  # outside any room (the playground)
	assert_bool(Area.peaceful(loose)).is_false()
