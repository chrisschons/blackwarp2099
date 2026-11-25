extends GdUnitTestSuite
## The world editor's model (T6.2): where passage ends go, and new rooms plus a passage between
## them surviving a save and a reload (in a scratch folder, not the real world).

const DIR: String = "user://test_world_editor/"


func after_test() -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for f: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + f)


func test_place_end_near_an_edge_is_an_edge_exit() -> void:
	var e: Dictionary = WorldModel.place_end(Vector2(2400, 1200), Vector2(2390, 600))
	assert_bool(e.door).is_false()
	assert_that(e.exit).is_equal(Rect2(2380, 400, 20, 400))  # on the right edge, 400 long, centred
	assert_that(e.entrance).is_equal(Vector2(2280, 600))  # just inside
	assert_int(e.face).is_equal(-1)  # facing in
	var top: Dictionary = WorldModel.place_end(Vector2(2400, 1200), Vector2(1200, 10))
	assert_that(top.exit).is_equal(Rect2(1000, 0, 400, 20))
	assert_that(top.entrance).is_equal(Vector2(1200, 140))


func test_place_end_inside_is_a_door() -> void:
	var e: Dictionary = WorldModel.place_end(Vector2(2400, 1200), Vector2(1200, 600))
	assert_bool(e.door).is_true()
	assert_that(e.exit).is_equal(Rect2(1160, 530, 80, 140))
	assert_that(e.entrance).is_equal(Vector2(1200, 630))  # in front of the door


func test_facing_point() -> void:  # the box's edge toward the other box
	var r: Rect2 = Rect2(0, 0, 200, 100)
	assert_vector(WorldModel.facing_point(r, Vector2(500, 50))).is_equal_approx(Vector2(200, 50), Vector2(0.01, 0.01))
	assert_vector(WorldModel.facing_point(r, Vector2(100, -300))).is_equal_approx(Vector2(100, 0), Vector2(0.01, 0.01))


func test_new_rooms_and_a_passage_survive_save() -> void:
	var m: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	m.load_all()
	m.new_room(&"west-room", Vector2(0, 0))
	m.new_room(&"east-room", Vector2(400, 0))  # to the right: they meet at west's right edge
	m.add_passage(&"west-room", &"east-room")
	assert_array(m.save()).is_empty()
	m.free_rooms()

	var again: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	again.load_all()
	assert_array(again.ids()).contains_exactly([&"west-room", &"east-room"])
	var out: Array[Exit] = again.exits(&"west-room")
	assert_int(out.size()).is_equal(1)
	assert_str(String(out[0].to)).is_equal("east-room")
	assert_float(out[0].position.x).is_equal(2380.0)  # the right edge
	var back: Array[Exit] = again.exits(&"east-room")
	assert_float(back[0].position.x).is_equal(0.0)  # the left edge
	assert_array(again.target(&"west-room", 0)).is_not_empty()
	assert_array(again.target(&"east-room", 0)).is_not_empty()
	assert_int(again.world.links.size()).is_equal(2)
	# the template's "start" entrance, plus the passage's arrival
	assert_int(again.entrances(&"east-room").size()).is_equal(2)
	again.unlink(&"west-room", 0)
	assert_array(again.target(&"west-room", 0)).is_empty()
	again.free_rooms()


func test_valid_ids() -> void:
	assert_bool(WorldModel.valid_id("death-canyon-3")).is_true()
	assert_bool(WorldModel.valid_id("Death Canyon")).is_false()
	assert_bool(WorldModel.valid_id("")).is_false()


