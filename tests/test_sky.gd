extends GdUnitTestSuite
## plans/sky.md: the cloud field (SK2), the sky bodies (SK3), the cloud
## light (SK4), the stars (SK5) and the shooting stars (SK6).

const EPS: float = 0.001


# ---------------- SK2: the field ----------------

func test_cover_zero_spawns_none() -> void:
	assert_int(CloudField.count_for(0.0, 20)).is_equal(0)
	assert_int(CloudField.count_for(0.5, 20)).is_equal(10)
	assert_int(CloudField.count_for(1.0, 20)).is_equal(20)


func test_drift_scales_with_layer_and_wind() -> void:
	assert_float(CloudField.drift_speed(40.0, 0.4, 1.0)).is_equal_approx(16.0, EPS)
	assert_float(CloudField.drift_speed(40.0, 0.8, 1.0)).is_equal_approx(32.0, EPS)
	assert_float(CloudField.drift_speed(80.0, 0.4, 1.0)).is_equal_approx(32.0, EPS)
	assert_float(CloudField.drift_speed(40.0, 0.4, 1.25)).is_equal_approx(20.0, EPS)


func test_wrapped_cloud_goes_upwind_off_screen() -> void:
	var span: Vector2 = Vector2(0, 1000)
	var r: Dictionary = CloudField.wrapped(1300.0, 200.0, span, 100.0, 1.0)
	assert_bool(r.wrap).is_true()
	assert_float(r.x + 100.0).is_less_equal(span.x - 100.0)  # its right edge is past the margin, upwind
	var l: Dictionary = CloudField.wrapped(-300.0, 200.0, span, 100.0, -1.0)
	assert_bool(l.wrap).is_true()
	assert_float(l.x - 100.0).is_greater_equal(span.y + 100.0)
	assert_bool(CloudField.wrapped(500.0, 200.0, span, 100.0, 1.0).wrap).is_false()


func test_wrapping_keeps_the_count() -> void:
	var xs: Array[float] = [100.0, 400.0, 700.0, 950.0]
	for step: int in 400:
		for i: int in xs.size():
			xs[i] += CloudField.drift_speed(40.0, 0.8, 1.0) * 0.1
			var r: Dictionary = CloudField.wrapped(xs[i], 150.0, Vector2(0, 1000), 75.0, 1.0)
			xs[i] = r.x
	assert_int(xs.size()).is_equal(4)
	for x: float in xs:
		assert_float(x).is_between(-300.0, 1300.0)


func test_min_gap_holds_at_spawn() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var placed: Array[Rect2] = []
	for i: int in 30:
		var box: Vector2 = Vector2(rng.randf_range(150, 300), rng.randf_range(30, 80))
		var p: Variant = CloudField.find_spot(placed, box, Vector2(0, 3000), Vector2(100, 600), 40.0, rng)
		if p != null:
			placed.append(CloudField.rect_of(p, box))
	assert_int(placed.size()).is_greater(3)
	for a: int in placed.size():
		for b: int in range(a + 1, placed.size()):
			assert_bool(placed[a].grow(20.0).intersects(placed[b].grow(20.0))).is_false()


func test_far_layers_span_more() -> void:
	var near: Vector2 = CloudField.layer_span(2600.0, 1.0, 960.0)
	var far: Vector2 = CloudField.layer_span(2600.0, 0.625, 960.0)
	assert_float(near.x).is_equal_approx(0.0, EPS)
	assert_float(near.y).is_equal_approx(2600.0, EPS)
	assert_float(far.x).is_less(near.x)
	assert_float(far.y).is_greater(near.y)


func test_pick_by_weight() -> void:
	var a: CloudDef = CloudDef.new()
	var b: CloudDef = CloudDef.new()
	var list: Array[CloudDef] = [a, b]
	assert_object(CloudField.pick(list, PackedFloat32Array([3, 1]), 0.5)).is_same(a)
	assert_object(CloudField.pick(list, PackedFloat32Array([3, 1]), 0.9)).is_same(b)
	assert_object(CloudField.pick([] as Array[CloudDef], PackedFloat32Array(), 0.5)).is_null()


