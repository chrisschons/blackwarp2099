extends GdUnitTestSuite
## plans/waterfall.md WF1 and WF1b: the foam field and tones, its speed down the fall, the lip's arc, the light and
## where it ends.

const EPS: float = 0.0001


func _def() -> FallDef:
	return FallDef.new()


func test_tones_are_only_foam_base_ink_or_crust() -> void:
	var d: FallDef = _def()
	d.crust = 0.4
	d.outline = 1.0
	var allowed: Array = [FallDef.Tone.FOAM, FallDef.Tone.BASE, FallDef.Tone.INK, FallDef.Tone.CRUST]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in 500:
		var t: FallDef.Tone = d.tone_at(rng.randf_range(0.0, 20.0), rng.randf(), rng.randf() < 0.3)
		assert_bool(allowed.has(t)).is_true()


func test_tone_order() -> void:
	var d: FallDef = _def()
	assert_int(d.tone_at(0.5, 0.9, false)).is_equal(FallDef.Tone.FOAM)  # ink off for water
	d.outline = 1.0
	assert_int(d.tone_at(0.5, 0.9, false)).is_equal(FallDef.Tone.INK)
	assert_int(d.tone_at(5.0, 0.9, true)).is_equal(FallDef.Tone.FOAM)
	assert_int(d.tone_at(5.0, 0.1, true)).is_equal(FallDef.Tone.BASE)  # crust off
	d.crust = 0.5
	assert_int(d.tone_at(5.0, 0.1, true)).is_equal(FallDef.Tone.CRUST)
	assert_int(d.tone_at(5.0, 0.1, false)).is_equal(FallDef.Tone.BASE)


func test_field_in_range_and_rises_to_the_sides_lip_and_bottom() -> void:
	var d: FallDef = _def()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	for i: int in 300:
		var f: float = d.foam_field(PackedFloat32Array([rng.randf(), rng.randf(), rng.randf()]),
			rng.randf_range(0.0, 40.0), rng.randf_range(0.0, 400.0), rng.randf_range(0.0, 400.0))
		assert_float(f).is_between(0.0, 1.0)
	var s: PackedFloat32Array = PackedFloat32Array([0.3, 0.4, 0.2])
	var mid: float = d.foam_field(s, 30.0, 200.0, 200.0)
	assert_float(mid).is_equal_approx(0.3, EPS)
	assert_float(d.foam_field(s, 2.0, 200.0, 200.0)).is_greater(mid)  # near a side
	assert_float(d.foam_field(s, 0.0, 200.0, 200.0)).is_greater(d.foam_cut)  # the side itself is white
	assert_float(d.foam_field(s, 30.0, 2.0, 200.0)).is_greater(mid)  # the lip
	assert_float(d.foam_field(s, 30.0, 200.0, 0.0)).is_equal(1.0)  # solid white at the bottom
	assert_float(d.foam_field(s, 30.0, 200.0, d.foam_band * 0.5)).is_greater(mid)


func test_edge_foam_is_pinched_at_the_lip() -> void:
	var d: FallDef = _def()
	assert_float(d.edge_term(d.edge_foam * 0.5, 0.0)).is_equal(0.0)  # outside the thin lip edge
	assert_float(d.edge_term(d.edge_foam * 0.5, 100.0)).is_greater(0.0)


func test_one_layer_is_a_single_noise() -> void:
	var d: FallDef = _def()
	d.foam_layers = 1
	assert_float(d.foam_field(PackedFloat32Array([0.42]), 30.0, 200.0, 200.0)).is_equal_approx(0.42, EPS)


func test_base_alpha_fades_in_below_the_lip_and_foam_is_opaque() -> void:
	var d: FallDef = _def()
	assert_float(d.base_alpha_at(0.0)).is_equal(0.0)
	assert_float(d.base_alpha_at(d.top_fade * 0.5)).is_between(0.0, d.base_alpha)
	assert_float(d.base_alpha_at(200.0)).is_equal_approx(d.base_alpha, EPS)
	assert_float(d.alpha_of(FallDef.Tone.BASE, 200.0)).is_equal_approx(d.base_alpha, EPS)
	assert_float(d.alpha_of(FallDef.Tone.FOAM, 0.0)).is_equal(1.0)
	assert_float(d.alpha_of(FallDef.Tone.FOAM, 200.0)).is_equal(1.0)
	d.top_fade = 0.0
	assert_float(d.base_alpha_at(0.0)).is_equal_approx(d.base_alpha, EPS)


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
	assert_float(d.outline).is_equal(0.0)
	assert_float(d.under_alpha).is_equal(0.0)
	assert_float(d.base_alpha).is_less(1.0)


# WF2: where it lands.

