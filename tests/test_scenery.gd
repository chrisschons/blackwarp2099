extends GdUnitTestSuite
## Scenery bits along terrain edges (areas/scenery/, SceneryEdge), snow drifts and the swamp's wanderers.

const SCENE: String = "res://tools/scenery_test/scenery_test.tscn"
const MORE: Array[String] = ["res://tools/scenery_test/scenery_test_2.tscn", "res://tools/scenery_test/scenery_test_3.tscn", "res://tools/scenery_test/scenery_test_4.tscn", "res://tools/scenery_test/scenery_test_5.tscn", "res://tools/scenery_test/scenery_test_6.tscn"]
## A block 400 × 200: floor on top, walls, ceiling underneath.
const BLOCK: PackedVector2Array = [Vector2(0, 0), Vector2(400, 0), Vector2(400, 200), Vector2(0, 200)]


func _bit(name: String, every: float = 40.0) -> SceneryBitDef:
	var d: SceneryBitDef = SceneryBitDef.new()
	d.name = name
	d.every = every
	return d


func _kits() -> Array[SceneryKit]:
	var out: Array[SceneryKit] = []
	for f: String in DirAccess.get_files_at(SceneryBitDef.CONTENT):
		if f.ends_with(".tres"):
			out.append(load(SceneryBitDef.CONTENT + f))
	return out


func test_facing() -> void:
	assert_int(SceneryPlan.facing(Vector2.UP)).is_equal(SceneryPlan.Facing.FLOOR)
	assert_int(SceneryPlan.facing(Vector2.DOWN)).is_equal(SceneryPlan.Facing.CEILING)
	assert_int(SceneryPlan.facing(Vector2.LEFT)).is_equal(SceneryPlan.Facing.WALL)


func test_bits_grow_only_where_they_may_whichever_way_the_outline_goes() -> void:
	var back: PackedVector2Array = BLOCK.duplicate()
	back.reverse()
	var hang: SceneryBitDef = _bit("hang")
	hang.on_floor = false
	hang.on_ceiling = true
	for line: PackedVector2Array in [BLOCK, back]:
		var up: Array[Dictionary] = SceneryPlan.grow(line, true, [_bit("a")], 3)
		assert_int(up.size()).is_greater(4)
		for g: Dictionary in up:
			assert_float((g.at as Vector2).y).is_equal_approx(0.0, 0.01)
			assert_float((g.normal as Vector2).y).is_less(-0.6)
		for g: Dictionary in SceneryPlan.grow(line, true, [hang], 3):
			assert_float((g.at as Vector2).y).is_equal_approx(200.0, 0.01)


func test_the_same_seed_grows_the_same_and_a_new_kind_moves_no_other() -> void:
	var a: SceneryBitDef = _bit("a")
	var spots: Callable = func(list: Array[Dictionary]) -> Array:
		return list.filter(func(g: Dictionary) -> bool: return g.def == a).map(func(g: Dictionary) -> Vector2: return g.at)
	var one: Array = spots.call(SceneryPlan.grow(BLOCK, true, [a], 5))
	assert_array(spots.call(SceneryPlan.grow(BLOCK, true, [a, _bit("b")], 5))).is_equal(one)
	assert_array(spots.call(SceneryPlan.grow(BLOCK, true, [a], 6))).is_not_equal(one)


func test_nothing_grows_into_other_terrain() -> void:
	var free: Callable = func(p: Vector2) -> bool: return p.x < 200.0
	for g: Dictionary in SceneryPlan.grow(BLOCK, true, [_bit("a", 20.0)], 1, 1.0, free):
		assert_float((g.at as Vector2).x).is_less(200.0)


func test_floors_run_left_to_right() -> void:
	var runs: Array[PackedVector2Array] = SceneryPlan.floors(BLOCK, true)
	assert_int(runs.size()).is_equal(1)
	assert_float(runs[0][0].x).is_less(runs[0][-1].x)