# ---------------- SK3: bodies ----------------

func _body(appear: float, set: float, drift: float = 0.0) -> SkyBodyDef:
	var d: SkyBodyDef = SkyBodyDef.new()
	d.appear_hour = appear
	d.set_hour = set
	d.drift_per_day = drift
	d.path_x = Vector2(0.3, 0.6)
	return d


func test_place_top_horizon_and_halfway() -> void:
	var d: SkyBodyDef = _body(13.0, 19.0)
	var top: Dictionary = SkyBody.place(d, 13.0, 0, 0.78)
	assert_bool(top.visible).is_true()
	assert_float(top.uv.y).is_equal_approx(0.0, EPS)
	var down: Dictionary = SkyBody.place(d, 19.0, 0, 0.78)
	assert_float(down.uv.y).is_equal_approx(0.78, EPS)
	var mid: Dictionary = SkyBody.place(d, 16.0, 0, 0.78)
	assert_float(mid.uv.y).is_equal_approx(0.39, EPS)
	assert_float(mid.t).is_equal_approx(0.5, EPS)


func test_hidden_before_appearing_and_after_setting() -> void:
	var d: SkyBodyDef = _body(13.0, 19.0)
	assert_bool(SkyBody.place(d, 12.5, 0).visible).is_false()
	assert_bool(SkyBody.place(d, 19.5, 0).visible).is_false()


func test_never_moves_up() -> void:
	var d: SkyBodyDef = _body(20.5, 5.0)
	var last: float = -1.0
	var h: float = 20.5
	while h < 29.0:
		var at: Dictionary = SkyBody.place(d, fposmod(h, 24.0), 0 if h < 24.0 else 1)
		assert_bool(at.visible).is_true()
		assert_float(at.uv.y).is_greater_equal(last)
		last = at.uv.y
		h += 0.25


func test_wraps_past_midnight() -> void:
	var moon: SkyBodyDef = _body(20.5, 5.0)
	var at: Dictionary = SkyBody.place(moon, 2.0, 1)
	assert_bool(at.visible).is_true()
	assert_float(at.t).is_equal_approx((2.0 + 24.0 - 20.5) / 8.5, EPS)


func test_drift_moves_times_on_each_day() -> void:
	var d: SkyBodyDef = _body(20.0, 4.0, 0.8)
	var t0: Vector2 = SkyBody.times(d, 0)
	var t3: Vector2 = SkyBody.times(d, 3)
	assert_float(t3.x - t0.x).is_equal_approx(2.4, EPS)
	assert_float(fposmod(t3.y - t0.y, 24.0)).is_equal_approx(2.4, EPS)
	assert_bool(SkyBody.place(d, 20.1, 0).visible).is_true()
	assert_bool(SkyBody.place(d, 20.1, 3).visible).is_false()  # comes over the top at 22:24 that day
	assert_bool(SkyBody.place(d, 22.5, 3).visible).is_true()


func test_phase_new_and_full() -> void:
	assert_float(SkyBody.lit_share(0.0)).is_equal_approx(0.0, EPS)
	assert_float(SkyBody.lit_share(0.5)).is_equal_approx(1.0, EPS)
	var d: SkyBodyDef = _body(20.0, 4.0)
	d.phase_days = 8.0
	d.phase_offset = 0.0
	assert_float(SkyBody.phase(d, 0)).is_equal_approx(0.0, EPS)
	assert_float(SkyBody.phase(d, 4)).is_equal_approx(0.5, EPS)
	assert_float(SkyBody.phase(d, 8)).is_equal_approx(0.0, EPS)


func test_day_count_wraps_and_survives_save() -> void:
	assert_int(WorldTime.days_passed(23.9, 0.1)).is_equal(1)
	assert_int(WorldTime.days_passed(10.0, 10.5)).is_equal(0)
	var was: int = Progress.day
	Progress.day = 7
	var d: Dictionary = Progress.to_dict()
	Progress.day = 0
	Progress.from_dict(d)
	assert_int(Progress.day).is_equal(7)
	Progress.day = was


