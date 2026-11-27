extends GdUnitTestSuite
## plans/oil-and-tears.md TR1–TR2: the tear (TearDef's twins, the Tear piece).

const EPS: float = 0.0001


# TR1: the tear.

func test_dots_are_nothing_outside_grow_through_the_band_and_merge_inside() -> void:
	var thr: float = 1.0
	assert_float(TearDef.dot_radius(TearDef.inside_at(0.5, thr, 1.2))).is_equal(0.0)
	assert_float(TearDef.dot_radius(TearDef.inside_at(thr, thr, 1.2))).is_equal(0.0)
	var last: float = 0.0
	for i: int in range(1, 11):
		var r: float = TearDef.dot_radius(TearDef.inside_at(thr + 1.2 * thr * i / 10.0, thr, 1.2))
		assert_float(r).is_greater(last)
		last = r
	assert_float(TearDef.dot_radius(TearDef.inside_at(10.0, thr, 1.2))).is_greater(TearDef.SOLID)


func test_open_zero_shows_nothing_and_one_the_whole_shape() -> void:
	var d: TearDef = TearDef.new()
	assert_bool(is_inf(d.threshold_for(0.0))).is_true()
	for f: float in [0.1, 1.0, 100.0, 1e6]:
		assert_float(TearDef.inside_at(f, d.threshold_for(0.0), d.edge_softness)).is_equal(0.0)
	assert_float(d.threshold_for(1.0)).is_equal(d.threshold)
	assert_float(d.threshold_for(0.3)).is_greater(d.threshold_for(0.6))
	# A field that's well inside at 1 is still only a dot's start at a small opening.
	var f: float = d.threshold * (1.0 + d.edge_softness) * 1.5
	assert_float(TearDef.inside_at(f, d.threshold_for(1.0), d.edge_softness)).is_equal(1.0)
	assert_float(TearDef.inside_at(f, d.threshold_for(0.3), d.edge_softness)).is_equal(0.0)


func test_the_other_side_is_on_the_screen_not_the_tear() -> void:
	var a: Vector2 = TearDef.other_side(Vector2(0.5, 0.5), 16.0 / 9.0, Vector2.ZERO)
	assert_vector(a).is_equal_approx(Vector2(0.5 * 16.0 / 9.0, 0.5), Vector2(EPS, EPS))
	# The parallax follows the camera only; a tear moved anywhere gets the same offset.
	var t1: Tear = auto_free(Tear.new())
	var t2: Tear = auto_free(Tear.new())
	t2.position = Vector2(900, -400)
	assert_vector(Tear.parallax_for(Vector2(1000, 500), 540.0, t1.parallax)).is_equal(Tear.parallax_for(Vector2(1000, 500), 540.0, t2.parallax))
	assert_vector(Tear.parallax_for(Vector2.ZERO, 540.0, 0.04)).is_equal(Vector2.ZERO)
	assert_str(FileAccess.get_file_as_string("res://fx/tear.gdshaderinc")).contains("vec2 sp = vec2(SCREEN_UV.x")


func test_open_and_close() -> void:
	var t: Tear = Tear.new()
	t.open_time = 0.0
	add_child(t)
	assert_bool(t.is_in_group(AtmosphereDef.GLOW)).is_true()
	assert_float(t.open_amount).is_equal(1.0)
	t.close()
	assert_float(t.open_amount).is_equal(0.0)
	assert_float(float(t.tear_material().get_shader_parameter(&"open"))).is_equal(0.0)
	assert_bool(t.is_opening()).is_false()
	t.toggle()
	assert_float(t.open_amount).is_equal(1.0)
	t.queue_free()


func test_a_tear_can_wait_closed() -> void:
	var t: Tear = Tear.new()
	t.start_open = false
	add_child(t)
	assert_float(t.open_amount).is_equal(0.0)
	assert_bool(t.is_opening()).is_false()
	t.queue_free()


func test_the_def_reaches_the_material() -> void:
	var d: TearDef = TearDef.new()
	d.dot_size = 11.0
	d.blobs = 3
	var t: Tear = Tear.new()
	t.def = d
	add_child(t)
	assert_float(float(t.tear_material().get_shader_parameter(&"dot_size"))).is_equal(11.0)
	assert_int(int(t.tear_material().get_shader_parameter(&"blobs"))).is_equal(3)
	assert_vector(t.tear_material().get_shader_parameter(&"rect_size")).is_equal(t.size)
	t.queue_free()


