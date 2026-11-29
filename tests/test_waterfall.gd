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


func test_water_look_has_no_lava_only_extras() -> void:
	var d: FallDef = Waterfall.WATER_LOOK
	assert_bool(d.glow).is_false()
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


func test_follows_the_water_when_parallax_moves_its_layer() -> void:
	var root: Node2D = auto_free(Node2D.new())
	var front: Node2D = Node2D.new()  # the water's layer
	var back: Node2D = Node2D.new()  # the fall's layer
	root.add_child(back)
	root.add_child(front)
	var w: Water = Water.new()
	w.right = 2000.0
	w.surface_y = 500.0
	front.add_child(w)
	var f: Waterfall = Waterfall.new()
	f.position = Vector2(300, 100)
	f.lip_push = 0.0
	back.add_child(f)
	add_child(root)
	f._reshape()
	assert_object(f.lands_in).is_same(w)
	# parallax: the back layer shrinks about a camera at (400, 300), the front one grows
	var c: Vector2 = Vector2(400, 300)
	back.scale = Vector2(0.8, 0.8)
	back.position = c * (1.0 - 0.8)
	front.scale = Vector2(1.2, 1.2)
	front.position = c * (1.0 - 1.2)
	f._follow_water()
	var end_y: float = f.to_global(Vector2(0.0, f.fall_length)).y
	var line: float = w.rest_global(f.global_position.x)
	assert_float(end_y).is_equal_approx(line + Waterfall.SINK * 0.8, 0.5)
	assert_float(f.to_global(f.bottom_point()).y).is_equal_approx(line, 0.5)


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


# The gap under a body: its path in the flow's own space (plans/waterfall-gap.md).

## Runs a body through the fall's trail: pos(t) for t from t0 to t1 in 1/60 s steps (the clock is
## the fall's), half width r. Returns the fall.
func _fly(pos: Callable, t0: float, t1: float, r: float = 12.0, id: int = 1) -> Waterfall:
	var s: Array = _scene(1000.0)
	var f: Waterfall = s[2]
	var t: float = t0
	while t <= t1 + 0.00001:
		f._t = t
		f.track(id, pos.call(t), r)
		t += 1.0 / 60.0
	f._t = t1
	return f


## The gap's centre x at depth y (the sheet's UV space) now.
func _centre(f: Waterfall, y: float, id: int = 1) -> Vector2:
	var l: FallDef = f.L()
	return FallDef.gap_center(f.trails[id].samples, FallDef.travel_time(y, l.speed, l.accel) - f._t)


## The gap's width at depth y (scanning x).
func _width(f: Waterfall, y: float) -> float:
	var n: int = 0
	for x: int in range(-600, 600):
		if f.gap_at(Vector2(x, y)):
			n += 1
	return n


func test_a_still_body_cuts_straight_down() -> void:
	var f: Waterfall = _fly(func(_t: float) -> Vector2: return Vector2(0.0, 150.0), 0.0, 1.0)
	for y: float in [160.0, 200.0, 260.0, 320.0]:
		assert_bool(f.gap_at(Vector2(0.0, y))).is_true()
		assert_float(_centre(f, y).x).is_equal_approx(0.0, 0.01)  # straight walls
	assert_bool(f.gap_at(Vector2(0.0, 140.0))).is_false()  # above it
	assert_bool(f.gap_at(Vector2(30.0, 200.0))).is_false()  # beside it
	assert_bool(f.gap_at(Vector2(0.0, 150.0 + f.L().gap_reach + 5.0))).is_false()  # closed further down
	# Straight walls: as wide at both depths near it (only the taper narrows it).
	assert_float(_width(f, 190.0)).is_greater_equal(_width(f, 240.0))  # (below the arched top)


func _smooth(f: Waterfall, y0: float, y1: float, axis: int) -> void:
	var last: float = NAN
	var last_step: float = NAN
	var y: float = y0
	while y < y1:
		var v: float = _centre(f, y)[axis]
		if not is_nan(last):
			var step: float = v - last
			assert_float(absf(step)).is_less_equal(1.5)
			if not is_nan(last_step):
				assert_float(absf(step - last_step)).is_less_equal(0.35)  # no kinks
			last_step = step
		last = v
		y += 1.0


