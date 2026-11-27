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
	var d: FallDef = FallDef.new()
	d.foam_effect = load("res://content/effects/fall-foam.tres")
	d.mist_effect = load("res://content/effects/fall-mist.tres")
	d.spray_effect = load("res://content/effects/fall-spray.tres")
	d.landing_effect = load("res://content/effects/fall-landing.tres")
	f.look = d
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
	var e: EffectDef = load("res://content/effects/fall-foam.tres")
	var before: Vector2 = e.layers[0].from_size
	var c: EffectDef = FallDef.fit_effect(e, 140.0)
	assert_float(c.layers[0].from_size.x).is_equal(140.0)
	assert_vector(e.layers[0].from_size).is_equal(before)



# WF3: through it, size and sound.

func test_far_fall_plays_no_particles() -> void:
	var s: Array = _scene(1000.0)
	var f: Waterfall = s[2]
	f.detail = Waterfall.Detail.FAR
	f._build_bottom()
	assert_bool(f.is_far()).is_true()
	assert_bool(f.bottom.is_empty()).is_true()
	assert_int(f.patches.size()).is_equal(0)
	f.detail = Waterfall.Detail.FULL
	assert_bool(f.is_far()).is_false()
	assert_bool(f.bottom.is_empty()).is_false()


func test_auto_detail_is_far_on_a_back_layer() -> void:
	var root: Node2D = auto_free(Node2D.new())
	var back: DepthLayer = DepthLayer.new()
	back.name = "-300"
	root.add_child(back)
	var f: Waterfall = Waterfall.new()
	back.add_child(f)
	add_child(root)
	assert_bool(f.is_far()).is_true()


func test_roar_falls_with_distance_and_stops_past_range() -> void:
	var d: FallDef = _def()
	var last: float = d.roar_gain(0.0, 1.0)
	assert_float(last).is_greater(0.0)
	for dist: float in [100.0, 300.0, 600.0, 850.0]:
		var g: float = d.roar_gain(dist, 1.0)
		assert_float(g).is_less(last)
		last = g
	assert_float(d.roar_gain(d.roar_range, 1.0)).is_equal(0.0)
	assert_float(d.roar_gain(d.roar_range * 3.0, 1.0)).is_equal(0.0)
	# Bigger: louder and heard further.
	assert_float(d.roar_gain(300.0, 2.0)).is_greater(d.roar_gain(300.0, 1.0))
	assert_float(d.roar_gain(d.roar_range * 1.1, 2.0)).is_greater(0.0)


func test_wet_makes_it_wider_and_faster() -> void:
	var d: FallDef = _def()
	assert_float(d.wet_width_k(0.0)).is_equal(1.0)
	assert_float(d.wet_speed_k(0.0)).is_equal(1.0)
	assert_float(d.wet_width_k(1.0)).is_greater(1.0)
	assert_float(d.wet_speed_k(1.0)).is_greater(1.0)
	assert_float(d.wet_width_k(0.5)).is_between(1.0, d.wet_width_k(1.0))
	var s: Array = _scene(1000.0)
	var f: Waterfall = s[2]
	var w0: float = f.width_now()
	f._wet = 1.0
	assert_float(f.width_now()).is_greater(w0)


func test_sway_leaves_the_lip_and_moves_the_bottom() -> void:
	assert_float(FallDef.sway_at(0.0, 300.0, 20.0)).is_equal(0.0)
	assert_float(FallDef.sway_at(300.0, 300.0, 20.0)).is_equal_approx(20.0, EPS)
	assert_float(FallDef.sway_at(150.0, 300.0, 20.0)).is_equal_approx(5.0, EPS)
	var d: FallDef = _def()
	assert_float(d.sway_for(10000.0)).is_equal(d.sway_max)
	assert_float(d.sway_for(-10000.0)).is_equal(-d.sway_max)
	assert_float(d.sway_for(0.0)).is_equal(0.0)


func test_on_sheet_and_shots_crossing_it() -> void:
	var s: Array = _scene(1000.0)
	var f: Waterfall = s[2]
	assert_bool(f.covers_global(Vector2(300, 250))).is_true()
	assert_bool(f.covers_global(Vector2(300 + f.width, 250))).is_false()
	assert_bool(f.covers_global(Vector2(300, 50))).is_false()  # above the lip
	assert_bool(f.shot_through(Vector2(200, 250), Vector2(300, 250))).is_true()  # in
	assert_bool(f.shot_through(Vector2(300, 250), Vector2(400, 250))).is_true()  # out
	assert_bool(f.shot_through(Vector2(290, 250), Vector2(300, 250))).is_false()  # inside to inside
	assert_bool(f.shot_through(Vector2(100, 250), Vector2(150, 250))).is_false()  # past it
	f.detail = Waterfall.Detail.FAR
	assert_bool(f.shot_through(Vector2(200, 250), Vector2(300, 250))).is_false()  # far: nothing


func test_occlusion_rect_covers_the_sheet() -> void:
	var s: Array = _scene(1000.0)
	var f: Waterfall = s[2]
	var r: Rect2 = f.occlusion_rect()
	assert_float(r.size.y).is_equal_approx(f.fall_length, EPS)
	assert_bool(r.has_point(Vector2(0.0, f.fall_length * 0.5))).is_true()
	assert_float(r.size.x).is_greater_equal(f.width)


