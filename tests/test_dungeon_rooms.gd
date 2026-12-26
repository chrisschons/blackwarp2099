extends GdUnitTestSuite
## The dungeon's rooms (plans/dungeons.md DG2): every scene matches its entry in content/dungeon.tres,
## is walled in except at its doors, and can be flown through from any door to any other.

const RADIUS: float = 14.0  ## (the player's body is 6)
const GRID: float = 20.0
## Off whole pixels: Geometry2D can misjudge a point level with a corner.
const OFF: Vector2 = Vector2(0.37, 0.41)


func _room(def: DungeonRoomDef) -> Area:
	return (load(DungeonRun.scene_path(def.id)) as PackedScene).instantiate()


## Its solid shapes, with every plug in or out.
func _solids(room: Area, plugs: bool) -> Solids:
	var out: Solids = Solids.new()
	for n: Node in room.find_children("*", "AreaShape"):
		var s: AreaShape = n
		if s.solid and (plugs or not s.get_parent() is DungeonDoor):
			out.add((_place(s, room)) * s.polygon)
	out.bake(room.size)
	return out


## A node's place in the room (it isn't in the tree, so no global positions).
func _place(n: Node2D, room: Area) -> Transform2D:
	var t: Transform2D = n.transform
	var p: Node = n.get_parent()
	while p != room:
		if p is Node2D:
			t = (p as Node2D).transform * t
		p = p.get_parent()
	return t


func _clear(solids: Solids, p: Vector2) -> bool:
	if solids.has_point_fast(p):
		return false
	for i: int in 8:
		if solids.has_point_fast(p + Vector2.from_angle(TAU * i / 8.0) * RADIUS):
			return false
	return true


## Every grid point something RADIUS big can fly to from `from`.
func _reach(solids: Solids, from: Vector2, size: Vector2) -> Dictionary:
	var start: Vector2i = Vector2i((from / GRID).round())
	var seen: Dictionary = { start: true }
	var todo: Array[Vector2i] = [start]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + step
			if not seen.has(n) and Rect2(Vector2.ZERO, size).has_point(Vector2(n) * GRID) and _clear(solids, Vector2(n) * GRID):
				seen[n] = true
				todo.append(n)
	return seen


func test_rooms_match_the_list() -> void:
	for def: DungeonRoomDef in DungeonDef.main().rooms:
		var room: Area = _room(def)
		assert_str(String(room.id)).is_equal(DungeonRun.ID_PREFIX + String(def.id))
		assert_vector(room.size).is_equal(def.size())
		var found: PackedStringArray = []
		for n: Node in room.find_children("*", "DungeonDoor"):
			var d: DungeonDoor = n
			found.append(d.door)
			assert_vector(_place(d, room).origin).override_failure_message("%s %s is out of place" % [def.id, d.door]) \
				.is_equal(DungeonDoor.place_in(def, d.door))
			assert_object(room.entrance(StringName(d.door))).is_same(d.get_node("Entrance"))
			assert_bool((d.get_node("Plug") as AreaShape).solid).is_true()
		found.sort()
		var want: PackedStringArray = def.doors.duplicate()
		want.sort()
		assert_array(found).is_equal(want)
		room.free()


func test_the_entry_has_a_start() -> void:
	var room: Area = _room(DungeonDef.main().of_kind(DungeonRoomDef.Kind.ENTRY)[0])
	assert_str(String(room.entrance(StringName(DungeonRun.START)).id)).is_equal(DungeonRun.START)
	room.free()


func test_walls_all_round() -> void:  # with every plug in, nothing on the edge is open
	for def: DungeonRoomDef in DungeonDef.main().rooms:
		var room: Area = _room(def)
		var solids: Solids = _solids(room, true)
		var holes: PackedVector2Array = []
		for x: int in range(4, int(room.size.x), 8):
			for y: float in [4.0, 28.0, room.size.y - 28.0, room.size.y - 4.0]:
				if not solids.has_point(Vector2(x, y) + OFF):
					holes.append(Vector2(x, y))
		for y: int in range(4, int(room.size.y), 8):
			for x: float in [4.0, 28.0, room.size.x - 28.0, room.size.x - 4.0]:
				if not solids.has_point(Vector2(x, y) + OFF):
					holes.append(Vector2(x, y))
		assert_array(Array(holes)).override_failure_message("%s is open at %s" % [def.id, holes]).is_empty()
		room.free()


func test_every_door_reaches_every_other() -> void:
	for def: DungeonRoomDef in DungeonDef.main().rooms:
		var room: Area = _room(def)
		var solids: Solids = _solids(room, false)
		var goals: Dictionary = {}  # name → a spot
		for n: Node in room.find_children("*", "DungeonDoor"):
			var d: DungeonDoor = n
			goals[d.door + " zone"] = d.position - Vector2(DungeonRoomDef.STEP[DungeonRoomDef.side(d.door)]) * 24.0
			goals[d.door + " entrance"] = d.position + (d.get_node("Entrance") as Entrance).position
		if room.entrance(&"start").id == &"start":
			goals["start"] = room.entrance(&"start").position
		var seen: Dictionary = _reach(solids, goals.values()[1], room.size)
		for g: String in goals:
			assert_bool(seen.has(Vector2i(((goals[g] as Vector2) / GRID).round()))).override_failure_message(
				"%s: can't get to %s" % [def.id, g]).is_true()
		room.free()


func test_arriving_is_clear_of_the_door() -> void:  # or you'd go straight back
	for def: DungeonRoomDef in DungeonDef.main().rooms:
		var room: Area = _room(def)
		for n: Node in room.find_children("*", "DungeonDoor"):
			var d: DungeonDoor = n
			assert_bool(d.zone().grow(20.0).has_point((d.get_node("Entrance") as Entrance).position)).is_false()
		room.free()