func test_rim_points_from_body_to_centre() -> void:
	var sun: SkyBodyDef = _body(13.0, 19.0)
	sun.path_x = Vector2(0.8, 0.8)
	var look: AtmosphereDef = AtmosphereDef.new()
	var bodies: Array[SkyBodyDef] = [sun]
	var aimed: AtmosphereDef = SkyBody.aim(look, bodies, 13.5, 0, 0.78, 16.0 / 9.0)
	var at: Dictionary = SkyBody.place(sun, 13.5, 0, 0.78)
	var want: Vector2 = ((Vector2(0.5, 0.5) - (at.uv as Vector2)) * Vector2(16.0 / 9.0, 1.0)).normalized()
	assert_float(aimed.sun_vector().dot(want)).is_greater(0.999)
	assert_float(aimed.sun_strength).is_greater(0.0)
	assert_float(look.sun_strength).is_equal(0.0)  # the look itself is left alone


func test_no_body_up_at_night_no_rim() -> void:
	var night: AtmosphereDef = load("res://content/atmospheres/night.tres")
	var moon: SkyBodyDef = _body(20.5, 5.0)
	moon.phase_days = 8.0
	var bodies: Array[SkyBodyDef] = [moon]
	assert_float(SkyBody.aim(night, bodies, 12.0, 0, 0.78, 1.7).sun_strength).is_equal(0.0)
	moon.phase_offset = 0.0  # new moon (day 0, midnight): no light even while it's up
	assert_bool(SkyBody.place(moon, 0.0, 0).visible).is_true()
	assert_float(SkyBody.aim(night, bodies, 0.0, 0, 0.78, 1.7).sun_strength).is_equal_approx(0.0, EPS)


# ---------------- SK4: clouds through the day ----------------

func test_silver_lining() -> void:
	assert_float(SkyBody.silver(1.0, 0.05, 1.0)).is_equal(0.0)
	assert_float(SkyBody.silver(0.05, 0.05, 1.0)).is_greater(SkyBody.silver(0.2, 0.05, 1.0))
	assert_float(SkyBody.silver(0.0, 0.05, 1.0)).is_equal_approx(1.6, EPS)


func test_cloud_under_follows_the_cycle() -> void:
	var cyc: DayCycleDef = DayCycleDef.main()
	var base: AtmosphereDef = AtmosphereDef.new()
	base.cloud_under = Color(0.5, 0.6, 0.7, 1.0)
	assert_that(cyc.look_at(12.0, base).cloud_under).is_equal(base.cloud_under)
	var dusk: AtmosphereDef = load("res://content/atmospheres/dusk.tres")
	var half: Color = cyc.look_at(17.25, base).cloud_under  # halfway from 16:00 to dusk at 18:30
	var want: Color = base.cloud_under.lerp(dusk.cloud_under, 0.5)
	assert_float(half.r).is_equal_approx(want.r, 0.01)
	assert_float(half.g).is_equal_approx(want.g, 0.01)


func test_under_band_ignores_unset_cloud_under() -> void:
	var under: Color = Color(0.8, 0.8, 0.85)
	assert_that(Cloud.under_band(under, Color(0.2, 0.2, 0.2, 0.0))).is_equal(under)
	assert_float(Cloud.under_band(under, Color(0.5, 0.5, 0.5, 1.0)).r).is_equal_approx(0.4, EPS)


func test_weather_cover_never_removes_field_clouds() -> void:
	assert_float(CloudField.field_cover(0.6, 0.0, 1.0)).is_equal(0.6)
	assert_float(CloudField.field_cover(0.3, 0.9, 1.0)).is_equal(0.9)
	assert_float(CloudField.field_cover(0.3, 0.9, 0.0)).is_equal(0.3)


func test_phase_cloud_cover_defaults_to_rain() -> void:
	var w: WeatherDef = WeatherDef.new()
	w.phases = [WeatherPhase.make("in", 1.0, 0.5)]
	assert_float(WeatherDef.cloud_cover_at(w, 60.0 - 0.001)).is_equal_approx(0.5, 0.01)
	(w.phases[0] as WeatherPhase).cloud_cover = 0.9
	assert_float(WeatherDef.cloud_cover_at(w, 60.0 - 0.001)).is_equal_approx(0.9, 0.01)