# TR2: the tear in the world.

func test_the_halo_bends_nothing_when_off() -> void:
	for f: float in [0.2, 0.5, 0.9, 1.0]:
		assert_float(TearDef.halo_bend(f, 1.0, 0.5, 0.0)).is_equal(0.0)
	assert_float(TearDef.halo_bend(1.0, 1.0, 0.5, 7.0)).is_equal(7.0)
	assert_float(TearDef.halo_bend(0.5, 1.0, 0.5, 7.0)).is_equal(0.0)
	assert_float(TearDef.halo_bend(0.75, 1.0, 0.5, 7.0)).is_between(0.1, 6.9)
	assert_float(TearDef.halo_bend(1.0, INF, 0.5, 7.0)).is_equal(0.0)


func test_the_halo_uses_its_own_shader_only_when_on() -> void:
	var d: TearDef = TearDef.new()
	var t: Tear = Tear.new()
	t.def = d
	add_child(t)
	assert_object(t.tear_material().shader).is_same(Tear.SHADER)
	d.halo = 6.0
	t.def = d
	assert_object(t.tear_material().shader).is_same(Tear.SHADER_HALO)
	t.queue_free()


func test_the_hum_falls_with_distance_and_is_quiet_past_its_range() -> void:
	var d: TearDef = TearDef.new()
	d.hum_range = 700.0
	d.hum_volume = 0.8
	assert_float(d.hum_gain(0.0, 1.0)).is_equal_approx(0.8, EPS)
	assert_float(d.hum_gain(350.0, 1.0)).is_less(d.hum_gain(100.0, 1.0))
	assert_float(d.hum_gain(700.0, 1.0)).is_equal(0.0)
	assert_float(d.hum_gain(2000.0, 1.0)).is_equal(0.0)
	assert_float(d.hum_gain(0.0, 0.0)).is_equal(0.0)
	assert_float(d.hum_gain(0.0, 0.5)).is_equal_approx(0.4, EPS)


func test_lower_quality_draws_fewer_star_layers() -> void:
	assert_int(TearDef.star_layers_for(3, 2)).is_equal(3)
	assert_int(TearDef.star_layers_for(3, 1)).is_equal(2)
	assert_int(TearDef.star_layers_for(3, 0)).is_equal(1)
	assert_int(TearDef.star_layers_for(1, 0)).is_equal(1)
	assert_int(TearDef.star_layers_for(0, 2)).is_equal(0)
	var m: ShaderMaterial = ShaderMaterial.new()
	TearDef.new().apply(m, 0)
	assert_int(int(m.get_shader_parameter(&"star_layers"))).is_equal(1)


func test_the_warp_tear_leaks_motes_while_open() -> void:
	var t: Tear = Tear.new()
	t.open_time = 0.0
	add_child(t)
	var leak: AmbientEffect = null
	for c: Node in t.get_children(true):
		if c is AmbientEffect:
			leak = c
	assert_object(leak).is_not_null()
	assert_float(leak.rate_scale).is_equal(1.0)
	t.close()
	assert_float(leak.rate_scale).is_equal(0.0)
	t.queue_free()


func test_open_near_and_the_signals() -> void:
	var t: Tear = Tear.new()
	t.open_time = 0.0
	t.position = Vector2(100, 100)
	add_child(t)
	assert_float(Tear.open_near(get_tree(), Vector2(150, 100), 200.0)).is_equal(1.0)
	assert_float(Tear.open_near(get_tree(), Vector2(900, 100), 200.0)).is_equal(0.0)
	var got: Array = []
	t.closed.connect(func() -> void: got.append("closed"))
	t.opened.connect(func() -> void: got.append("opened"))
	t.close()
	t.close()
	t.open()
	assert_array(got).is_equal(["closed", "opened"])
	t.queue_free()


func test_a_front_tear_gets_an_occluder_box() -> void:
	var t: Tear = Tear.new()
	t.size = Vector2(200, 100)
	t.occlude = Occluder.Mode.FADE
	add_child(t)
	assert_that(t.occlusion_rect()).is_equal(Rect2(-100, -50, 200, 100))
	var found: bool = false
	for c: Node in t.get_children(true):
		found = found or c is Occluder
	assert_bool(found).is_true()
	t.queue_free()