func test_moving_sideways_is_one_smooth_curve() -> void:
	var f: Waterfall = _fly(func(t: float) -> Vector2: return Vector2(-100.0 + 200.0 * t, 150.0), 0.0, 1.0)
	_smooth(f, 155.0, 400.0, 0)


func test_moving_up_and_down_has_no_steps() -> void:
	var f: Waterfall = _fly(func(t: float) -> Vector2: return Vector2(30.0 * t, 150.0 + 40.0 * sin(t * 6.0)), 0.0, 1.0)
	_smooth(f, 200.0, 420.0, 0)
	_smooth(f, 200.0, 420.0, 1)


func test_a_fast_sideways_pass_is_still_wide() -> void:
	var r: float = 12.0
	var f: Waterfall = _fly(func(t: float) -> Vector2: return Vector2(-300.0 + 1500.0 * t, 150.0), 0.0, 0.4, r)
	var reach: float = f.L().gap_reach
	var l: FallDef = f.L()
	# Where the water that passed it is now: down to 30% of the reach below it, at least 2r × the taper.
	for d: float in [20.0, 50.0, 80.0]:
		var y: float = 150.0 + d
		if FallDef.travel_time(y, l.speed, l.accel) - FallDef.travel_time(150.0, l.speed, l.accel) > 0.4:
			continue  # (that water passed before it came)
		assert_float(_width(f, y)).is_greater_equal(2.0 * r * sqrt(1.0 - d / reach) - 1.0)


func test_after_leaving_the_top_falls_away() -> void:
	var f: Waterfall = _fly(func(_t: float) -> Vector2: return Vector2(0.0, 150.0), 0.0, 1.0)
	f.end_trail(1)
	f._t = 1.1
	var l: FallDef = f.L()
	# The water that was at the body's height when it left is lower now; above that it fell back in.
	var y_front: float = 150.0
	while FallDef.travel_time(y_front, l.speed, l.accel) - FallDef.travel_time(150.0, l.speed, l.accel) < 0.1:
		y_front += 1.0
	assert_bool(f.gap_at(Vector2(0.0, 152.0))).is_false()
	assert_bool(f.gap_at(Vector2(0.0, y_front - 4.0))).is_false()
	assert_bool(f.gap_at(Vector2(0.0, y_front + 10.0))).is_true()
	# Much later it's gone off the bottom.
	f._t = 30.0
	f.step_trails()
	assert_bool(f.trails.is_empty()).is_true()


func test_a_fast_dive_keeps_phases_falling() -> void:
	var f: Waterfall = _fly(func(t: float) -> Vector2: return Vector2(0.0, 60.0 + 2000.0 * t), 0.0, 0.15)
	var sm: Array = f.trails[1].samples
	for i: int in range(1, sm.size()):
		assert_float(float(sm[i].s)).is_less(float(sm[i - 1].s))
	for y: int in range(40, 400, 3):
		var d: float = f.gap_distance(Vector2(0.0, y))
		assert_bool(is_nan(d)).is_false()


func test_the_top_is_never_cut() -> void:
	var f: Waterfall = _fly(func(_t: float) -> Vector2: return Vector2(0.0, 20.0), 0.0, 0.5)
	assert_bool(f.trails.is_empty()).is_true()
	assert_bool(f.gap_at(Vector2(0.0, 60.0))).is_false()


func test_trails_are_capped() -> void:
	var f: Waterfall = _fly(func(t: float) -> Vector2: return Vector2(200.0 * sin(t * 3.0), 150.0 + 30.0 * t), 0.0, 3.0)
	assert_int(f.trails[1].samples.size()).is_less_equal(Waterfall.MAX_SAMPLES)
	f.track(2, Vector2(0.0, 200.0), 10.0)
	f.track(3, Vector2(0.0, 200.0), 10.0)  # a third body while both are in: no gap
	assert_int(f.trails.size()).is_equal(Waterfall.MAX_TRAILS)


