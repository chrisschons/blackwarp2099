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
	assert_that(e.exit).is_equal(Rect2(2200, 200, 200, 800))  # the whole right edge, 200 deep, 200 from the corners
	assert_that(e.entrance).is_equal(Vector2(2100, 600))  # just past the band
	assert_int(e.face).is_equal(-1)  # facing in
	var top: Dictionary = WorldModel.place_end(Vector2(2400, 1200), Vector2(1200, 10))
	assert_that(top.exit).is_equal(Rect2(200, 0, 2000, 200))
	assert_that(top.entrance).is_equal(Vector2(1200, 300))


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
	assert_float(out[0].position.x).is_equal(2200.0)  # the right edge (200 deep)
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


func test_hyphenated_file_name_is_followed() -> void:
	var m: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	m.load_all()
	m.new_room(&"west-room", Vector2(0, 0))
	m.new_room(&"east-room", Vector2(400, 50))
	m.save()
	m.free_rooms()
	DirAccess.rename_absolute(DIR + "east_room.tscn", DIR + "far-room.tscn")

	var again: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	again.load_all()
	assert_array(again.missing).is_empty()
	assert_array(again.ids()).contains_exactly([&"west-room", &"far-room"])
	assert_bool(FileAccess.file_exists(DIR + "far_room.tscn")).is_true()
	assert_bool(FileAccess.file_exists(DIR + "far-room.tscn")).is_false()
	again.free_rooms()


func test_renamed_file_keeps_its_place() -> void:
	var m: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	m.load_all()
	m.new_room(&"west-room", Vector2(0, 0))
	m.new_room(&"east-room", Vector2(400, 50))
	m.add_passage(&"west-room", &"east-room")
	m.world.start = &"east-room"
	m.save()
	m.free_rooms()
	DirAccess.rename_absolute(DIR + "east_room.tscn", DIR + "far_room.tscn")

	var again: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	again.load_all()
	assert_array(again.missing).is_empty()
	assert_str(String(again.renamed.get(&"east-room", &""))).is_equal("far-room")
	assert_array(again.ids()).contains_exactly([&"west-room", &"far-room"])
	assert_vector(again.world.positions[&"far-room"]).is_equal(Vector2(400, 50))
	assert_str(String(again.world.start)).is_equal("far-room")
	assert_str(String(again.room(&"far-room").id)).is_equal("far-room")
	assert_str(String(again.exits(&"west-room")[0].to)).is_equal("far-room")
	var names: Array = again.entrances(&"west-room").map(func(e: Entrance) -> StringName: return e.id)
	assert_array(names).contains([&"from-far-room"]).not_contains([&"from-east-room"])
	assert_str(String(again.exits(&"far-room")[0].at)).is_equal("from-far-room")
	again.save()
	assert_int(again.world.links.filter(func(l: Dictionary) -> bool: return l.to == &"far-room").size()).is_equal(1)
	again.free_rooms()


func test_add_existing_scene() -> void:
	var m: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	m.load_all()
	assert_int(AreaTools.save(AreaTools.from_template(&"loose"), DIR + "stray_room.tscn", false)).is_equal(OK)
	assert_array(m.unlisted().keys()).contains_exactly([&"stray-room"])
	var r: Area = m.add_existing(&"stray-room", Vector2(10, 20))
	assert_str(String(r.id)).is_equal("stray-room")  # its root id follows the file name
	assert_array(m.unlisted().keys()).is_empty()
	m.save()
	m.free_rooms()
	var again: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	again.load_all()
	assert_array(again.ids()).contains_exactly([&"stray-room"])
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
	assert_that(m.exits(&"west-room")[0].position).is_equal(Vector2(2200, 200))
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
	m.move_exit(&"west-room", 0, edge.position + Vector2(300, 50))  # an edge exit stays filling its edge
	assert_float(edge.position.y).is_equal(y0)
	assert_float(edge.position.x).is_equal(200.0)
	# A door moves anywhere inside, and its arrival point comes along.
	m.set_door(&"west-room", 0, true)
	var door: Exit = m.exits(&"west-room")[0]
	var arrive: Entrance = m.arrival_for(&"west-room", 0)
	assert_object(arrive).is_not_null()
	var a0: Vector2 = arrive.position
	var d: Vector2 = m.move_exit(&"west-room", 0, door.position + Vector2(-200, -300))
	assert_that(arrive.position).is_equal(a0 + d)
	assert_bool(m.out_of_bounds(&"west-room", 0)).is_false()
	m.move_exit(&"west-room", 0, Vector2(-999, -999))  # a door may leave its room (shown red)
	assert_that(door.position).is_equal(Vector2(-999, -999))
	assert_bool(m.out_of_bounds(&"west-room", 0)).is_true()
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