func test_blocked_water_is_below_the_body_and_falls_away() -> void:
	var v0: float = 160.0
	var a: float = 900.0
	# Blocked from t 0, still there at t 1: everything below that has fallen since is missing.
	assert_bool(FallDef.blocked(300.0, 100.0, 0.0, INF, 1.0, v0, a)).is_true()
	assert_bool(FallDef.blocked(90.0, 100.0, 0.0, INF, 1.0, v0, a)).is_false()  # above it
	# Just after it arrived, only the water near it is missing (the old water below still falls).
	var dt: float = 0.05
	var front: float = 100.0 + 0.5 * (FallDef.speed_at(100.0, v0, a)) * dt
	assert_bool(FallDef.blocked(102.0, 100.0, 0.0, INF, dt, v0, a)).is_true()
	assert_bool(FallDef.blocked(front + 60.0, 100.0, 0.0, INF, dt, v0, a)).is_false()
	# It left at t 1: by t 1.1 the water above has fallen back in right under it, the gap is lower.
	assert_bool(FallDef.blocked(102.0, 100.0, 0.0, 1.0, 1.1, v0, a)).is_false()
	var found: bool = false
	for y: float in range(110, 2000, 10):
		found = found or FallDef.blocked(y, 100.0, 0.0, 1.0, 1.1, v0, a)
	assert_bool(found).is_true()


func test_a_gap_only_under_the_body() -> void:
	var s: Array = _scene(1000.0)
	var f: Waterfall = s[2]
	f._t = 10.0
	f.add_block(Vector2(0.0, 150.0), 15.0, 1)
	f._t = 10.5
	assert_bool(f.gap_at(Vector2(0.0, 200.0))).is_true()  # below
	assert_bool(f.gap_at(Vector2(10.0, 170.0))).is_true()
	assert_bool(f.gap_at(Vector2(0.0, 150.0 + f.L().gap_reach + 5.0))).is_false()  # closed again further down
	assert_bool(f.gap_at(Vector2(0.0, 140.0))).is_false()  # above
	assert_bool(f.gap_at(Vector2(30.0, 200.0))).is_false()  # beside
	# It leaves: the water above falls back in under it; later the gap has gone off the bottom.
	f.end_block(1)
	f._t = 10.6
	assert_bool(f.gap_at(Vector2(0.0, 152.0))).is_false()
	f._t = 30.0
	f.step_blocks()
	assert_int(f.blocks.size()).is_equal(0)


func test_the_top_is_never_cut() -> void:
	var s: Array = _scene(1000.0)
	var f: Waterfall = s[2]
	f.add_block(Vector2(0.0, f.L().cut_from - 1.0), 15.0, 1)
	assert_int(f.blocks.size()).is_equal(0)
	f.add_block(Vector2(0.0, f.L().cut_from + 1.0), 15.0, 1)
	assert_int(f.blocks.size()).is_equal(1)


func test_blocks_are_capped_and_one_open_per_body() -> void:
	var s: Array = _scene(1000.0)
	var f: Waterfall = s[2]
	for i: int in Waterfall.MAX_BLOCKS + 5:
		f.add_block(Vector2(0.0, 100.0 + i), 10.0, 7)
		f.end_block(7)
	assert_int(f.blocks.size()).is_equal(Waterfall.MAX_BLOCKS)
	assert_bool(f.open_block(7).is_empty()).is_true()
	f.add_block(Vector2(0.0, 100.0), 10.0, 7)
	assert_bool(f.open_block(7).is_empty()).is_false()



func test_a_moving_body_cuts_a_sliding_band() -> void:
	var s: Array = _scene(1000.0)
	var f: Waterfall = s[2]
	f._t = 10.0
	f.add_block(Vector2(-40.0, 150.0), 8.0, 1)
	f._t = 10.2
	f.end_block(1, 40.0)  # moved from x -40 to 40 over 0.2 s
	var l: FallDef = f.L()
	# The water that passed y 150 halfway through (t 10.1) is missing around x 0, not at either end.
	var t_mid: float = 10.1
	var y: float = 200.0
	f._t = t_mid + FallDef.travel_time(y, l.speed, l.accel) - FallDef.travel_time(150.0, l.speed, l.accel)
	assert_bool(f.gap_at(Vector2(0.0, y))).is_true()
	assert_bool(f.gap_at(Vector2(-40.0, y))).is_false()
	assert_bool(f.gap_at(Vector2(40.0, y))).is_false()


func test_the_gap_narrows_on_a_curve_and_shuts() -> void:
	assert_float(FallDef.gap_width(10.0, 0.0, 100.0)).is_equal(10.0)
	assert_float(FallDef.gap_width(10.0, 100.0, 100.0)).is_equal(0.0)
	assert_float(FallDef.gap_width(10.0, 200.0, 100.0)).is_equal(0.0)
	assert_float(FallDef.gap_width(10.0, -1.0, 100.0)).is_equal(0.0)  # above the body
	var last: float = 10.0
	for d: float in [20.0, 40.0, 60.0, 80.0, 95.0]:
		var w: float = FallDef.gap_width(10.0, d, 100.0)
		assert_float(w).is_less(last)
		last = w
	# Curved: still wide halfway (not a straight V), closing fast at the end (a rounded point).
	assert_float(FallDef.gap_width(10.0, 50.0, 100.0)).is_greater(5.0)

