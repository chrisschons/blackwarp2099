extends GdUnitTestSuite
## plans/eyeballs.md EY1 (the eye: Eye's look, squash and pupil rules).

const EPS: float = 0.0001


func test_look_offset_never_leaves_the_white() -> void:
	for r: float in [10.0, 48.0, 200.0]:
		for size: float in [0.2, 0.5, 0.9]:
			for to: Vector2 in [Vector2(5, 0), Vector2(-300, 40), Vector2(0, 9000), Vector2(1e6, -1e6)]:
				var ir: float = r * size
				var off: Vector2 = Eye.look_offset(to, r, ir, 1.0)
				assert_bool(off.length() + ir <= r + EPS).is_true()


func test_look_offset_points_at_the_target() -> void:
	var off: Vector2 = Eye.look_offset(Vector2(-400, 0), 48.0, 24.0, 0.9)
	assert_float(off.x).is_less(0.0)
	assert_float(off.y).is_equal_approx(0.0, EPS)


func test_out_of_range_with_no_wander_it_rests_in_the_middle() -> void:
	var d: EyeDef = EyeDef.new()
	d.idle_wander = false
	d.sight = 300.0
	assert_vector(Eye.want_offset(d, Vector2(500, 0), true, 3.0, 1.0)).is_equal(Vector2.ZERO)
	assert_vector(Eye.want_offset(d, Vector2(100, 0), false, 3.0, 1.0)).is_equal(Vector2.ZERO)
	assert_float(Eye.want_offset(d, Vector2(100, 0), true, 3.0, 1.0).length()).is_greater(0.0)


func test_squash_is_one_in_the_middle_and_one_minus_squash_at_the_edge() -> void:
	assert_float(Eye.squash_of(0.0, 20.0, 0.4)).is_equal_approx(1.0, EPS)
	assert_float(Eye.squash_of(20.0, 20.0, 0.4)).is_equal_approx(0.6, EPS)
	assert_float(Eye.squash_of(10.0, 20.0, 0.4)).is_between(0.6, 1.0)


func test_the_pupil_tightens_as_the_player_comes_close() -> void:
	var d: EyeDef = EyeDef.new()
	var far: float = Eye.pupil_size(d, INF, 0.0, 0.0)
	var mid: float = Eye.pupil_size(d, d.sight * 0.5, 0.0, 0.0)
	var near: float = Eye.pupil_size(d, 1.0, 0.0, 0.0)
	assert_float(far).is_equal_approx(d.pupil_base, EPS)
	assert_float(mid).is_less(far)
	assert_float(near).is_less(mid)


func test_the_pupil_is_smallest_just_after_a_hit() -> void:
	var d: EyeDef = EyeDef.new()
	var hit: float = Eye.pupil_size(d, 1.0, 1.0, 0.0)
	assert_float(hit).is_equal_approx(d.pupil_hit, EPS)
	for dist: float in [1.0, 100.0, INF]:
		assert_float(Eye.pupil_size(d, dist, 0.0, 0.0)).is_greater(hit)
	assert_float(Eye.pupil_size(d, INF, 0.0, 1.0)).is_equal_approx(d.pupil_tell, EPS)


func test_with_no_art_the_iris_still_draws() -> void:
	var e: Eye = auto_free(Eye.new())
	e.def = EyeDef.new()
	add_child(e)
	await await_idle_frame()
	var m: ShaderMaterial = e._irises[0].mat
	assert_object(m).is_not_null()
	assert_bool(m.get_shader_parameter(&"use_tex")).is_false()
	assert_object(m.shader).is_not_null()
	assert_float(m.get_shader_parameter(&"iris_r")).is_greater(0.0)


# EY2: the white's patterns.

func test_with_no_pattern_the_white_is_white_color_plus_rim() -> void:
	var d: EyeDef = EyeDef.new()
	d.pattern_mode = EyeDef.PatternMode.NONE
	assert_bool(d.white_at(0.0).is_equal_approx(d.white_color)).is_true()
	d.rim = 0.0
	assert_bool(d.white_at(0.9).is_equal_approx(d.white_color)).is_true()
	d.rim = 1.0
	assert_bool(d.white_at(1.0).is_equal_approx(d.rim_color)).is_true()


func test_world_patterns_match_at_the_same_world_point_wherever_the_eye_is() -> void:
	var d: EyeDef = EyeDef.new()
	d.pattern_space = EyeDef.PatternSpace.WORLD
	var world_point: Vector2 = Vector2(512.0, -77.0)
	var a: Transform2D = Transform2D(0.0, Vector2(500.0, -60.0))
	var b: Transform2D = Transform2D(0.0, Vector2(470.0, -100.0))
	var ca: Vector2 = d.pattern_coord(a.affine_inverse() * world_point, a, Vector2.ZERO, Vector2(0.3, 0.0))
	var cb: Vector2 = d.pattern_coord(b.affine_inverse() * world_point, b, Vector2(99, 99), Vector2(-0.2, 0.1))
	assert_vector(ca).is_equal_approx(cb, Vector2(EPS, EPS))


func test_eye_space_patterns_move_with_the_look() -> void:
	var d: EyeDef = EyeDef.new()
	d.pattern_space = EyeDef.PatternSpace.EYE
	var c0: Vector2 = d.pattern_coord(Vector2(5, 5), Transform2D.IDENTITY, Vector2.ZERO, Vector2.ZERO)
	var c1: Vector2 = d.pattern_coord(Vector2(5, 5), Transform2D.IDENTITY, Vector2.ZERO, Vector2(0.3, 0.0))
	assert_float(c1.x).is_less(c0.x)