# ---------------- SK5: stars ----------------

func test_no_stars_at_strength_zero() -> void:
	for y: float in [0.0, 0.2, 0.5, 0.9]:
		assert_float(SkyBody.star_at(y, 0.0, 0.75)).is_equal(0.0)


func test_stars_fade_in_from_the_top() -> void:
	assert_float(SkyBody.star_line(1.0, 0.75)).is_equal_approx(0.75, EPS)
	assert_float(SkyBody.star_at(0.8, 1.0, 0.75)).is_equal(0.0)
	assert_float(SkyBody.star_at(0.1, 1.0, 0.75)).is_greater(SkyBody.star_at(0.6, 1.0, 0.75))
	# At low strength only the top of the sky has any.
	assert_float(SkyBody.star_at(0.05, 0.2, 0.75)).is_greater(0.0)
	assert_float(SkyBody.star_at(0.3, 0.2, 0.75)).is_equal(0.0)


func test_stars_scroll_with_the_layer_at_their_depth() -> void:
	var layer: DepthLayer = auto_free(DepthLayer.new())
	for d: float in [-1000.0, -5000.0]:
		layer.name = "%d" % int(d)
		for view: float in [850.0, 600.0]:  # at the area's view, and zoomed in
			var on_screen: Array[Vector2] = []
			for cam: Vector2 in [Vector2(900, 700), Vector2(4300, 500)]:
				var sc: Vector3 = Backdrop.star_scroll(cam, view, view, 850.0, d, Tune.parallax)
				# Where a star at field point (4, 1) shows, from the screen's middle in screen heights.
				var star: Vector2 = (Vector2(4, 1) - Vector2(0.5, 0.5) - Vector2(sc.x, sc.y)) / sc.z
				layer.place(cam, view)
				on_screen.append(star - (layer.transform * Vector2(2000, 800) - cam) / view)
			# The star and a thing on the layer keep the same distance on screen.
			assert_vector(on_screen[0]).is_equal_approx(on_screen[1], Vector2(EPS, EPS))
	var rest: Vector3 = Backdrop.star_scroll(Vector2.ZERO, 850.0, 850.0, 850.0, -1000.0, 6.0)
	assert_vector(rest).is_equal_approx(Vector3(0, 0, 1), Vector3(EPS, EPS, EPS))


func test_star_fade_rides_the_horizon() -> void:
	for h: float in [0.5, 0.8, 1.3]:  # the camera low to high: the horizon moves on screen
		assert_float(SkyBody.star_at(SkyBody.sky_y(h - 0.15, h), 1.0, 0.8)).is_equal(0.0)
		assert_float(SkyBody.star_at(SkyBody.sky_y(h - 0.3, h), 1.0, 0.8)).is_equal_approx(0.1 / 0.28, EPS)
		assert_float(SkyBody.star_at(SkyBody.sky_y(h - 0.5, h), 1.0, 0.8)).is_equal(1.0)
	assert_float(SkyBody.sky_y(0.3, 1.0)).is_equal_approx(0.3, EPS)  # no horizon: from the screen's top, as before


func test_moon_thins_the_stars() -> void:
	assert_float(SkyBody.moon_thin(1.0, 1.0)).is_less(SkyBody.moon_thin(8.0, 1.0))
	assert_float(SkyBody.moon_thin(1.0, 0.0)).is_equal(1.0)
	assert_float(SkyBody.moon_thin(8.0, 1.0)).is_equal(1.0)


func test_cycle_gives_night_stars() -> void:
	var cyc: DayCycleDef = DayCycleDef.main()
	var night: AtmosphereDef = load("res://content/atmospheres/night.tres")
	assert_float(cyc.look_at(21.0, AtmosphereDef.new()).stars).is_equal_approx(night.stars, EPS)
	assert_float(cyc.look_at(12.0, AtmosphereDef.new()).stars).is_equal(0.0)


