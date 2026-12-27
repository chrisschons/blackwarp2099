extends GdUnitTestSuite
## Things to break in a dungeon's rooms (plans/dungeons.md, "Breakables"): where they go, and that
## breaking one isn't a kill.

const K = DungeonRoomDef.Kind

var _pack: Dictionary = {}  ## room id → { size, clear, solids }


## A room's terrain, with every passage open, and the places to keep free.
func _room(def: DungeonRoomDef) -> Dictionary:
	if not _pack.has(def.id):
		var room: Area = (load(DungeonRun.scene_path(def.id)) as PackedScene).instantiate()
		var solids: Solids = Solids.new()
		var clear: PackedVector2Array = []
		for n: Node in room.find_children("*", "Node2D"):
			var t: Transform2D = (n as Node2D).transform
			var p: Node = n.get_parent()
			while p != room:
				if p is Node2D:
					t = (p as Node2D).transform * t
				p = p.get_parent()
			if n is AreaShape and (n as AreaShape).solid and not n.get_parent() is DungeonDoor:
				solids.add(t * (n as AreaShape).polygon)
			elif n is DungeonDoor or (n is DungeonSpot and (n as DungeonSpot).kind != DungeonSpot.Kind.FOE):
				clear.append(t.origin)
		solids.bake(room.size)
		_pack[def.id] = { "size": room.size, "clear": clear, "solids": solids }
		room.free()
	return _pack[def.id]


func test_every_room_but_the_guardians_has_some_in_the_open() -> void:
	var def: DungeonDef = DungeonDef.main()
	var kinds: Dictionary = {}
	for s: int in 12:
		var l: DungeonLayout = DungeonLayout.make(def, s)
		for i: int in l.rooms.size():
			var here: DungeonRoomDef = l.rooms[i].def
			var r: Dictionary = _room(here)
			var made: Array[Dictionary] = DungeonFill.breakables(def, l, i, r.size, r.clear, r.solids)
			assert_bool(made.is_empty()).override_failure_message("%s, seed %d: %d" % [here.id, s, made.size()]).is_equal(here.kind == K.GUARDIAN)
			for m: Dictionary in made:
				kinds[m.def] = true
				assert_bool((r.solids as Solids).has_point(m.at)).is_false()
				for q: Vector2 in r.clear:
					assert_float(q.distance_to(m.at)).is_greater_equal(DungeonFill.BREAKABLES_CLEAR)
			assert_array(DungeonFill.breakables(def, l, i, r.size, r.clear, r.solids)).is_equal(made)  # the same seed, the same run
	assert_int(kinds.size()).is_equal(def.breakables.size())


func _breakable(kind: BreakableDef.Kind) -> Breakable:
	var b: Breakable = Breakable.new()
	b.def = DungeonDef.main().breakables.filter(func(d: BreakableDef) -> bool: return d.kind == kind)[0]
	return b


func test_breaking_one_drops_things_but_is_no_kill() -> void:
	var room: Node = auto_free((load("res://tests/scenes/test_area.tscn") as PackedScene).instantiate())
	add_child(room)
	await get_tree().process_frame
	var combat: Combat = Combat.current
	for e: Enemy in combat.enemies.duplicate():
		e.free()
	var b: Breakable = _breakable(BreakableDef.Kind.URN)
	b.position = combat.player.position + Vector2(300, 0)
	combat.player.get_parent().add_child(b)
	assert_object(combat.nearest_enemy(b.position)).is_null()
	assert_object(combat.nearest_target(b.position)).is_same(b)
	var kills: Array[int] = [0]
	var count: Callable = func(_s: HitSource, _e: Enemy) -> void: kills[0] += 1
	Events.kill.connect(count)
	Run.surge = 0.0
	var had: int = combat.pickups.count()
	combat.damage_enemy(b, 999.0, Vector2.RIGHT, 0.0)
	combat.damage_enemy(b, 999.0, Vector2.RIGHT, 0.0)  # (once only)
	Events.kill.disconnect(count)
	assert_int(kills[0]).is_equal(0)
	assert_bool(b.alive()).is_false()
	assert_int(combat.pickups.count() - had).is_equal(b.def.ink + (b.def.scrap if Tune.scrap_drops else 0))
	assert_float(Run.surge).is_greater(0.0)
	Run.surge = 0.0


func test_a_fire_pot_takes_the_next_ones_with_it() -> void:
	var room: Node = auto_free((load("res://tests/scenes/test_area.tscn") as PackedScene).instantiate())
	add_child(room)
	await get_tree().process_frame
	var combat: Combat = Combat.current
	var hp: int = combat.player.hp
	var row: Array[Breakable] = []
	for i: int in 3:
		var b: Breakable = _breakable(BreakableDef.Kind.FIRE_POT if i < 2 else BreakableDef.Kind.CRYSTALS)
		b.position = combat.player.position + Vector2(60 + i * 60, 0)
		combat.player.get_parent().add_child(b)
		row.append(b)
	var left: Array[int] = [3]
	for b: Breakable in row:
		b.broke.connect(func() -> void: left[0] -= 1)
	combat.damage_enemy(row[0], 999.0, Vector2.RIGHT, 0.0)
	assert_int(left[0]).is_equal(2)
	for i: int in 60:
		await get_tree().physics_frame
	assert_int(left[0]).is_equal(0)
	assert_int(combat.player.hp).is_equal(hp)


func test_broken_ones_stay_broken_until_the_next_dungeon() -> void:
	DungeonRun.def = DungeonDef.main()
	DungeonRun._set_dungeon(1)
	DungeonRun.room = 1
	DungeonRun.set_broken(3)
	assert_bool(DungeonRun.is_broken(3)).is_true()
	assert_bool(DungeonRun.is_broken(2)).is_false()
	DungeonRun.room = 2
	assert_bool(DungeonRun.is_broken(3)).is_false()
	DungeonRun._set_dungeon(2)
	DungeonRun.room = 1
	assert_bool(DungeonRun.is_broken(3)).is_false()
	DungeonRun.layout = null
	DungeonRun.number = 0