func _scene(water_right: float) -> Array:
	var root: Node2D = auto_free(Node2D.new())
	var w: Water = Water.new()
	w.right = water_right
	w.surface_y = 500.0
	root.add_child(w)
	var f: Waterfall = Waterfall.new()
	f.position = Vector2(300, 100)
	f.lip_push = 0.0
	root.add_child(f)
	add_child(root)
	f._reshape()
	return [root, w, f]


func test_landing_finds_the_water_under_it() -> void:
	var s: Array = _scene(1000.0)
	var w: Water = s[1]
	var f: Waterfall = s[2]
	assert_object(f.lands_in).is_same(w)
	assert_str(f.lands()).is_equal("water")
	assert_float(f.fall_length).is_equal_approx(400.0 + Waterfall.SINK, 2.0)
	assert_float(f.bottom_point().y).is_equal_approx(400.0, 2.0)


func test_no_water_under_it_lands_nowhere() -> void:
	var s: Array = _scene(200.0)  # the water ends before x 300
	var f: Waterfall = s[2]
	assert_object(f.lands_in).is_null()
	assert_str(f.lands()).is_equal("")
	assert_float(f.fall_length).is_equal(f.length)


func test_the_landing_never_pushes_the_springs() -> void:
	var s: Array = _scene(1000.0)
	var w: Water = s[1]
	var f: Waterfall = s[2]
	f._build_bottom()
	for h: float in w.springs.h:
		assert_float(h).is_equal(0.0)
	# The ripples are only drawn: there near the base, gone past half the width.
	var any: bool = false
	for t: float in [0.1, 0.4, 0.9]:
		var y: float = Water.stir_wave(305.0, t, 300.0, 100.0, 1.2)
		assert_float(absf(y)).is_less_equal(1.2)
		any = any or absf(y) > 0.01
		assert_float(Water.stir_wave(351.0, t, 300.0, 100.0, 1.2)).is_equal(0.0)
	assert_bool(any).is_true()


func test_foam_band_patches_move_out_and_fade() -> void:
	for side: float in [-1.0, 1.0]:
		var p: Dictionary = FallDef.new_patch(side, 40.0, 2.0, 9.0, 10.0)
		var x0: float = absf(p.x)
		var s0: float = FallDef.patch_size(p)
		var alive: bool = FallDef.step_patch(p, 0.5)
		assert_bool(alive).is_true()
		assert_float(absf(p.x)).is_greater(x0)
		assert_float(signf(p.x)).is_equal(side)
		assert_float(FallDef.patch_size(p)).is_less(s0)
		alive = FallDef.step_patch(p, 2.0)
		assert_bool(alive).is_false()
		assert_float(FallDef.patch_size(p)).is_equal(0.0)


func test_water_cel_gives_only_flat_bands() -> void:
	var n: int = 4
	for i: int in 50:
		var f: float = i / 49.0
		var v: float = Water.band_value(f, n, true, 0.0)
		assert_float(Water.band_value(f, n, true, 0.99)).is_equal(v)  # no halftone fringe
		assert_float(fmod(v * n, 1.0)).is_equal_approx(0.0, EPS)
	# Without cel the fringe shows: the halftone cell changes the band somewhere.
	var differs: bool = false
	for i: int in 50:
		var f: float = i / 49.0
		differs = differs or Water.band_value(f, n, false, 0.0) != Water.band_value(f, n, false, 0.99)
	assert_bool(differs).is_true()


func test_the_looks_effects_are_the_ones_played() -> void:
	var s: Array = _scene(1000.0)
	var f: Waterfall = s[2]
	var d: FallDef = Waterfall.WATER_LOOK
	f._build_bottom()
	assert_array(f.bottom.keys()).contains_exactly_in_any_order(["foam", "mist", "spray"])
	assert_str(f.bottom.foam.effect.name).is_equal(d.foam_effect.name)
	assert_str(f.bottom.mist.effect.name).is_equal(d.mist_effect.name)
	assert_str(f.bottom.spray.effect.name).is_equal(d.spray_effect.name)
	assert_float(f.bottom.mist.modulate.a).is_equal_approx(d.mist_alpha, EPS)
	assert_array(d.bottom_effects("ground").keys()).contains(["landing"])
	assert_bool(d.bottom_effects("").is_empty()).is_true()
	# Swapping an effect swaps what plays.
	var lava: FallDef = d.duplicate()
	lava.foam_effect = load("res://content/effects/smoke-puff.tres")
	f.look = lava
	assert_str(f.bottom.foam.effect.name).is_equal(lava.foam_effect.name)


func test_bottom_effects_fit_the_width_and_leave_the_original() -> void:
	var e: EffectDef = Waterfall.WATER_LOOK.foam_effect
	var before: Vector2 = e.layers[0].from_size
	var c: EffectDef = FallDef.fit_effect(e, 140.0)
	assert_float(c.layers[0].from_size.x).is_equal(140.0)
	assert_vector(e.layers[0].from_size).is_equal(before)
