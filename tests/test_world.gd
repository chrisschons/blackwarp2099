extends GdUnitTestSuite
## The world: where a game starts; the depth maths.


func _pieces(id: StringName) -> Dictionary:
	var a: Node = (load(WorldDef.scene_path(id)) as PackedScene).instantiate()
	var out: Dictionary = { "id": a.get(&"id"), "entrances": [], "exits": [] }
	for e: Node in a.find_children("*", "Entrance"):
		out.entrances.append((e as Entrance).id)
	for x: Node in a.find_children("*", "Exit"):
		out.exits.append({ "to": (x as Exit).to, "at": (x as Exit).at })
	a.free()
	return out


func test_every_area_loads_with_an_entrance() -> void:
	var w: WorldDef = WorldDef.load_world()
	assert_bool(w.has_room(w.start)).is_true()
	for id: StringName in w.order:
		var p: Dictionary = _pieces(id)
		assert_str(String(p.id)).is_equal(String(id))
		assert_bool(p.entrances.is_empty()).override_failure_message("%s has no entrance" % id).is_false()


func test_every_exit_leads_somewhere_and_back() -> void:
	var w: WorldDef = WorldDef.load_world()
	for l: Dictionary in w.links:
		assert_bool(w.has_room(l.to)).override_failure_message("%s → %s: no such area" % [l.room, l.to]).is_true()
		var there: Dictionary = _pieces(l.to)
		assert_bool(there.entrances.has(l.at)).override_failure_message("%s → %s: no entrance %s" % [l.room, l.to, l.at]).is_true()
		var back: bool = there.exits.any(func(x: Dictionary) -> bool: return x.to == l.room)
		assert_bool(back).override_failure_message("%s → %s: no way back" % [l.room, l.to]).is_true()


func test_start_room_falls_back() -> void:  # an old save naming a gone room lands at the start
	var w: WorldDef = WorldDef.new()
	assert_str(String(Areas.start_room(w, &"bedroom"))).is_equal("")  # no rooms: none
	w.order = [&"a", &"b"]
	assert_str(String(Areas.start_room(w, &"bedroom"))).is_equal("a")  # no start: the first
	w.start = &"b"
	assert_str(String(Areas.start_room(w, &"bedroom"))).is_equal("b")
	assert_str(String(Areas.start_room(w, &"a"))).is_equal("a")  # the saved room, if it's there


func test_depth_scale() -> void:  # layers.js depthScale: behind shrinks, in front grows
	assert_float(DepthLayer.depth_scale(0.0, 200.0)).is_equal(1.0)
	assert_float(DepthLayer.depth_scale(72.0, 200.0)).is_equal_approx(200.0 / 272.0, 0.0001)
	assert_float(DepthLayer.depth_scale(-72.0, 200.0)).is_equal_approx(200.0 / 128.0, 0.0001)
	assert_float(DepthLayer.depth_scale(-500.0, 200.0)).is_equal(200.0)  # never divides by < 1


func _room_with_once_enemy() -> Area:
	var room: Area = Area.new()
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
	var room: Area = _room_with_once_enemy()
	add_child(room)
	var e: Enemy = room.get_node("Dummy0")
	e.die()
	assert_array(Progress.cleared.get("test-once", [])).contains(["Dummy0"])
	room.free()
	var again: Area = _room_with_once_enemy()  # the room loads again: it isn't there
	add_child(again)
	await get_tree().process_frame
	assert_object(again.get_node_or_null("Dummy0")).is_null()
	again.free()
	Progress.cleared = saved


func test_locked_camera_sits_in_the_middle() -> void:  # a room: one screen, no follow
	assert_vector(preload("res://game/camera.gd").locked_at(Vector2(960, 540))).is_equal(Vector2(480, 270))