func test_horizon_glow_at_alpha_zero_is_nothing() -> void:
	assert_float(SkyBody.glow_at(0.7, 0.78, Color(1, 0.5, 0.3, 0.0), 0.1)).is_equal(0.0)
	assert_float(SkyBody.glow_at(0.77, 0.78, Color(1, 0.5, 0.3, 0.5), 0.1)).is_greater(0.3)
	assert_float(SkyBody.glow_at(0.9, 0.78, Color(1, 0.5, 0.3, 0.5), 0.1)).is_equal(0.0)


# ---------------- SK6: shooting stars ----------------

func test_rate_zero_never_fires() -> void:
	assert_float(ShootingStars.next_after(10.0, 0.0, 1)).is_equal(INF)
	var st: Dictionary = { "events": [], "next": -1.0, "n": 0, "seed": 1 }
	var t: float = 0.0
	while t < 600.0:
		ShootingStars.step(st, t, 3.0 * 0.0, 1.78)  # day: strength 0
		t += 0.5
	assert_int(int(st.n)).is_equal(0)


func test_mean_gap_close_to_rate() -> void:
	var t: float = 0.0
	var n: int = 0
	while n < 2000:
		t = ShootingStars.next_after(t, 3.0, 9 + n)
		n += 1
	assert_float(t / float(n)).is_between(17.0, 23.0)  # 60 / 3 = 20 s


func test_never_more_than_two_at_once() -> void:
	var st: Dictionary = { "events": [], "next": -1.0, "n": 0, "seed": 4 }
	var t: float = 0.0
	var most: int = 0
	while t < 300.0:
		ShootingStars.step(st, t, 60.0, 1.78)
		most = maxi(most, (st.events as Array).size())
		t += 0.05
	assert_int(most).is_less_equal(ShootingStars.MAX)
	assert_int(int(st.n)).is_greater(50)


func test_streak_life_and_motion() -> void:
	var e: Dictionary = ShootingStars.make(5, 0.0, 1.78)
	assert_bool(ShootingStars.streak_at(e, -0.1).visible).is_false()
	assert_bool(ShootingStars.streak_at(e, float(e.end) + 0.1).visible).is_false()
	var a: Dictionary = ShootingStars.streak_at(e, float(e.life) * 0.3)
	var b: Dictionary = ShootingStars.streak_at(e, float(e.life) * 0.6)
	var moved: Vector2 = (b.head as Vector2) - (a.head as Vector2)
	assert_float(moved.normalized().dot(e.dir)).is_greater(0.999)
	assert_float(a.bright).is_greater(0.0)
	assert_float((e.dir as Vector2).y).is_greater(0.0)  # heads down


# ---------------- the horizon ----------------

func test_path_runs_from_top_to_the_horizon() -> void:
	var d: SkyBodyDef = SkyBodyDef.new()
	d.appear_hour = 6.0
	d.set_hour = 18.0
	var at_top: Dictionary = SkyBody.place(d, 6.0, 0, 0.9, 0.2)
	var at_set: Dictionary = SkyBody.place(d, 18.0, 0, 0.9, 0.2)
	var half: Dictionary = SkyBody.place(d, 12.0, 0, 0.9, 0.2)
	assert_float((at_top.uv as Vector2).y).is_equal_approx(0.2, EPS)
	assert_float((at_set.uv as Vector2).y).is_equal_approx(0.9, EPS)
	assert_float((half.uv as Vector2).y).is_equal_approx(0.55, EPS)


