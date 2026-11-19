extends GdUnitTestSuite
## The world's data (T5): every exit leads to a room that exists, to an entrance it has, and that
## room has a way back; every room scene loads and has an entrance; the depth maths.


func _pieces(room_id: StringName) -> Dictionary:
	var room: Node = (load(WorldDef.scene_path(room_id)) as PackedScene).instantiate()
	var out: Dictionary = { "id": room.get(&"id"), "entrances": [], "exits": [] }
	for e: Node in room.find_children("*", "Entrance"):
		out.entrances.append((e as Entrance).id)
	for x: Node in room.find_children("*", "Exit"):
		out.exits.append({ "to": (x as Exit).to, "at": (x as Exit).at })
	room.free()
	return out


func test_every_room_loads_with_an_entrance() -> void:
	var w: WorldDef = WorldDef.load_world()
	assert_int(w.order.size()).is_equal(21)
	for id: StringName in w.order:
		var p: Dictionary = _pieces(id)
		assert_str(String(p.id)).is_equal(String(id))
		assert_bool(p.entrances.is_empty()).override_failure_message("%s has no entrance" % id).is_false()


func test_every_exit_leads_somewhere_and_back() -> void:
	var w: WorldDef = WorldDef.load_world()
	assert_int(w.links.size()).is_equal(36)
	var cache: Dictionary = {}
	for l: Dictionary in w.links:
		assert_bool(w.has_room(l.to)).override_failure_message("%s → %s: no such room" % [l.room, l.to]).is_true()
		if not cache.has(l.to):
			cache[l.to] = _pieces(l.to)
		var there: Dictionary = cache[l.to]
		assert_bool(there.entrances.has(l.at)).override_failure_message("%s → %s: no entrance %s" % [l.room, l.to, l.at]).is_true()
		var back: bool = there.exits.any(func(x: Dictionary) -> bool: return x.to == l.room)
		assert_bool(back).override_failure_message("%s → %s: no way back" % [l.room, l.to]).is_true()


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