func test_which_row() -> void:
	var d: SceneryBitDef = _bit("a")
	d.behind = 0.5
	d.in_front = 0.2
	assert_int(SceneryPlan.row_for(d, 0.1)).is_equal(SceneryPlan.Row.FRONT)
	assert_int(SceneryPlan.row_for(d, 0.5)).is_equal(SceneryPlan.Row.BEHIND)
	assert_int(SceneryPlan.row_for(d, 0.9)).is_equal(SceneryPlan.Row.ON)


func test_a_picture_stands_on_its_root_or_hangs_from_it() -> void:
	var up: Rect2 = SceneryBit.picture_rect(Vector2(200, 400), 100.0, false)
	assert_vector(up.position).is_equal(Vector2(-25, -100))
	assert_vector(up.size).is_equal(Vector2(50, 100))
	assert_vector(SceneryBit.picture_rect(Vector2(200, 400), 100.0, true).position).is_equal(Vector2(-25, 0))


func test_no_picture_yet_means_none_found() -> void:
	assert_array(SceneryBitDef.find_art("nowhere/nothing")).is_empty()


func test_every_kit_has_its_bits() -> void:
	assert_int(_kits().size()).is_equal(42)
	for k: SceneryKit in _kits():
		assert_int(k.bits.size()).is_between(10, 20)
		for d: SceneryBitDef in k.bits:
			assert_object(d).is_not_null()
			assert_str(d.name).is_not_empty()
			assert_str(d.note).is_not_empty()
			assert_bool(d.on_floor or d.on_wall or d.on_ceiling).is_true()
			assert_int(d.placeholder(0).get_surface_count()).override_failure_message(d.id() + " draws nothing").is_equal(1)


func test_snow_is_cut_down_to_the_hole_and_no_deeper() -> void:
	var under: PackedFloat32Array = []
	var deep: PackedFloat32Array = []
	for i: int in 41:
		under.append(0.0)
		deep.append(50.0)
	var out: float = SnowDrift.cut(under, deep, Vector2(120, -40), 24.0)  # (its bottom is 16 above the ground)
	assert_float(deep[20]).is_equal_approx(16.0, 0.01)
	assert_float(deep[2]).is_equal(50.0)
	assert_float(out).is_greater(0.0)
	assert_float(SnowDrift.cut(under, deep, Vector2(120, -200), 24.0)).is_equal(0.0)


func test_steep_snow_slides_without_getting_lost() -> void:
	var under: PackedFloat32Array = []
	var deep: PackedFloat32Array = []
	for i: int in 41:
		under.append(0.0)
		deep.append(60.0 if i > 15 and i < 25 else 0.0)
	for i: int in 600:
		if not SnowDrift.slide(under, deep, 1.0):
			break
	var sum: float = 0.0
	for i: int in 41:
		sum += deep[i]
		if i > 0:
			assert_float(absf(deep[i] - deep[i - 1])).is_less(SnowDrift.STEP + 0.2)
	assert_float(sum).is_equal_approx(540.0, 0.5)


func test_ploughing_and_blasts_pile_snow_only_a_little_above_the_drift() -> void:
	for way: float in [1.0, -1.0, 0.0]:
		var drift: SnowDrift = auto_free(SnowDrift.new())
		drift.depth = 90.0
		add_child(drift)
		for k: int in 40:
			var x: float = 200.0 + way * k * 4.0
			var out: float = SnowDrift.cut(drift.ground, drift.snow, Vector2(x, -40), 26.0)
			drift.heap(x, 32.0, way, out * drift.pile)
			SnowDrift.slide(drift.ground, drift.snow, drift.steepest)
		var over: float = 0.0
		for i: int in drift.snow.size():
			over = maxf(over, drift.snow[i] - drift.rest[i])
		assert_float(over).is_between(1.0, 90.0 * drift.pile_high + 6.0)


func test_wanderers_turn_at_the_ends() -> void:
	assert_vector(Wanderers.wander(2.0, -1.0, 5.0, 100.0)).is_equal(Vector2(3, 1))
	assert_vector(Wanderers.wander(98.0, 1.0, 5.0, 100.0)).is_equal(Vector2(97, -1))