func test_bands_go_dots_black_rim_magenta_ring_then_window() -> void:
	var d: TearDef = TearDef.new()
	var q_rim: float = 1.0 + d.edge_softness * 0.92
	assert_str(TearDef.band_at(1.2, d.edge_softness, d.rim_width, d.inner_width)).is_equal("dots")
	assert_str(TearDef.band_at(q_rim, d.edge_softness, d.rim_width, d.inner_width)).is_equal("rim")
	assert_str(TearDef.band_at(q_rim + d.rim_width + d.inner_width * 0.5, d.edge_softness, d.rim_width, d.inner_width)).is_equal("ring")
	assert_str(TearDef.band_at(q_rim + 5.0, d.edge_softness, d.rim_width, d.inner_width)).is_equal("window")
	assert_that(d.dot_color).is_equal(Color.BLACK)
	assert_that(d.rim_color).is_equal(Color.BLACK)
	assert_that(d.inner_color).is_equal(Color.BLACK)


func test_the_inner_ring_pulses_and_crawls_but_never_goes_negative() -> void:
	assert_float(TearDef.inner_width_now(0.25, 0.6, 0.8, 0.0, 0.0)).is_equal_approx(0.25, EPS)
	assert_float(TearDef.inner_width_now(0.25, 0.6, 0.8, 1.0, 0.0)).is_equal_approx(0.4, EPS)
	assert_float(TearDef.inner_width_now(0.25, 0.6, 0.8, -1.0, 0.0)).is_equal_approx(0.1, EPS)
	assert_float(TearDef.inner_width_now(0.25, 0.6, 0.8, -1.0, -1.0)).is_equal(0.0)
	assert_float(TearDef.inner_width_now(0.25, 0.0, 0.0, 1.0, 1.0)).is_equal_approx(0.25, EPS)


func test_broken_bits_are_joined_at_the_ring_and_gone_past_the_reach() -> void:
	assert_float(TearDef.break_cut(0.0, 0.9)).is_less(0.5)
	assert_float(TearDef.break_cut(0.45, 0.9)).is_between(0.5, 1.0)
	assert_float(TearDef.break_cut(0.9, 0.9)).is_greater(1.0)
	assert_float(TearDef.break_cut(5.0, 0.9)).is_greater(1.0)
	assert_bool(is_inf(TearDef.break_cut(0.0, 0.0))).is_true()


func test_the_balls_vary_in_size_and_swell() -> void:
	var d: TearDef = TearDef.new()
	d.size_spread = 0.0
	d.size_pulse = 0.0
	for k: int in 5:
		assert_float(d.ball_radius_at(k, 3.0)).is_equal_approx(d.ball_radius, EPS)
	d.size_spread = 0.45
	var sizes: Dictionary = {}
	for k: int in 5:
		var r: float = d.ball_radius_at(k, 0.0)
		assert_float(r).is_between(d.ball_radius * 0.55 - EPS, d.ball_radius * 1.45 + EPS)
		sizes[snappedf(r, 0.001)] = true
	assert_int(sizes.size()).is_greater(2)
	d.size_pulse = 0.3
	assert_bool(is_equal_approx(d.ball_radius_at(1, 0.0), d.ball_radius_at(1, 2.0))).is_false()
	d.size_spread = 1.0
	d.size_pulse = 1.0
	for t: int in 20:
		assert_float(d.ball_radius_at(t % 5, t * 0.37)).is_greater_equal(0.0)


func test_balls_can_be_heptagons() -> void:
	# With no turn a corner is at angle 0: a corner of the heptagon of circumradius 1 is at 1; its
	# edge's middle (angle π / 7) is cos(π / 7) from the centre but on the same heptagon.
	assert_float(TearDef.poly_len(Vector2(1, 0), 7, 0.0)).is_equal_approx(1.0, EPS)
	assert_float(TearDef.poly_len(Vector2.from_angle(PI / 7.0) * cos(PI / 7.0), 7, 0.0)).is_equal_approx(1.0, EPS)
	assert_float(TearDef.poly_len(Vector2.from_angle(PI / 7.0), 7, 0.0)).is_greater(1.0)
	assert_float(TearDef.poly_len(Vector2(3, 4), 0, 0.0)).is_equal_approx(5.0, EPS)
	# Seven-fold: turning the point by a seventh of a turn gives the same value.
	var d: Vector2 = Vector2(0.7, 0.3)
	assert_float(TearDef.poly_len(d.rotated(TAU / 7.0), 7, 0.0)).is_equal_approx(TearDef.poly_len(d, 7, 0.0), EPS)


