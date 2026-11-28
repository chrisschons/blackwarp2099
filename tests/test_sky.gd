extends GdUnitTestSuite
## plans/sky.md: the cloud outline (SK1), the cloud field (SK2), the sky bodies (SK3), the cloud
## light (SK4), the stars (SK5) and the shooting stars (SK6).

const EPS: float = 0.001


## The bank preset as a faceted cloud (the faceted outline's tests).
func _bank() -> CloudDef:
	var d: CloudDef = (load("res://content/clouds/bank.tres") as CloudDef).duplicate()
	d.style = CloudDef.Style.FACETED
	return d


func _heap() -> CloudDef:
	return load("res://content/clouds/heap.tres") as CloudDef


func _plain() -> CloudDef:
	var d: CloudDef = CloudDef.new()
	d.tiers = 1
	d.strands = 1
	return d


# ---------------- SK1: the outline ----------------

func test_base_is_flat_within_the_wobble() -> void:
	for flat: float in [1.0, 0.9, 0.5]:
		var d: CloudDef = _plain()
		d.flat_base = flat
		var b: Dictionary = CloudShape.build(d, 7)
		var reach: float = CloudShape.WOBBLE * float(b.height) * (1.0 - flat) + EPS
		for v: Vector2 in (b.base as PackedVector2Array):
			assert_float(absf(v.y)).is_less_equal(reach)


func test_ruler_flat_base_is_exactly_flat() -> void:
	var d: CloudDef = _plain()
	d.flat_base = 1.0
	for v: Vector2 in (CloudShape.build(d, 3).base as PackedVector2Array):
		assert_float(v.y).is_equal_approx(0.0, EPS)


func test_no_top_point_lies_below_the_base() -> void:
	for seed: int in [1, 2, 3, 44, 900]:
		var b: Dictionary = CloudShape.build(_bank(), seed)
		var base: PackedVector2Array = b.base
		for v: Vector2 in (b.top as PackedVector2Array):
			assert_float(v.y).is_less(CloudShape.y_on(base, v.x))


func test_top_points_are_a_facet_apart() -> void:
	var d: CloudDef = _plain()
	var top: PackedVector2Array = CloudShape.build(d, 5).top
	for i: int in range(1, top.size()):
		assert_float(top[i].x - top[i - 1].x).is_equal_approx(d.facet, EPS)


func test_tail_ends_within_tail_thin_of_a_point() -> void:
	var d: CloudDef = _plain()
	var b: Dictionary = CloudShape.build(d, 9)
	var top: PackedVector2Array = b.top
	var base: PackedVector2Array = b.base
	var end_top: Vector2 = top[top.size() - 1]
	var end_base: Vector2 = base[base.size() - 1]
	assert_float(end_base.y - end_top.y).is_less_equal(d.tail_thin + EPS)
	# The head is far thicker than the tail's end.
	assert_float(base[0].y - top[0].y).is_greater(d.tail_thin * 4.0)


func test_wind_side_mirrors_the_outline() -> void:
	var d: CloudDef = _bank()
	var r: PackedVector2Array = CloudShape.outline(d, 12, 1)
	var l: PackedVector2Array = CloudShape.outline(d, 12, -1)
	assert_int(l.size()).is_equal(r.size())
	for i: int in r.size():
		var m: Vector2 = l[r.size() - 1 - i]
		assert_float(m.x).is_equal_approx(-r[i].x, EPS)
		assert_float(m.y).is_equal_approx(r[i].y, EPS)


func test_same_seed_same_outline() -> void:
	var d: CloudDef = _bank()
	assert_array(Array(CloudShape.outline(d, 77))).is_equal(Array(CloudShape.outline(d, 77)))
	assert_array(Array(CloudShape.outline(d, 77))).is_not_equal(Array(CloudShape.outline(d, 78)))


func test_two_tiers_give_two_flat_bases() -> void:
	var d: CloudDef = _plain()
	d.tiers = 2
	d.flat_base = 1.0
	var b: Dictionary = CloudShape.build(d, 4)
	var bases: Array = []
	for k: int in (b.kinds as Array).size():
		if b.kinds[k] == &"tier":
			bases.append(b.bases[k])
	assert_int(bases.size()).is_equal(2)
	assert_float(absf(bases[0] - bases[1])).is_greater(1.0)
	# Each tier's base points sit on its base line.
	for k: int in (b.kinds as Array).size():
		var p: PackedVector2Array = b.pieces[k]
		var hs: PackedFloat32Array = b.heights[k]
		for i: int in p.size():
			if hs[i] == 0.0:
				assert_float(p[i].y).is_equal_approx(b.bases[k], EPS)


func test_strands_add_pieces_that_end_in_a_point() -> void:
	var d: CloudDef = _plain()
	d.strands = 3
	var b: Dictionary = CloudShape.build(d, 6)
	assert_int((b.kinds as Array).count(&"strand")).is_equal(2)