func test_the_scene_grows_and_a_blast_digs_the_snow_and_whips_the_bits() -> void:
	var scene: Area = auto_free((load(SCENE) as PackedScene).instantiate())
	add_child(scene)
	assert_int(SceneryTest.biome_at(2600.0, 7, 2560.0)).is_equal(1)
	assert_int(SceneryTest.biome_at(99999.0, 7, 2560.0)).is_equal(6)
	assert_vector(scene.size).is_equal(Vector2(17920, 720))
	var edges: Array[Node] = scene.find_children("*", "SceneryEdge")
	assert_int(edges.size()).is_greater(20)
	for e: SceneryEdge in edges:
		assert_int(e.bits.size()).override_failure_message("%s grew nothing" % e.get_path()).is_greater(0)
	var drift: SnowDrift = scene.find_child("Drift 1", true, false)
	var before: float = drift.snow[25]
	var at: Vector2 = drift.to_global(Vector2(150, drift.top(25)))
	Combat.current.explode(at, 60.0, 0.0, Color.WHITE)
	assert_float(drift.snow[25]).is_less(before)
	var ground: SceneryEdge = scene.get_node("Layers/0 play/Snow ground/Edge")
	assert_bool(ground.bits.any(func(b: SceneryBit) -> bool: return absf(b._speed) > 0.5)).is_true()


func test_the_other_scenes_grow_their_own_seven_and_you_land_in_open_air() -> void:
	var seen: Dictionary = {}
	for path: String in MORE:
		var scene: Area = (load(path) as PackedScene).instantiate()
		add_child(scene)
		var test: SceneryTest = scene.get_node("Test")
		assert_int(test.kits.size()).is_equal(7)
		for id: String in test.kit_ids:
			assert_bool(seen.has(id)).is_false()
			seen[id] = true
			assert_array(scene.get_node("Layers/0 play").find_children(id.capitalize() + "*", "AreaShape")).is_not_empty()
		for e: SceneryEdge in test.edges():
			assert_int(e.bits.size()).override_failure_message("%s grew nothing" % e.get_path()).is_greater(0)
		for i: int in 7:
			var at: Vector2 = test.open_spot(Vector2((i + 0.25) * test.slice.x, test.slice.y * 0.46))
			for n: Node in scene.find_children("*", "AreaShape"):
				if (n as AreaShape).solid:
					assert_bool(Geometry2D.is_point_in_polygon((n as AreaShape).to_local(at), (n as AreaShape).polygon)).is_false()
		scene.free()


func test_every_bit_shows_somewhere_in_its_scene() -> void:
	for path: String in [SCENE] + MORE:
		var scene: Area = (load(path) as PackedScene).instantiate()
		add_child(scene)
		var test: SceneryTest = scene.get_node("Test")
		var seen: Dictionary = {}
		for e: SceneryEdge in test.edges():
			for b: SceneryBit in e.bits:
				seen[b.def] = true
		for k: SceneryKit in test.kits:
			for d: SceneryBitDef in k.bits:
				assert_bool(seen.has(d)).override_failure_message(d.id() + " grows nowhere").is_true()
		scene.free()


func test_goop_clings_slows_you_and_swings_back() -> void:
	var g: GoopStrand = auto_free(GoopStrand.new())
	g.count = 1
	g.spread = 0.0
	g.length = 600.0
	g.held = 0.0
	add_child(g)
	var s: Dictionary = g.strands[0]
	var away: Vector2 = Vector2(4000, 0)
	for i: int in 120:
		assert_bool(GoopStrand.step(s, away, Vector2.ZERO, 40.0, 0.0)).is_false()
	var hung: Vector2 = s.at[7]
	# fly through it to the right
	var touched: int = 0
	for i: int in 30:
		if GoopStrand.step(s, hung + Vector2(-60 + i * 8, 0), Vector2(480, 0), 40.0, 0.0):
			touched += 1
	assert_int(touched).is_greater(5)
	assert_float(s.at[7].x).is_greater(hung.x + 20.0)
	for i: int in 900:
		GoopStrand.step(s, away, Vector2.ZERO, 40.0, 0.0)
	assert_float(s.at[7].distance_to(hung)).is_less(25.0)
	assert_vector(s.at[0]).is_equal(g.strands[0].at[0])