func test_edge_exits_fill_their_edge() -> void:
	var s: Vector2 = Vector2(2400, 1200)
	assert_that(WorldModel.fit_edge(s, "left")).is_equal(Rect2(0, 200, 200, 800))
	assert_that(WorldModel.fit_edge(s, "right")).is_equal(Rect2(2200, 200, 200, 800))
	assert_that(WorldModel.fit_edge(s, "top")).is_equal(Rect2(200, 0, 2000, 200))
	assert_that(WorldModel.fit_edge(s, "bottom")).is_equal(Rect2(200, 1000, 2000, 200))
	assert_that(WorldModel.fit_edge(Vector2(400, 400), "left")).is_equal(Rect2(0, 100, 100, 200))  # small: a quarter
	var m: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	m.load_all()
	m.new_room(&"west-room", Vector2(0, 0))
	m.new_room(&"east-room", Vector2(400, 0))
	m.add_passage(&"west-room", &"east-room")  # right edge of west-room
	var arrive: Entrance = m.arrival_for(&"west-room", 0)
	var ax: float = arrive.position.x
	m.resize(&"west-room", Vector2(3000, 1600))  # stays fitted; its arrival follows the right edge
	assert_that(m.exits(&"west-room")[0].position).is_equal(Vector2(2800, 200))
	assert_that(m.exits(&"west-room")[0].size).is_equal(Vector2(200, 1200))
	assert_float(arrive.position.x).is_equal(ax + 600.0)
	m.move_edge(&"west-room", 0, Vector2(1500, 1590))  # dragged to the bottom: fills it, arrival above it
	assert_str(m.edge_side(&"west-room", 0)).is_equal("bottom")
	assert_that(m.exits(&"west-room")[0].position).is_equal(Vector2(200, 1400))
	assert_that(arrive.position).is_equal(Vector2(1500, 1300))
	m.free_rooms()


func test_old_edge_exits_are_fitted_on_load() -> void:
	var m: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	m.load_all()
	m.new_room(&"west-room", Vector2(0, 0))
	m._add_exit(&"west-room", Rect2(0, 500, 20, 300), false, &"", &"")  # the old 20-thick band
	m.save()
	m.free_rooms()
	var again: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	again.load_all()
	assert_int(again.fitted).is_equal(1)
	assert_that(again.exits(&"west-room")[0].position).is_equal(Vector2(0, 200))
	assert_bool(again.dirty.has(&"west-room")).is_true()
	assert_str(again.undo()).is_equal("Fit edge exits")
	assert_that(again.exits(&"west-room")[0].size).is_equal(Vector2(20, 300))
	again.free_rooms()


