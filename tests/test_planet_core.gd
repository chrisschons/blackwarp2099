extends GdUnitTestSuite
## The planet core (plans/planet-core.md): looping (Area.nearest_copy, the player's wrap), the
## CoreField generator, and later the tendrils, crossings, pulse and gravity.

const EPS: float = 0.001
const SIZE: Vector2 = Vector2(8640, 3240)
const ROCKS: Array[String] = ["res://areas/terrain/float_rock_001.tscn", "res://areas/terrain/float_rock_002.tscn"]


# ---------------- PC1: looping ----------------

func test_nearest_copy_is_within_half_a_size_of_the_camera() -> void:
	var cams: Array[Vector2] = [Vector2(10, 10), Vector2(8600, 3200), Vector2(4320, 1620), Vector2(-300, 3500)]
	var pts: Array[Vector2] = [Vector2(8630, 5), Vector2(5, 3230), Vector2(4000, 100), Vector2(0, 0)]
	for c: Vector2 in cams:
		for p: Vector2 in pts:
			var q: Vector2 = Area.nearest_copy(p, c, SIZE)
			assert_float(absf(q.x - c.x)).is_less_equal(SIZE.x / 2.0 + EPS)
			assert_float(absf(q.y - c.y)).is_less_equal(SIZE.y / 2.0 + EPS)
			# A copy: off by whole sizes.
			var k: Vector2 = (q - p) / SIZE
			assert_float(absf(k.x - roundf(k.x))).is_less(EPS)
			assert_float(absf(k.y - roundf(k.y))).is_less(EPS)


func test_nearest_copy_across_the_seam() -> void:
	assert_vector(Area.nearest_copy(Vector2(8630, 100), Vector2(20, 100), SIZE)).is_equal_approx(Vector2(-10, 100), Vector2(EPS, EPS))
	assert_vector(Area.nearest_copy(Vector2(100, 10), Vector2(100, 3230), SIZE)).is_equal_approx(Vector2(100, 3250), Vector2(EPS, EPS))


func test_wrapping_the_player_keeps_its_place_on_screen() -> void:
	var cam: Vector2 = Vector2(8500, 3100)
	var player: Vector2 = Vector2(8650, 3250)  # just past the corner
	var wrapped: Vector2 = Area.wrap_point(player, SIZE)
	assert_vector(wrapped).is_equal_approx(Vector2(10, 10), Vector2(EPS, EPS))
	var step: Vector2 = wrapped - player
	var cam2: Vector2 = cam + step  # the camera shifts by the same step (Area.looped)
	assert_vector(wrapped - cam2).is_equal_approx(player - cam, Vector2(EPS, EPS))


func test_solids_wrap_points_in_a_loop() -> void:
	var s: Solids = Solids.new()
	s.add(PackedVector2Array([Vector2(100, 100), Vector2(200, 100), Vector2(200, 200), Vector2(100, 200)]))
	s.wrap = SIZE
	s.bake(SIZE)
	assert_bool(s.has_point_fast(Vector2(150, 150) + SIZE)).is_true()
	assert_bool(s.has_point(Vector2(150, 150) - SIZE)).is_true()
	var out: Vector2 = s.push_out(Vector2(110, 150) + Vector2(SIZE.x, 0), 20.0)
	assert_float(out.x).is_less(100.0 + SIZE.x)


# ---------------- PC1: the generator ----------------

func _field(sd: int) -> CoreField:
	var f: CoreField = auto_free(CoreField.new())
	var pool: Array[PackedScene] = []
	for r: String in ROCKS:
		pool.append(load(r))
	f.landmarks = pool
	f.seed = sd
	return f


func test_same_seed_same_landmarks() -> void:
	var a: Array[Dictionary] = _field(42).plan_landmarks()
	var b: Array[Dictionary] = _field(42).plan_landmarks()
	assert_int(a.size()).is_greater(0)
	assert_int(a.size()).is_equal(b.size())
	for i: int in a.size():
		assert_vector(a[i].p).is_equal(b[i].p)
		assert_float(a[i].depth).is_equal(b[i].depth)
		assert_int(a[i].scene).is_equal(b[i].scene)


func test_another_seed_other_landmarks() -> void:
	var a: Array[Dictionary] = _field(42).plan_landmarks()
	var b: Array[Dictionary] = _field(43).plan_landmarks()
	var same: bool = a.size() == b.size()
	if same:
		for i: int in a.size():
			if a[i].p != b[i].p:
				same = false
				break
	assert_bool(same).is_false()


func test_landmarks_keep_their_gap_round_the_loop() -> void:
	var f: CoreField = _field(7)
	var a: Array[Dictionary] = f.plan_landmarks()
	for i: int in a.size():
		for j: int in range(i + 1, a.size()):
			var d: float = Area.nearest_copy(a[j].p, a[i].p, SIZE).distance_to(a[i].p)
			assert_float(d).is_greater_equal(f.landmark_gap - EPS)


func test_the_projection_matches_a_decor_layer() -> void:
	# At the play layer, scale 1 and points stay put; behind, smaller and pulled to the camera.
	assert_float(CoreField.scale_at(0.0, 810.0)).is_equal_approx(1.0, EPS)
	var c: Vector2 = Vector2(500, 500)
	assert_vector(CoreField.project(Vector2(900, 300), c, 1.0)).is_equal_approx(Vector2(900, 300), Vector2(EPS, EPS))
	var k: float = CoreField.scale_at(-1000.0, 810.0)
	assert_float(k).is_less(1.0)
	assert_float(CoreField.scale_at(300.0, 810.0)).is_greater(1.0)
	assert_int(CoreField.z_for(-3000.0)).is_less(CoreField.z_for(-100.0))
	assert_int(CoreField.z_for(-100.0)).is_less(-60)
	assert_int(CoreField.z_for(100.0)).is_greater(0)