func test_normals_point_out_either_winding() -> void:
	var sq: PackedVector2Array = [Vector2(0, 0), Vector2(10, 0), Vector2(10, -10), Vector2(0, -10)]
	var n: PackedVector2Array = CloudShape.normals(sq)
	assert_vector(n[0]).is_equal_approx(Vector2(0, 1), Vector2(EPS, EPS))  # the base faces down
	assert_vector(n[2]).is_equal_approx(Vector2(0, -1), Vector2(EPS, EPS))  # the top faces up
	sq.reverse()
	n = CloudShape.normals(sq)
	assert_vector(n[0]).is_equal_approx(Vector2(0, -1), Vector2(EPS, EPS))  # reversed, edge 0 is the top


func test_geometry_triangulates_every_piece() -> void:
	for path: String in ["bank", "streak", "heap"]:
		var d: CloudDef = load("res://content/clouds/%s.tres" % path)
		for seed: int in [1, 2, 3, 4, 5, 6, 7, 8]:
			var b: Dictionary = CloudShape.build(d, seed)
			for k: int in (b.pieces as Array).size():
				if b.kinds[k] == &"arc":  # an open ink line, not a fill
					continue
				assert_bool(Geometry2D.triangulate_polygon(b.pieces[k]).is_empty()).is_false()


func test_puffy_base_is_flat_and_nothing_hangs_below() -> void:
	for seed: int in [1, 2, 3, 44, 900]:
		var b: Dictionary = CloudShape.build(_heap(), seed)
		assert_int((b.base as PackedVector2Array).size()).is_greater_equal(2)
		for p: PackedVector2Array in (b.pieces as Array):
			for v: Vector2 in p:
				assert_float(v.y).is_less_equal(EPS)


func test_puffy_is_the_same_for_a_seed() -> void:
	var a: Dictionary = CloudShape.build(_heap(), 31)
	var b: Dictionary = CloudShape.build(_heap(), 31)
	assert_int((a.pieces as Array).size()).is_equal((b.pieces as Array).size())
	assert_array(Array(a.pieces[0])).is_equal(Array(b.pieces[0]))


func test_puffy_draws_puffs_back_to_front_with_the_edge_last() -> void:
	var d: CloudDef = _heap().duplicate()
	d.shade = 0.32
	var b: Dictionary = CloudShape.build(d, 5)
	var kinds: Array = b.kinds
	assert_that(kinds[0]).is_equal(&"core")
	assert_that(kinds[kinds.size() - 1]).is_equal(&"edge")
	assert_int(kinds.count(&"puff")).is_greater(4)
	assert_int(kinds.count(&"shade")).is_greater(0)
	# Shades sit in the underside colour (own height 0).
	for k: int in kinds.size():
		if kinds[k] == &"shade":
			for h: float in (b.heights[k] as PackedFloat32Array):
				assert_float(h).is_equal(0.0)


func test_puffy_wind_side_mirrors() -> void:
	var r: Dictionary = CloudShape.build(_heap(), 8, 1)
	var l: Dictionary = CloudShape.build(_heap(), 8, -1)
	var rx: float = 0.0
	var lx: float = 0.0
	for v: Vector2 in (r.pieces[0] as PackedVector2Array):
		rx = maxf(rx, v.x)
	for v: Vector2 in (l.pieces[0] as PackedVector2Array):
		lx = minf(lx, v.x)
	assert_float(lx).is_equal_approx(-rx, EPS)


func test_geometry_draws_shades_without_ink() -> void:
	var d: CloudDef = _heap().duplicate()
	d.shade = 0.32
	var b: Dictionary = CloudShape.build(d, 5)
	var only_fills: Dictionary = { "pieces": [], "heights": [], "globals": [], "kinds": [] }
	for k: int in (b.kinds as Array).size():
		if b.kinds[k] == &"shade":
			for key: String in ["pieces", "heights", "globals", "kinds"]:
				(only_fills[key] as Array).append(b[key][k])
	var g: Dictionary = Cloud.geometry(only_fills, 6.0, 2.0, Color.BLACK)
	for uv: Vector2 in (g.uvs as PackedVector2Array):
		assert_float(uv.x).is_greater_equal(0.0)  # no rim (−2) or ink (−1)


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


func test_horizon_uv_follows_the_camera() -> void:
	# Water at y 826; a 540-tall view from y 400 puts it at (826 − 400) / 540 down the screen.
	assert_float(Backdrop.horizon_uv(826.0, Rect2(0, 400, 960, 540))).is_equal_approx(426.0 / 540.0, EPS)
	# The camera underwater: the horizon is above the screen (negative).
	assert_float(Backdrop.horizon_uv(826.0, Rect2(0, 900, 960, 540))).is_less(0.0)