func test_sides_per_ball() -> void:
	var d: TearDef = load("res://content/tears/warp.tres")
	assert_array([d.sides_of(0), d.sides_of(1), d.sides_of(2), d.sides_of(3), d.sides_of(4)]).is_equal([5, 5, 5, 7, 7])
	assert_int(d.sides_of(6)).is_equal(d.sides)


func test_spin_bursts_speed_up_a_few_balls_and_ease_out() -> void:
	var d: TearDef = TearDef.new()
	assert_float(TearDef.burst_envelope(0.0)).is_equal(0.0)
	assert_float(TearDef.burst_envelope(1.0)).is_equal(0.0)
	assert_float(TearDef.burst_envelope(0.5)).is_equal_approx(0.0, EPS)  # stopped in the middle
	var hi: float = 0.0
	var lo: float = 0.0
	for i: int in 101:
		var e: float = TearDef.burst_envelope(i / 100.0)
		hi = maxf(hi, e)
		lo = minf(lo, e)
		if i > 0 and i < 50:
			assert_float(e).is_greater(0.0)  # one way first
		if i > 50 and i < 100:
			assert_float(e).is_less(0.0)  # then the other
	assert_float(hi).is_equal_approx(1.0, 0.01)
	assert_float(lo).is_equal_approx(-1.0, 0.01)
	assert_float(signf(d.spin_of(1, -1.0))).is_equal(-signf(d.spin_of(1, 0.0)))
	assert_float(absf(d.spin_of(1, 0.0))).is_equal_approx(d.ball_spin, EPS)
	assert_float(absf(d.spin_of(1, 1.0))).is_equal_approx(d.ball_spin * d.spin_burst, EPS)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for c: int in [2, 3, 4]:
		var pick: PackedInt32Array = TearDef.burst_pick(5, c, rng)
		assert_int(pick.size()).is_equal(c)
		var seen: Dictionary = {}
		for k: int in pick:
			assert_int(k).is_between(0, 4)
			seen[k] = true
		assert_int(seen.size()).is_equal(c)


func test_a_tear_spins_some_balls_up_now_and_then() -> void:
	var t: Tear = Tear.new()
	add_child(t)
	t.set_process(false)
	var seen_burst: bool = false
	var counts: Dictionary = {}
	for i: int in 2000:  # (about 33 s at 60 fps)
		t._spin(1.0 / 60.0)
		if not t._burst_balls.is_empty():
			seen_burst = true
			counts[t._burst_balls.size()] = true
	assert_bool(seen_burst).is_true()
	for c: int in counts:
		assert_int(c).is_between(2, 4)
	t.queue_free()


func test_the_cut_border_is_only_over_falls_and_water_near_the_halo_edge() -> void:
	assert_bool(TearDef.on_cut_border(2.0, true, 6.0)).is_true()
	assert_bool(TearDef.on_cut_border(2.0, false, 6.0)).is_false()
	assert_bool(TearDef.on_cut_border(8.0, true, 6.0)).is_false()
	assert_bool(TearDef.on_cut_border(-1.0, true, 6.0)).is_false()
	assert_bool(TearDef.on_cut_border(2.0, true, 0.0)).is_false()
	var b: Rect2 = Tear.cut_box(Transform2D(PI, Vector2(100, 50)), Rect2(-10, 0, 20, 40))  # (a flipped fall)
	assert_vector(b.position).is_equal_approx(Vector2(90, 10), Vector2(0.01, 0.01))
	assert_vector(b.size).is_equal_approx(Vector2(20, 40), Vector2(0.01, 0.01))


func test_ink_streaks_thin_out_toward_the_tear() -> void:
	assert_float(TearDef.streak_cut(0.0, 0.7, 0.8)).is_less(TearDef.streak_cut(0.4, 0.7, 0.8))
	assert_float(TearDef.streak_cut(0.8, 0.7, 0.8)).is_greater(1.0)
	assert_float(TearDef.streak_cut(0.0, 1.0, 0.8)).is_less(TearDef.streak_cut(0.0, 0.2, 0.8))