func test_mire_slows_the_player_and_wears_off() -> void:
	var p: Player = auto_free(Player.new())
	p.mire(0.35)
	p.mire(0.8)  # (the slowest counts)
	assert_float(p._mired).is_equal_approx(0.35, 0.001)


func test_ferro_spikes_rise_toward_you() -> void:
	var toward: Vector2 = Vector2.RIGHT * 0.8
	var facing: float = FerroBlob.spike(Vector2.RIGHT, toward, 0.14, 0.95)
	assert_float(facing).is_greater(0.8)
	assert_float(FerroBlob.spike(Vector2.LEFT, toward, 0.14, 0.95)).is_equal_approx(0.14, 0.001)
	assert_float(FerroBlob.spike(Vector2.RIGHT, Vector2.ZERO, 0.14, 0.95)).is_equal_approx(0.14, 0.001)


func test_a_fill_stays_inside_its_terrain() -> void:
	var poly: PackedVector2Array = []
	for i: int in 40:  # (round: the shine follows an edge with many points)
		poly.append(Vector2(300, 250) + Vector2.from_angle(TAU * i / 40) * Vector2(300, 250))
	for kind: TerrainFill.Kind in TerrainFill.Kind.values():
		var f: TerrainFill = auto_free(TerrainFill.new())
		f.kind = kind
		var pen: InkPen = InkPen.new()
		pen.rng.seed = 3
		f.fill(pen, poly, Color.GRAY)
		assert_bool(pen.is_empty()).is_false()
		var box: AABB = pen.mesh().get_aabb()
		assert_bool(Rect2(-8, -8, 616, 516).encloses(Rect2(box.position.x, box.position.y, box.size.x, box.size.y))).is_true()


func test_a_kit_makes_a_borrowed_bit_bigger_and_spaces_it_out() -> void:
	var d: SceneryBitDef = load("res://content/scenery/hull/egg-clutch.tres")
	var line: PackedVector2Array = [Vector2.ZERO, Vector2(40000, 0)]
	var defs: Array[SceneryBitDef] = [d]
	var plain: Array[Dictionary] = SceneryPlan.grow(line, false, defs, 3)
	var big: Array[Dictionary] = SceneryPlan.grow(line, false, defs, 3, 1.0, Callable(), { &"egg-clutch": 2.0 })
	assert_float(float(big.size()) / plain.size()).is_between(0.4, 0.6)
	assert_float(big[0].size).is_greater(d.scale_max)
	assert_float(big[-1].size).is_greater_equal(d.scale_min * 2.0 * 0.74)


func test_silk_hangs_between_its_ends_and_bends_round_you() -> void:
	var end: Vector2 = Vector2(800, 60)
	assert_vector(SilkSpan.point(end, 300.0, 100.0, 0.0, 0.5)).is_equal(Vector2.ZERO)
	assert_vector(SilkSpan.point(end, 300.0, 100.0, 1.0, 0.5)).is_equal_approx(end, Vector2(0.01, 0.01))
	assert_float(SilkSpan.point(end, 300.0, 100.0, 0.5, 0.5).y).is_equal_approx(130.0, 0.1)
	assert_bool(SilkSpan.inside(end, 300.0, 100.0, Vector2(400, 130))).is_true()
	assert_bool(SilkSpan.inside(end, 300.0, 100.0, Vector2(400, 400))).is_false()
	assert_bool(SilkSpan.inside(end, 300.0, 100.0, Vector2(-50, 0))).is_false()
	assert_vector(SilkSpan.bent(Vector2(10, 10), Vector2(10, 10), Vector2(50, 0))).is_equal(Vector2(60, 10))
	assert_float(SilkSpan.bent(Vector2(900, 0), Vector2.ZERO, Vector2(50, 0)).x).is_equal_approx(900.0, 0.1)


func test_a_bolt_starts_and_lands_where_it_should() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var p: PackedVector2Array = StormBolt.path(Vector2(40, 900), 0.13, rng)
	assert_int(p.size()).is_equal(33)
	assert_vector(p[0]).is_equal(Vector2.ZERO)
	assert_vector(p[-1]).is_equal(Vector2(40, 900))