func test_side_panel_edits() -> void:
	var m: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	m.load_all()
	m.new_room(&"west-room", Vector2(0, 0))
	m.new_room(&"east-room", Vector2(400, 0))
	m.add_passage(&"west-room", &"east-room")
	# Renaming an entrance: the exit that led to it follows.
	var es: Array[Entrance] = m.entrances(&"east-room")
	var i: int = es.map(func(e: Entrance) -> StringName: return e.id).find(&"from-west-room")
	m.rename_entrance(&"east-room", i, &"gate")
	assert_str(String(m.exits(&"west-room")[0].at)).is_equal("gate")
	# An edge exit made a door keeps its place, 80 × 140; back to an edge, it snaps to the edge.
	m.set_door(&"west-room", 0, true)
	var x: Exit = m.exits(&"west-room")[0]
	assert_bool(x.door).is_true()
	assert_that(x.size).is_equal(Vector2(80, 140))
	m.set_door(&"west-room", 0, false)
	assert_float(m.exits(&"west-room")[0].position.x).is_equal(2380.0)
	# Pointing an exit somewhere else, and the room's own settings.
	m.set_target(&"west-room", 0, &"west-room", &"start")
	assert_array(m.target(&"west-room", 0)).is_equal([&"west-room", 0])
	m.set_room(&"west-room", "West", Vector2(3000, 1000), 600.0)
	assert_that(m.room(&"west-room").size).is_equal(Vector2(3000, 1000))
	m.set_color(&"west-room", Color.RED)
	assert_that(m.color_of(&"west-room")).is_equal(Color.RED)
	m.free_rooms()


func test_moving_doors() -> void:
	var m: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	m.load_all()
	m.new_room(&"west-room", Vector2(0, 0))
	m.new_room(&"east-room", Vector2(0, 300))  # below: a door-less edge passage on the bottom edge
	m.add_passage(&"west-room", &"east-room")
	var edge: Exit = m.exits(&"west-room")[0]
	var y0: float = edge.position.y
	m.move_exit(&"west-room", 0, edge.position + Vector2(300, 500))  # an edge exit slides along its edge
	assert_float(edge.position.y).is_equal(y0)
	assert_float(edge.position.x).is_greater(0.0)
	# A door moves anywhere inside, and its arrival point comes along.
	m.set_door(&"west-room", 0, true)
	var door: Exit = m.exits(&"west-room")[0]
	var arrive: Entrance = m.arrival_for(&"west-room", 0)
	assert_object(arrive).is_not_null()
	var a0: Vector2 = arrive.position
	var d: Vector2 = m.move_exit(&"west-room", 0, door.position + Vector2(-200, -300))
	assert_that(arrive.position).is_equal(a0 + d)
	m.move_exit(&"west-room", 0, Vector2(-999, -999))  # kept inside the room
	assert_that(door.position).is_equal(Vector2.ZERO)
	m.move_entrance(&"east-room", 0, Vector2(99999, 50))
	assert_float(m.entrances(&"east-room")[0].position.x).is_equal(2400.0)
	m.free_rooms()


func test_category_survives_save() -> void:
	var m: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	m.load_all()
	m.new_room(&"calm-room", Vector2(0, 0))
	assert_int(m.category_of(&"calm-room")).is_equal(Area.Category.NORMAL)  # new rooms start normal
	assert_array(m.save()).is_empty()
	m.set_category(&"calm-room", Area.Category.PEACEFUL)
	assert_bool(m.dirty.has(&"calm-room")).is_true()
	assert_array(m.save()).is_empty()
	m.free_rooms()

	var again: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	again.load_all()
	assert_int(again.category_of(&"calm-room")).is_equal(Area.Category.PEACEFUL)
	again.set_category(&"calm-room", Area.Category.PEACEFUL)  # no change: not dirty
	assert_bool(again.dirty.has(&"calm-room")).is_false()
	again.free_rooms()


func test_resize_snaps_and_keeps_contents() -> void:  # the map's resize handles
	var m: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	m.load_all()
	m.new_room(&"west-room", Vector2(0, 0))
	m.add_exit(&"west-room")
	var before: Vector2 = m.exits(&"west-room")[0].position
	m.resize(&"west-room", Vector2(3149, 1251))
	assert_that(m.room(&"west-room").size).is_equal(Vector2(3100, 1300))
	assert_that(m.exits(&"west-room")[0].position).is_equal(before)  # nothing inside moves
	m.resize(&"west-room", Vector2(40, 40))
	assert_that(m.room(&"west-room").size).is_equal(Vector2(200, 200))
	assert_bool(m.dirty.has(&"west-room")).is_true()
	m.free_rooms()