## With an anchor in a moved and scaled layer, the horizon rides the anchor: in the area (the
## editor's line) and on screen (where the sky stops), whatever the layer's parallax.
func test_horizon_rides_its_anchor() -> void:
	var room: Node2D = auto_free(Node2D.new()) as Node2D
	var bd: Backdrop = Backdrop.new()
	bd.name = "-1000 sky"
	room.add_child(bd)
	var layer: Node2D = Node2D.new()
	layer.name = "Layer"
	layer.position = Vector2(0, 50)
	layer.scale = Vector2(2, 2)
	room.add_child(layer)
	var w: Node2D = Node2D.new()
	w.name = "W"
	w.position = Vector2(0, 100)
	layer.add_child(w)
	add_child(room)
	bd.horizon_on = true
	bd.horizon_y = 5.0
	assert_float(bd.horizon_area_y()).is_equal(5.0)  # no anchor: the area's own space
	bd.horizon_anchor = NodePath("../Layer/W")
	assert_float(bd.horizon_area_y()).is_equal_approx(50.0 + 2.0 * (100.0 + 5.0), EPS)
	var screen_y: float = (w.get_global_transform_with_canvas() * Vector2(0, 5)).y
	assert_float(bd.horizon_now()).is_equal_approx(screen_y / bd.get_viewport().get_visible_rect().size.y, EPS)
	layer.position.y += 30.0  # the layer parallaxes: the horizon follows
	assert_float(bd.horizon_now()).is_equal_approx((screen_y + 30.0) / bd.get_viewport().get_visible_rect().size.y, EPS)


func test_horizon_uv_follows_the_camera() -> void:
	# Water at y 826; a 540-tall view from y 400 puts it at (826 − 400) / 540 down the screen.
	assert_float(Backdrop.horizon_uv(826.0, Rect2(0, 400, 960, 540))).is_equal_approx(426.0 / 540.0, EPS)
	# The camera underwater: the horizon is above the screen (negative).
	assert_float(Backdrop.horizon_uv(826.0, Rect2(0, 900, 960, 540))).is_less(0.0)


func test_bodies_fade_in_and_out() -> void:
	assert_float(SkyBody.fade_at(0.0, 8.0, 0.75)).is_equal(0.0)
	assert_float(SkyBody.fade_at(0.375, 8.0, 0.75)).is_equal_approx(0.5, EPS)
	assert_float(SkyBody.fade_at(4.0, 8.0, 0.75)).is_equal(1.0)
	assert_float(SkyBody.fade_at(8.0, 8.0, 0.75)).is_equal(0.0)
	assert_float(SkyBody.fade_at(0.0, 8.0, 0.0)).is_equal(1.0)  # no fade: it pops
	# Its light fades with it.
	var d: SkyBodyDef = SkyBodyDef.new()
	d.appear_hour = 6.0
	d.set_hour = 18.0
	var early: float = SkyBody.strength(d, SkyBody.place(d, 6.2, 0), 0.5)
	var mid: float = SkyBody.strength(d, SkyBody.place(d, 12.0, 0), 0.5)
	assert_float(early).is_less(mid * 0.5)


func test_glint_fades_with_its_body() -> void:
	var d: SkyBodyDef = SkyBodyDef.new()
	d.appear_hour = 6.0
	d.set_hour = 18.0
	var bodies: Array[SkyBodyDef] = [d]
	var mid: float = float(SkyBody.glint(bodies, 12.0, 0, 0.8).strength)
	var late: float = float(SkyBody.glint(bodies, 17.9, 0, 0.8).strength)
	assert_float(late).is_less(mid * 0.2)
	assert_float(late).is_greater(0.0)


func test_glint_takes_the_disc_colour() -> void:
	var sun: SkyBodyDef = SkyBodyDef.new()
	sun.appear_hour = 6.0
	sun.set_hour = 18.0
	sun.fade_hours = 0.0
	var bodies: Array[SkyBodyDef] = [sun]
	assert_that(SkyBody.glint(bodies, 7.0, 0, 0.8).color).is_equal(SkyBody.disc_color(sun, 1.0 / 12.0))
	# High up: its own colour; at the horizon: its low colour.
	assert_that(SkyBody.disc_color(sun, 0.1)).is_equal(Color(sun.color, 1.0))
	assert_that(SkyBody.disc_color(sun, 1.0)).is_equal(Color(sun.low_color, 1.0))


