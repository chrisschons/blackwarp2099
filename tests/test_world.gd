extends GdUnitTestSuite
## The world: where a game starts; the depth maths.


func test_start_room_falls_back() -> void:  # an old save naming a gone room lands at the start
	var w: WorldDef = WorldDef.new()
	assert_str(String(Rooms.start_room(w, &"bedroom"))).is_equal("")  # no rooms: none
	w.order = [&"a", &"b"]
	assert_str(String(Rooms.start_room(w, &"bedroom"))).is_equal("a")  # no start: the first
	w.start = &"b"
	assert_str(String(Rooms.start_room(w, &"bedroom"))).is_equal("b")
	assert_str(String(Rooms.start_room(w, &"a"))).is_equal("a")  # the saved room, if it's there


func test_depth_scale() -> void:  # layers.js depthScale: behind shrinks, in front grows
	assert_float(DepthLayer.depth_scale(0.0, 200.0)).is_equal(1.0)
	assert_float(DepthLayer.depth_scale(72.0, 200.0)).is_equal_approx(200.0 / 272.0, 0.0001)
	assert_float(DepthLayer.depth_scale(-72.0, 200.0)).is_equal_approx(200.0 / 128.0, 0.0001)
	assert_float(DepthLayer.depth_scale(-500.0, 200.0)).is_equal(200.0)  # never divides by < 1


func test_air_blend() -> void:  # atmosphere.js blendLook
	var a: Dictionary = { "fog": Color.RED, "amount": 0.5, "grey": 0.0, "darken": 0.0 }
	var b: Dictionary = { "fog": Color.BLUE, "amount": 0.5, "grey": 1.0, "darken": 0.4 }
	var m: Dictionary = AtmosphereDef.blend(a, b, 0.5)
	assert_float(m.amount).is_equal_approx(0.5, 0.0001)
	assert_float(m.grey).is_equal_approx(0.5, 0.0001)
	assert_float(m.darken).is_equal_approx(0.2, 0.0001)
	assert_float((m.fog as Color).r).is_equal_approx(0.5, 0.0001)
	assert_that(AtmosphereDef.blend(a, b, 0.0)).is_equal(a)
	assert_that(AtmosphereDef.blend(a, b, 1.0)).is_equal(b)


func _room_with_once_enemy() -> Room:
	var room: Room = Room.new()
	room.id = &"test-once"
	var e: Enemy = Enemy.new()
	e.name = "Dummy0"
	e.def = load("res://content/enemies/dummy.tres")
	e.once = true
	room.add_child(e)
	return room


func test_once_enemy_stays_dead() -> void:
	var saved: Dictionary = Progress.cleared.duplicate(true)
	Progress.cleared.erase("test-once")
	var room: Room = _room_with_once_enemy()
	add_child(room)
	var e: Enemy = room.get_node("Dummy0")
	e.die()
	assert_array(Progress.cleared.get("test-once", [])).contains(["Dummy0"])
	room.free()
	var again: Room = _room_with_once_enemy()  # the room loads again: it isn't there
	add_child(again)
	await get_tree().process_frame
	assert_object(again.get_node_or_null("Dummy0")).is_null()
	again.free()
	Progress.cleared = saved