func test_gap_at_matches_the_twin() -> void:
	var f: Waterfall = _fly(func(t: float) -> Vector2: return Vector2(-50.0 + 100.0 * t, 150.0), 0.0, 1.0)
	var l: FallDef = f.L()
	var t: Dictionary = f.trails[1]
	for y: float in [170.0, 230.0, 300.0]:
		for x: float in [-40.0, 0.0, 40.0]:
			var d: float = FallDef.gap_distance(t.samples, t.r, x, y, FallDef.travel_time(y, l.speed, l.accel), f._t,
				FallDef.speed_at(y, l.speed, l.accel), l.gap_reach, l.gap_round)
			assert_bool(f.gap_at(Vector2(x, y))).is_equal(d < 0.0)


func test_the_top_closes_in_an_arch() -> void:
	var f: Waterfall = _fly(func(_t: float) -> Vector2: return Vector2(0.0, 150.0), 0.0, 1.0)
	var r: float = f.trails[1].r
	f.end_trail(1)
	f._t = 1.1
	# Find the top of the gap at the centre, then check the walls' top is lower (an arch, not flat).
	var top_c: float = NAN
	var top_w: float = NAN
	for y: int in range(150, 600):
		if is_nan(top_c) and f.gap_at(Vector2(0.0, y)):
			top_c = y
		if is_nan(top_w) and f.gap_at(Vector2(r * 0.8, y)):
			top_w = y
	assert_bool(is_nan(top_c)).is_false()
	assert_bool(is_nan(top_w)).is_false()
	assert_float(top_w - top_c).is_greater(r * 0.3)
	# Flat when gap_round is 0.
	var d: FallDef = f.L().duplicate()
	d.gap_round = 0.0
	f.look = d
	top_c = NAN
	top_w = NAN
	for y: int in range(150, 600):
		if is_nan(top_c) and f.gap_at(Vector2(0.0, y)):
			top_c = y
		if is_nan(top_w) and f.gap_at(Vector2(r * 0.8, y)):
			top_w = y
	assert_float(absf(top_w - top_c)).is_less_equal(1.0)



func test_foam_churns_on_top_of_a_body_over_it() -> void:
	var s: Array = _scene(1000.0)
	var root: Node2D = s[0]
	var f: Waterfall = s[2]
	var body: Node2D = Node2D.new()
	body.z_index = 5
	root.add_child(body)
	var part: Sprite2D = Sprite2D.new()  # a rig part drawn higher than the body itself
	part.z_index = 9
	body.add_child(part)
	body.global_position = f.to_global(Vector2(0.0, 200.0))
	f._watch_one(body, 10.0, 0.016, {})
	var st: Dictionary = f._inside[body.get_instance_id()]
	var ae: AmbientEffect = st.foam
	assert_object(ae).is_not_null()
	assert_str(ae.effect.name).is_equal(f.L().body_foam_effect.name)
	assert_int(Occlusion.effective_z(ae)).is_greater(Occlusion.effective_z(part))  # over all of it
	assert_float(ae.global_position.y).is_less(body.global_position.y)  # on its top
	# It follows the body.
	body.global_position += Vector2(20.0, 30.0)
	f._watch_one(body, 10.0, 0.016, {})
	assert_float(ae.global_position.x).is_equal_approx(body.global_position.x, 0.01)
	# Leaving: it stops making foam.
	f.leave(body.get_instance_id())
	assert_bool(ae.playing).is_false()
	assert_bool(f._inside.is_empty()).is_true()


func test_refract_shear_reaches_the_shader() -> void:
	var l: FallDef = FallDef.new()
	l.refract = 10.0
	l.refract_shear = 0.8
	var m: ShaderMaterial = ShaderMaterial.new()
	l.apply(m)
	assert_float(float(m.get_shader_parameter(&"refract_shear"))).is_equal_approx(0.8, 0.0001)
	assert_float(FallDef.new().refract_shear).is_equal(0.0)