func test_reflect_span_mirrors_the_lit_part() -> void:
	var sun: SkyBodyDef = SkyBodyDef.new()
	assert_vector(SkyBody.reflect_span(sun, 0.5, 0.5)).is_equal_approx(Vector2(0, 1), Vector2(EPS, EPS))
	assert_float(SkyBody.reflect_span(sun, 1.0, 0.5).y).is_equal_approx(1.08, EPS)  # squashed wider at the horizon
	var moon: SkyBodyDef = SkyBodyDef.new()
	moon.kind = SkyBodyDef.Kind.MOON
	moon.phase_days = 8.0
	assert_vector(SkyBody.reflect_span(moon, 0.5, 0.5)).is_equal_approx(Vector2(0, 1), Vector2(EPS, EPS))  # full
	assert_vector(SkyBody.reflect_span(moon, 0.5, 0.25)).is_equal_approx(Vector2(0.5, 0.5), Vector2(EPS, EPS))  # waxing half: right
	assert_vector(SkyBody.reflect_span(moon, 0.5, 0.75)).is_equal_approx(Vector2(-0.5, 0.5), Vector2(EPS, EPS))  # waning half: left
	assert_float(SkyBody.reflect_span(moon, 0.5, 0.0).y).is_equal_approx(0.0, EPS)  # new: nothing


func test_no_reflection_when_most_is_dark() -> void:
	assert_float(SkyBody.reflect_k(0.2)).is_equal(0.0)
	assert_float(SkyBody.reflect_k(0.25)).is_equal(0.0)
	assert_float(SkyBody.reflect_k(0.5)).is_equal(1.0)
	var moon: SkyBodyDef = SkyBodyDef.new()
	moon.kind = SkyBodyDef.Kind.MOON
	moon.appear_hour = 20.0
	moon.set_hour = 4.0
	moon.phase_days = 8.0
	moon.fade_hours = 0.0
	var bodies: Array[SkyBodyDef] = [moon]
	# Full on day 0 (the default phase offset), new on day 4.
	assert_bool(SkyBody.glint(bodies, 23.0, 4, 0.8).is_empty()).is_true()  # 13% lit: a thin crescent
	assert_bool(SkyBody.glint(bodies, 23.0, 0, 0.8).is_empty()).is_false()  # 86% lit


# ---------------- debug keys: the clock's pace and the wind ----------------

func test_clock_speed_steps_without_jumps() -> void:
	assert_float(WorldTime.stepped_speed(1.0, 1)).is_equal(2.0)
	assert_float(WorldTime.stepped_speed(1.0, -1)).is_equal(0.5)
	assert_float(WorldTime.stepped_speed(0.5, -1)).is_equal(0.0)
	assert_float(WorldTime.stepped_speed(0.0, -1)).is_equal(0.0)
	assert_float(WorldTime.stepped_speed(64.0, 1)).is_equal(64.0)
	assert_float(WorldTime.stepped_speed(3.0, 1)).is_equal(4.0)  # off the list: from the nearest
	# Faster runs the hours on, smoothly (no whole-hour step).
	var h: float = WorldTime.advance(10.0, 1.0 * 8.0, 2.0)
	assert_float(h).is_equal_approx(10.0 + 8.0 * 24.0 / 120.0, EPS)


func test_hand_wind_wins_over_weather_and_rain() -> void:
	var rain0: float = WorldWeather.debug_rain
	var wind0: float = WorldWeather.debug_wind
	WorldWeather.debug_rain = 0.8
	WorldWeather.debug_wind = -1.0
	assert_float(WorldWeather.wind_level()).is_equal(0.8)
	WorldWeather.debug_wind = 0.3
	assert_float(WorldWeather.wind_level()).is_equal(0.3)
	WorldWeather.debug_rain = rain0
	WorldWeather.debug_wind = wind0


func test_outdoor_areas_show_weather() -> void:
	assert_bool(Area.shows_weather(false, 1.0, Area.WeatherOverride.WORLD)).is_true()
	assert_bool(Area.shows_weather(true, 1.0, Area.WeatherOverride.WORLD)).is_false()  # a room
	assert_bool(Area.shows_weather(false, 0.0, Area.WeatherOverride.WORLD)).is_false()  # sheltered
	assert_bool(Area.shows_weather(false, 1.0, Area.WeatherOverride.DRY)).is_false()


func test_hand_wind_blows_without_a_storm() -> void:
	var w: Dictionary = Area.wind_with_weather({}, Area.HAND_WIND, 1.0)
	assert_float(float(w.strength)).is_greater(100.0)
