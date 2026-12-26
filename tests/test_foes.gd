extends GdUnitTestSuite
## The dungeon's enemies (plans/dungeons.md DG4c): sizes, shields only a heavy breaks, and the ones that come
## apart. Their looks and moves are Chris's to judge; these are the rules.

const DIR: String = "res://content/enemies/"


func _put(id: String) -> Enemy:
	var room: Area = Area.new()
	add_child(room)
	auto_free(room)
	var combat: Combat = Combat.new()
	auto_free(combat)
	var e: Enemy = Enemy.new()
	e.def = load(DIR + id + ".tres")
	e.respawns = false
	room.add_child(e)
	e.set_physics_process(false)
	return e


func test_nothing_is_smaller_than_the_darter() -> void:
	var least: float = (load(DIR + "darter.tres") as EnemyDef).radius
	for f: DungeonFoe in DungeonDef.main().foes:
		assert_float(f.enemy.radius).is_greater_equal(least)
		for key: String in ["breaks_into", "lets_out"]:
			var piece: EnemyDef = f.enemy.brain.get(key) as EnemyDef if f.enemy.brain != null else null
			if piece != null:
				assert_float(piece.radius).is_greater_equal(least)


func test_a_carried_shield_covers_its_front() -> void:
	assert_bool(FoeKit.covers(Vector2.RIGHT, 1.1, Vector2.LEFT)).is_true()  # a shot going left, into it
	assert_bool(FoeKit.covers(Vector2.RIGHT, 1.1, Vector2.RIGHT)).is_false()  # in the back
	assert_bool(FoeKit.covers(Vector2.RIGHT, 1.1, Vector2.DOWN)).is_false()  # from above
	assert_bool(FoeKit.covers(Vector2.ZERO, PI, Vector2.RIGHT)).is_true()  # all round


func test_a_beam_stops_at_terrain() -> void:
	var s: Solids = Solids.new()
	s.add(PackedVector2Array([Vector2(300, 0), Vector2(400, 0), Vector2(400, 400), Vector2(300, 400)]))
	assert_float(FoeKit.beam_length(s, Vector2(100, 200), Vector2.RIGHT, 1000.0)).is_between(195.0, 210.0)
	assert_float(FoeKit.beam_length(s, Vector2(100, 200), Vector2.LEFT, 1000.0)).is_equal(1000.0)


func test_the_floor_from_above_and_from_inside() -> void:
	var s: Solids = Solids.new()
	s.add(PackedVector2Array([Vector2(0, 300), Vector2(400, 300), Vector2(400, 500), Vector2(0, 500)]))
	assert_float(FoeKit.floor_y(s, Vector2(200, 100), 400.0)).is_between(298.0, 302.0)
	assert_float(FoeKit.floor_y(s, Vector2(200, 360), 400.0)).is_between(298.0, 302.0)
	assert_bool(is_nan(FoeKit.floor_y(s, Vector2(200, 100), 50.0))).is_true()


func test_a_part_is_hit_like_the_body() -> void:
	var e: Enemy = _put("wyrm")
	e.parts = [Vector2(500, 0)]
	e.part_radius = [10.0]
	assert_vector(e.nearest_part(Vector2(480, 0))).is_equal(Vector3(500, 0, 10))
	assert_vector(e.nearest_part(Vector2(10, 0))).is_equal(Vector3(0, 0, e.def.radius))


func test_crowds_thin_the_effects() -> void:
	assert_float(Fx.crowd_share(0)).is_equal(1.0)
	assert_float(Fx.crowd_share(Fx.CAP_OVER)).is_equal_approx(Fx.CROWD_LEAST, 0.001)
	assert_float(Fx.crowd_share(450)).is_less(1.0)


func test_walkers_slide_off_cliffs() -> void:
	var s: Solids = Solids.new()
	s.add(PackedVector2Array([Vector2(100, 300), Vector2(300, 300), Vector2(400, 700), Vector2(0, 700)]))
	assert_float(FoeKit.slide(s, Vector2(200, 300))).is_equal(0.0)
	assert_float(FoeKit.slide(s, Vector2(50, 500))).is_equal(-1.0)
	assert_float(FoeKit.slide(s, Vector2(350, 500))).is_equal(1.0)