func test_draw_connections_and_delete_them() -> void:
	var m: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	m.load_all()
	m.new_room(&"west-room", Vector2(0, 0))
	m.new_room(&"east-room", Vector2(400, 0))
	var es0: int = m.entrances(&"east-room").size()
	var d: Exit = m.connect_doors(&"west-room", Vector2(1000, 600), &"east-room", Vector2(300, 700))
	assert_bool(d.door).is_true()
	assert_that(d.position + d.size / 2.0).is_equal(Vector2(1000, 600))
	assert_str(String(d.to)).is_equal("east-room")
	assert_int(m.way_back(&"west-room", m.exits(&"west-room").find(d))).is_equal(0)
	assert_int(m.entrances(&"east-room").size()).is_equal(es0 + 1)
	# Edges: the nearest edge of each, filled.
	var r: Dictionary = m.connect_edges(&"west-room", Vector2(2350, 300), &"east-room", Vector2(30, 900))
	assert_int(r.replaced).is_equal(0)
	assert_that((r.exit as Exit).position).is_equal(Vector2(2200, 200))
	var back: Exit = m.exits(&"east-room")[m.way_back(&"west-room", m.exits(&"west-room").find(r.exit))]
	assert_that(back.position).is_equal(Vector2(0, 200))
	# Again on the same edge: the old connection there goes.
	var r2: Dictionary = m.connect_edges(&"west-room", Vector2(2390, 600), &"east-room", Vector2(1200, 10))
	assert_int(r2.replaced).is_equal(1)
	assert_int(m.exits(&"west-room").size()).is_equal(2)
	assert_int(m.exits(&"east-room").size()).is_equal(2)
	# Deleting a connection removes both ends and the arrivals made for it.
	m.remove_connection(&"west-room", m.exits(&"west-room").find(d))
	assert_int(m.exits(&"west-room").size()).is_equal(1)
	assert_int(m.exits(&"east-room").size()).is_equal(1)
	assert_int(m.entrances(&"east-room").size()).is_equal(es0 + 1)  # only the edge's arrival is left
	# A door to its own room isn't its own way back.
	var self_door: Exit = m.connect_doors(&"west-room", Vector2(500, 500), &"west-room", Vector2(1500, 500))
	var si: int = m.exits(&"west-room").find(self_door)
	assert_int(m.way_back(&"west-room", si)).is_not_equal(si)
	m.free_rooms()


func test_undo_and_redo() -> void:
	var m: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	m.load_all()
	assert_str(m.undo()).is_equal("")  # nothing yet (the load step changed nothing)
	m.checkpoint("New area")
	m.new_room(&"west-room", Vector2(0, 0))
	m.checkpoint("New area")
	m.new_room(&"east-room", Vector2(400, 0))
	m.checkpoint("Add edge connection")
	m.connect_edges(&"west-room", Vector2(2350, 600), &"east-room", Vector2(30, 600))
	m.save()
	m.checkpoint("Move area")
	m.move(&"east-room", Vector2(900, 50))
	m.checkpoint("Colour", "color:west-room")
	m.set_color(&"west-room", Color.RED)
	m.checkpoint("Colour", "color:west-room")  # same merge key: one step
	m.set_color(&"west-room", Color.BLUE)
	m.checkpoint("Kind")  # a step that changes nothing is skipped by undo
	assert_str(m.undo()).is_equal("Colour")
	assert_that(m.color_of(&"west-room")).is_not_equal(Color.BLUE)
	assert_that(m.color_of(&"west-room")).is_not_equal(Color.RED)
	assert_bool(m.dirty.has(&"west-room")).is_false()  # back to just as saved
	assert_str(m.undo()).is_equal("Move area")
	assert_that(m.world.positions[&"east-room"]).is_equal(Vector2(400, 0))
	assert_str(m.undo()).is_equal("Add edge connection")
	assert_int(m.exits(&"west-room").size()).is_equal(0)
	assert_bool(m.dirty.has(&"west-room")).is_true()  # differs from what was saved
	assert_str(m.redo()).is_equal("Add edge connection")
	assert_int(m.exits(&"west-room").size()).is_equal(1)
	assert_str(String(m.exits(&"west-room")[0].to)).is_equal("east-room")
	assert_that(m.exits(&"west-room")[0].owner).is_equal(m.room(&"west-room"))
	m.undo()
	m.undo()  # the second area goes away...
	assert_array(m.ids()).contains_exactly([&"west-room"])
	assert_bool(m.dirty.has(&"east-room")).is_false()
	m.redo()  # ...and comes back
	assert_array(m.ids()).contains_exactly([&"west-room", &"east-room"])
	m.checkpoint("Add exit")  # a new edit drops the redo steps
	m.add_exit(&"west-room")
	assert_bool(m.can_redo()).is_false()
	m.free_rooms()


