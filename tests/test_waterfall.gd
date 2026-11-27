extends GdUnitTestSuite
## plans/waterfall.md WF1: the fall's tones, its speed down the fall, the lip's arc, the light and
## where it ends.

const EPS: float = 0.0001


func _def() -> FallDef:
	return FallDef.new()


func _tones(d: FallDef) -> Array[Color]:
	return [d.base, d.light, d.dark, d.foam, d.crust_color, d.ink]


func test_tones_are_only_the_defs() -> void:
	var d: FallDef = _def()
	d.crust = 0.4
	var allowed: Array[Color] = _tones(d)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in 500:
		var t: FallDef.Tone = d.tone_at(rng.randf_range(0.0, 10.0), rng.randf_range(0.0, 400.0),
			rng.randf_range(0.0, 400.0), rng.randf(), rng.randf() < 0.5, rng.randf() < 0.3)
		assert_bool(allowed.has(d.color_of(t))).is_true()


func test_streak_tone_shares() -> void:
	assert_int(FallDef.streak_tone(0.99, true, 0.3, 0.2)).is_equal(FallDef.Tone.LIGHT)
	assert_int(FallDef.streak_tone(0.05, true, 0.3, 0.2)).is_equal(FallDef.Tone.DARK)
	assert_int(FallDef.streak_tone(0.5, true, 0.3, 0.2)).is_equal(FallDef.Tone.BASE)
	assert_int(FallDef.streak_tone(0.99, false, 0.3, 0.2)).is_equal(FallDef.Tone.BASE)


func test_tone_order() -> void:
	var d: FallDef = _def()
	assert_int(d.tone_at(0.5, 100.0, 100.0, 0.5, false, false)).is_equal(FallDef.Tone.INK)
	assert_int(d.tone_at(5.0, 100.0, 2.0, 0.5, false, false)).is_equal(FallDef.Tone.FOAM)
	assert_int(d.tone_at(5.0, 2.0, 100.0, 0.5, false, false)).is_equal(FallDef.Tone.LIGHT)
	assert_int(d.tone_at(5.0, d.lip_band + 1.0, 100.0, 0.5, false, false)).is_equal(FallDef.Tone.DARK)
	assert_int(d.tone_at(5.0, 100.0, 100.0, 0.5, false, true)).is_equal(FallDef.Tone.BASE)  # crust off
	d.crust = 0.5
	assert_int(d.tone_at(5.0, 100.0, 100.0, 0.5, false, true)).is_equal(FallDef.Tone.CRUST)
	d.outline = 0.0
	assert_int(d.tone_at(0.1, 100.0, 100.0, 0.5, false, false)).is_equal(FallDef.Tone.BASE)


func test_speed_grows_with_distance_by_accel() -> void:
	assert_float(FallDef.speed_at(0.0, 160.0, 900.0)).is_equal_approx(160.0, EPS)
	var last: float = 160.0
	for y: float in [50.0, 100.0, 200.0, 400.0]:
		var v: float = FallDef.speed_at(y, 160.0, 900.0)
		assert_float(v).is_greater(last)
		assert_float(v * v).is_equal_approx(160.0 * 160.0 + 2.0 * 900.0 * y, 0.01)
		last = v
	# More accel, faster at the same height; none: steady.
	assert_float(FallDef.speed_at(200.0, 160.0, 1800.0)).is_greater(FallDef.speed_at(200.0, 160.0, 900.0))
	assert_float(FallDef.speed_at(200.0, 160.0, 0.0)).is_equal_approx(160.0, EPS)


func test_travel_time_matches_speed() -> void:
	# Its slope is 1 / speed: the streaks ride the flow.
	for a: float in [0.0, 900.0]:
		var y: float = 150.0
		var dt: float = FallDef.travel_time(y + 0.5, 160.0, a) - FallDef.travel_time(y - 0.5, 160.0, a)
		assert_float(dt).is_equal_approx(1.0 / FallDef.speed_at(y, 160.0, a), 0.0001)
	assert_float(FallDef.travel_time(0.0, 160.0, 900.0)).is_equal_approx(0.0, EPS)


func test_lip_arc() -> void:
	var drop: float = Waterfall.arc_drop(20.0)
	assert_float(Waterfall.arc_x(0.0, 20.0, drop)).is_equal_approx(0.0, EPS)
	assert_float(Waterfall.arc_x(drop, 20.0, drop)).is_equal_approx(20.0, EPS)
	assert_float(Waterfall.arc_x(drop * 3.0, 20.0, drop)).is_equal_approx(20.0, EPS)
	# Out fast at the top, straight at the bottom.
	assert_float(Waterfall.arc_x(drop * 0.1, 20.0, drop)).is_greater(20.0 * 0.4)
	var near_end: float = Waterfall.arc_x(drop * 0.99, 20.0, drop)
	assert_float(20.0 - near_end).is_less(0.01)
	assert_float(Waterfall.arc_x(10.0, 0.0, drop)).is_equal(0.0)


func test_half_width_spreads() -> void:
	assert_float(Waterfall.half_width(0.0, 60.0, 20.0, 300.0)).is_equal_approx(30.0, EPS)
	assert_float(Waterfall.half_width(300.0, 60.0, 20.0, 300.0)).is_equal_approx(40.0, EPS)
	assert_float(Waterfall.half_width(150.0, 60.0, 20.0, 300.0)).is_equal_approx(35.0, EPS)


func test_fall_to_nearest_below() -> void:
	assert_float(Waterfall.fall_to(100.0, 400.0, NAN, 50.0)).is_equal_approx(300.0, EPS)
	assert_float(Waterfall.fall_to(100.0, 400.0, 250.0, 50.0)).is_equal_approx(150.0, EPS)
	assert_float(Waterfall.fall_to(100.0, NAN, NAN, 50.0)).is_equal_approx(50.0, EPS)
	assert_float(Waterfall.fall_to(100.0, 80.0, NAN, 50.0)).is_equal_approx(50.0, EPS)  # above: ignored


func test_glow_skips_the_light() -> void:
	var d: FallDef = _def()
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = Waterfall.SHADER
	d.apply(m)
	assert_bool(d.takes_light()).is_true()
	assert_bool(m.get_shader_parameter(&"self_lit")).is_false()
	d.glow = true
	d.apply(m)
	assert_bool(d.takes_light()).is_false()
	assert_bool(m.get_shader_parameter(&"self_lit")).is_true()


func test_water_look_has_no_water_only_extras() -> void:
	var d: FallDef = Waterfall.WATER_LOOK
	assert_bool(d.glow).is_false()
	assert_float(d.refract).is_equal(0.0)
	assert_float(d.crust).is_equal(0.0)