func test_map_tools() -> void:
	var m: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	m.load_all()
	m.new_room(&"west-room", Vector2(0, 0))
	m.new_room(&"east-room", Vector2(400, 0))
	var map: Control = auto_free(load("res://addons/world_editor/world_map.gd").new())
	map.model = m
	map.size = Vector2(1000, 600)
	add_child(map)
	map.zoom = 1.0
	map.pan = Vector2(50, 50)
	map.tool = "door"
	_drag(map, Vector2(150, 110), Vector2(500, 110))  # west-room (0..240) to east-room (400..640)
	assert_int(m.exits(&"west-room").size()).is_equal(1)
	assert_bool(m.exits(&"west-room")[0].door).is_true()
	assert_int(m.exits(&"east-room").size()).is_equal(1)
	_drag(map, Vector2(150, 110), Vector2(900, 500))  # dropped on nothing: no connection
	assert_int(m.exits(&"west-room").size()).is_equal(1)
	map.tool = "edge"
	_drag(map, Vector2(285, 110), Vector2(455, 110))
	assert_bool(m.exits(&"west-room")[1].door).is_false()
	assert_str(m.edge_side(&"east-room", 1)).is_equal("left")
	map.queue_redraw()
	await await_idle_frame()
	# The curve and the nodes can be picked; Delete removes the connection both ways.
	map.tool = "select"
	var node: Vector2 = map.exit_node_screen(&"west-room", 0)
	assert_dict(map.piece_at(node)).is_equal({ "id": &"west-room", "kind": "exit", "i": 0 })
	_drag(map, node, node + Vector2(500, 0))  # dragged out of its area: it may go, shown red
	assert_bool(m.out_of_bounds(&"west-room", 0)).is_true()
	var del: InputEventKey = InputEventKey.new()
	del.keycode = KEY_DELETE
	del.pressed = true
	map._gui_input(del)
	assert_int(m.exits(&"west-room").size()).is_equal(1)
	assert_int(m.exits(&"east-room").size()).is_equal(1)
	m.undo()
	assert_int(m.exits(&"west-room").size()).is_equal(2)
	m.free_rooms()


func _drag(map: Control, from: Vector2, to: Vector2) -> void:
	var down: InputEventMouseButton = InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = from
	map._gui_input(down)
	for n: int in 5:
		var mv: InputEventMouseMotion = InputEventMouseMotion.new()
		mv.position = from.lerp(to, (n + 1) / 5.0)
		map._gui_input(mv)
	var up: InputEventMouseButton = InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = to
	map._gui_input(up)


func test_default_entrance() -> void:
	var m: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	m.load_all()
	m.new_room(&"west-room", Vector2(0, 0))
	var second: Entrance = m.add_entrance(&"west-room")
	assert_int(m.default_entrance(&"west-room")).is_equal(0)  # none set: the first
	m.checkpoint("Default start")
	m.set_default_entrance(&"west-room", 1)
	assert_int(m.default_entrance(&"west-room")).is_equal(1)
	assert_object(m.room(&"west-room").entrance(&"")).is_same(second)  # the game arrives there too
	assert_object(m.room(&"west-room").entrance(&"gone")).is_same(second)
	m.rename_entrance(&"west-room", 1, &"gate")  # renaming keeps it the default
	assert_str(String(m.room(&"west-room").default_entrance)).is_equal("gate")
	m.undo()
	assert_int(m.default_entrance(&"west-room")).is_equal(0)
	m.redo()
	m.remove_entrance(&"west-room", 1)  # the default removed: back to the first
	assert_int(m.default_entrance(&"west-room")).is_equal(0)
	assert_str(String(m.room(&"west-room").default_entrance)).is_equal("")
	m.free_rooms()


func test_area_tool_makes_an_untitled_area() -> void:
	var m: WorldModel = WorldModel.new(DIR + "world.tres", DIR)
	m.load_all()
	var map: Control = auto_free(load("res://addons/world_editor/world_map.gd").new())
	map.model = m
	map.size = Vector2(1000, 600)
	add_child(map)
	map.zoom = 1.0
	map.tool = "area"
	_drag(map, Vector2(300, 200), Vector2(100, 50))  # any direction: 200 × 150 on the map
	assert_array(m.ids()).contains_exactly([&"untitled-area-1"])
	assert_that(m.world.positions[&"untitled-area-1"]).is_equal(Vector2(100, 50))
	assert_that(m.room(&"untitled-area-1").size).is_equal(Vector2(2000, 1500))
	assert_bool(FileAccess.file_exists(m.scene_path(&"untitled-area-1"))).is_false()  # not until Save
	_drag(map, Vector2(500, 300), Vector2(505, 302))  # a tiny box: the smallest area
	assert_that(m.room(&"untitled-area-2").size).is_equal(Vector2(200, 200))
	m.undo()
	assert_array(m.ids()).contains_exactly([&"untitled-area-1"])
	m.free_rooms()
