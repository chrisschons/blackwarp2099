extends GdUnitTestSuite
## plans/oil-and-tears.md OS1 (the film: OilFilmDef, Water.film, OilSlick).

const EPS: float = 0.0001


func _film() -> OilFilmDef:
	return OilFilmDef.new()


func _samples(f: OilFilmDef, t: float) -> Array[Color]:
	var out: Array[Color] = []
	for y: int in 12:
		for x: int in 12:
			out.append(f.film_at(Vector2(x * 37.0, y * 41.0), t))
	return out


func _distinct(cols: Array[Color]) -> int:
	var seen: Dictionary = {}
	for c: Color in cols:
		seen[Vector3i(roundi(c.r * 1000.0), roundi(c.g * 1000.0), roundi(c.b * 1000.0))] = true
	return seen.size()


# OS1: the slick.

func test_with_tones_the_film_has_only_that_many_colours() -> void:
	var f: OilFilmDef = _film()
	f.tones = 4
	assert_int(_distinct(_samples(f, 3.0))).is_less_equal(4)
	var all: Array[Color] = []
	for i: int in 200:
		all.append(f.color_of(i / 199.0))
	assert_int(_distinct(all)).is_equal(4)


func test_smooth_film_has_many_colours() -> void:
	var f: OilFilmDef = _film()
	f.tones = 0
	assert_int(_distinct(_samples(f, 3.0))).is_greater(20)


func test_stepped_keeps_the_middle_of_each_step() -> void:
	assert_float(OilFilmDef.stepped(0.0, 4)).is_equal_approx(0.125, EPS)
	assert_float(OilFilmDef.stepped(1.0, 4)).is_equal_approx(0.875, EPS)
	assert_float(OilFilmDef.stepped(0.3, 0)).is_equal(0.3)


func test_thin_film_is_dark() -> void:
	var f: OilFilmDef = _film()
	f.tones = 0
	var c: Color = f.color_of(0.0)
	assert_float(c.get_luminance()).is_less(0.06)
	assert_float(f.color_of(0.8).get_luminance()).is_greater(c.get_luminance())


func test_speed_zero_is_still() -> void:
	var f: OilFilmDef = _film()
	f.speed = 0.0
	for i: int in 10:
		var w: Vector2 = Vector2(i * 53.0, i * 29.0)
		assert_float(f.thickness(w, 0.0)).is_equal(f.thickness(w, 1000.0))
	f.speed = 0.05
	var moved: int = 0
	for i: int in 10:
		var w: Vector2 = Vector2(i * 53.0, i * 29.0)
		if not is_equal_approx(f.thickness(w, 0.0), f.thickness(w, 60.0)):
			moved += 1
	assert_int(moved).is_greater(5)


func test_thickness_is_in_range_and_varies() -> void:
	var f: OilFilmDef = _film()
	var lo: float = 1.0
	var hi: float = 0.0
	for i: int in 300:
		var th: float = f.thickness(Vector2(i * 13.7, i * 7.3), 0.0)
		assert_float(th).is_between(0.0, 1.0)
		lo = minf(lo, th)
		hi = maxf(hi, th)
	assert_float(hi - lo).is_greater(0.3)


func test_water_and_slick_draw_the_same_film() -> void:
	var f: OilFilmDef = _film()
	f.scale = 300.0
	f.phase = Vector3(0, 0.33, 0.67)
	var w: Water = Water.new()
	w.film = f
	add_child(w)
	var s: OilSlick = OilSlick.new()
	var p: Polygon2D = Polygon2D.new()
	p.polygon = PackedVector2Array([Vector2(0, 0), Vector2(100, 0), Vector2(100, 10), Vector2(0, 10)])
	s.add_child(p)
	s.film = f
	add_child(s)
	var a: ShaderMaterial = w.body_material()
	var b: ShaderMaterial = s.film_material()
	assert_bool(a.get_shader_parameter(&"film_on")).is_true()
	for u: String in OilFilmDef.UNIFORMS:
		assert_that(a.get_shader_parameter(StringName(u))).is_equal(b.get_shader_parameter(StringName(u)))
	assert_str(a.shader.code).contains("oil.gdshaderinc")
	assert_str(b.shader.code).contains("oil.gdshaderinc")
	assert_str(a.shader.code).contains("oily_top(water, world, churn)")  # (film_thickness(w, TIME) with no churn)
	assert_str(b.shader.code).contains("film_thickness(world, TIME)")
	assert_int(int(b.get_shader_parameter(&"edge_count"))).is_equal(4)
	w.queue_free()
	s.queue_free()


func test_no_film_on_plain_water() -> void:
	var w: Water = Water.new()
	add_child(w)
	assert_bool(w.body_material().get_shader_parameter(&"film_on")).is_false()
	w.queue_free()


func test_the_film_covers_the_top_of_the_water_and_fades_down() -> void:
	assert_float(Water.film_share(0.0, 0.8, 40.0)).is_equal_approx(0.8, EPS)
	assert_float(Water.film_share(20.0, 0.8, 40.0)).is_equal_approx(0.4, EPS)
	assert_float(Water.film_share(40.0, 0.8, 40.0)).is_equal(0.0)
	assert_float(Water.film_share(0.0, 0.0, 40.0)).is_equal(0.0)


func test_long_outlines_are_thinned() -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in 100:
		pts.append(Vector2.from_angle(i * TAU / 100.0) * 50.0)
	assert_int(OilSlick.thinned(pts, OilSlick.MAX_POINTS).size()).is_equal(OilSlick.MAX_POINTS)
	assert_int(OilSlick.thinned(pts.slice(0, 10), OilSlick.MAX_POINTS).size()).is_equal(10)


# OS2: oil falls and oil pools.

func test_the_seam_is_the_pool_at_the_bottom_and_the_fall_above_it() -> void:
	var fall: Color = Color(0.1, 0.08, 0.07)
	var pool: Color = Color(0.4, 0.2, 0.6)
	assert_that(FallDef.seamed(fall, pool, 0.0, 0.12, 300.0)).is_equal(pool)
	assert_that(FallDef.seamed(fall, pool, 36.0, 0.12, 300.0)).is_equal(fall)
	assert_that(FallDef.seamed(fall, pool, 200.0, 0.12, 300.0)).is_equal(fall)
	var mid: Color = FallDef.seamed(fall, pool, 18.0, 0.12, 300.0)
	assert_float(mid.r).is_equal_approx(0.25, EPS)
	assert_that(FallDef.seamed(fall, pool, 0.0, 0.0, 300.0)).is_equal(fall)


func test_no_film_above_the_creep_and_its_band() -> void:
	var len: float = 400.0
	var top: float = 0.35 * len
	for i: int in 40:
		var line: float = FallDef.creep_line(i * 3.7 - 60.0, i * 0.9, len, 0.35, 0.5, 0.15)
		assert_float(line).is_less_equal(top + EPS)
		assert_float(line).is_greater(0.0)
		assert_float(FallDef.film_share(top + FallDef.CREEP_BAND, line)).is_equal(0.0)
		assert_float(FallDef.film_share(0.0, line)).is_equal(1.0)
	assert_float(FallDef.creep_line(0.0, 0.0, len, 0.0, 0.5, 0.15)).is_equal(0.0)
	assert_float(FallDef.film_share(0.0, 0.0)).is_equal(0.0)


func test_the_creep_wanders() -> void:
	var a: float = FallDef.creep_line(10.0, 0.0, 400.0, 0.35, 0.5, 0.15)
	var b: float = FallDef.creep_line(10.0, 20.0, 400.0, 0.35, 0.5, 0.15)
	var c: float = FallDef.creep_line(40.0, 0.0, 400.0, 0.35, 0.5, 0.15)
	assert_bool(is_equal_approx(a, b) and is_equal_approx(a, c)).is_false()


func test_the_churn_darkens_near_the_landing_and_not_past_its_radius() -> void:
	assert_float(Water.churn_at(0.0, 120.0, 1.0)).is_equal(1.0)
	assert_float(Water.churn_at(50.0, 120.0, 1.0)).is_equal(1.0)
	assert_float(Water.churn_at(90.0, 120.0, 1.0)).is_between(0.01, 0.99)
	assert_float(Water.churn_at(120.0, 120.0, 1.0)).is_equal(0.0)
	assert_float(Water.churn_at(400.0, 120.0, 1.0)).is_equal(0.0)
	assert_float(Water.churn_at(0.0, 120.0, 0.0)).is_equal(0.0)


func _filmy_look() -> FallDef:
	var l: FallDef = (load("res://content/falls/oil.tres") as FallDef).duplicate()
	l.film = load("res://content/oil/slick.tres")
	l.creep_height = 0.35
	return l


func test_the_film_option_reaches_the_fall_shader() -> void:
	var water: FallDef = load("res://content/falls/water.tres")
	assert_object(water.film).is_null()
	var m: ShaderMaterial = ShaderMaterial.new()
	water.apply(m)
	assert_bool(m.get_shader_parameter(&"film_on")).is_false()
	_filmy_look().apply(m)
	assert_bool(m.get_shader_parameter(&"film_on")).is_true()


func test_the_oil_fall_is_deep_purple_with_black_edges() -> void:
	var oil: FallDef = load("res://content/falls/oil.tres")
	assert_object(oil.film).is_null()
	assert_float(oil.foam.get_luminance()).is_less(0.05)
	assert_float(oil.base.b).is_greater(oil.base.g)
	assert_float(oil.base.r).is_greater(oil.base.g)
	assert_float(oil.base_alpha).is_equal(1.0)
	assert_dict(oil.bottom_effects("water")).is_empty()
	assert_object(oil.enter_effect).is_null()


func _oil_scene() -> Array:
	var root: Node2D = auto_free(Node2D.new())
	var w: Water = Water.new()
	w.right = 1000.0
	w.surface_y = 500.0
	w.film = load("res://content/oil/slick.tres")
	w.film_amount = 0.8
	root.add_child(w)
	var f: Waterfall = Waterfall.new()
	f.position = Vector2(300, 100)
	f.lip_push = 0.0
	f.look = _filmy_look()
	root.add_child(f)
	add_child(root)
	f._reshape()
	return [root, w, f]


func test_an_oil_fall_into_an_oily_pool_blends_into_it_and_churns_it() -> void:
	var s: Array = _oil_scene()
	var w: Water = s[1]
	var f: Waterfall = s[2]
	var m: ShaderMaterial = f._mat
	assert_object(f.lands_in).is_same(w)
	assert_bool(m.get_shader_parameter(&"pool_on")).is_true()
	assert_that(m.get_shader_parameter(&"pool_color")).is_equal(w.surface_color)
	f._build_bottom()
	assert_float(w.churn().z).is_equal(1.0)
	assert_float(w.churn().x).is_equal_approx(300.0, 2.0)
	assert_that(m.get_shader_parameter(&"pool_churn")).is_equal(w.churn())
	f._clear_bottom()
	assert_float(w.churn().z).is_equal(0.0)


func test_pollution_moves_the_creep_and_the_pool_together() -> void:
	var s: Array = _oil_scene()
	var w: Water = s[1]
	var f: Waterfall = s[2]
	var m: ShaderMaterial = f._mat
	f.set_pollution(0.0)
	assert_float(float(m.get_shader_parameter(&"creep_height"))).is_equal(0.0)
	assert_float(w.film_amount).is_equal(0.0)
	assert_bool(w.body_material().get_shader_parameter(&"film_on")).is_false()
	f.set_pollution(1.0)
	assert_float(float(m.get_shader_parameter(&"creep_height"))).is_equal_approx(0.35, EPS)
	assert_float(w.film_amount).is_equal_approx(0.8, EPS)
	f.set_pollution(0.5)
	assert_float(float(m.get_shader_parameter(&"creep_height"))).is_equal_approx(0.175, EPS)
	assert_float(w.film_amount).is_equal_approx(0.4, EPS)
	assert_float(float(m.get_shader_parameter(&"pool_film"))).is_equal_approx(0.4, EPS)


func test_the_base_halftone_grows_with_the_noise() -> void:
	assert_float(FallDef.dot_radius(0.2, 0.7)).is_equal(0.0)
	assert_float(FallDef.dot_radius(0.9, 0.7)).is_equal_approx(0.525, EPS)
	assert_float(FallDef.dot_radius(0.55, 0.7)).is_between(0.01, 0.52)
	assert_float(FallDef.dot_radius(0.9, 0.0)).is_equal(0.0)
	var m: ShaderMaterial = ShaderMaterial.new()
	(load("res://content/falls/oil.tres") as FallDef).apply(m)
	assert_float(float(m.get_shader_parameter(&"dots"))).is_greater(0.0)
	(load("res://content/falls/water.tres") as FallDef).apply(m)
	assert_float(float(m.get_shader_parameter(&"dots"))).is_equal(0.0)


func test_denser_dots_cover_more() -> void:
	var covered: Array[int] = [0, 0, 0]
	var dens: Array[float] = [0.0, 0.5, 1.0]
	for i: int in 3:
		for k: int in 101:
			if FallDef.dot_radius(k / 100.0, 0.7, dens[i]) > 0.0:
				covered[i] += 1
	assert_int(covered[0]).is_less(covered[1])
	assert_int(covered[1]).is_less(covered[2])
	assert_int(covered[2]).is_greater(90)


func test_the_oil_fall_has_stars_and_water_doesnt() -> void:
	var m: ShaderMaterial = ShaderMaterial.new()
	(load("res://content/falls/oil.tres") as FallDef).apply(m)
	assert_bool(m.get_shader_parameter(&"stars")).is_true()
	(load("res://content/falls/water.tres") as FallDef).apply(m)
	assert_bool(m.get_shader_parameter(&"stars")).is_false()
	assert_str(FileAccess.get_file_as_string("res://fx/fall.gdshaderinc")).contains("vec2 sp = vec2(suv.x * SCREEN_PIXEL_SIZE.y")


func test_brush_strokes_are_thick_at_the_edge_and_break_up_away_from_it() -> void:
	assert_float(FallDef.brush_cut(0.0, 18.0, 6.0, 1.0)).is_less(0.35)
	assert_float(FallDef.brush_cut(0.0, 18.0, 6.0, 0.0)).is_greater(FallDef.brush_cut(0.0, 18.0, 6.0, 1.0))
	assert_float(FallDef.brush_cut(9.0, 18.0, 6.0)).is_between(0.4, 1.0)
	assert_float(FallDef.brush_cut(18.0, 18.0, 6.0)).is_greater(1.0)
	assert_float(FallDef.brush_cut(-3.0, 18.0, 6.0)).is_between(0.4, 1.0)
	assert_float(FallDef.brush_cut(-6.0, 18.0, 6.0)).is_greater(1.0)


func test_a_pool_takes_its_stars_and_halftone_from_a_fall_look() -> void:
	var w: Water = Water.new()
	add_child(w)
	var m: ShaderMaterial = w.body_material()
	assert_bool(m.get_shader_parameter(&"stars")).is_false()
	assert_float(float(m.get_shader_parameter(&"dots"))).is_equal(0.0)
	var look: FallDef = load("res://content/falls/oil.tres")
	w.space_from = look
	assert_bool(m.get_shader_parameter(&"stars")).is_equal(look.stars)
	assert_float(float(m.get_shader_parameter(&"dots"))).is_equal(look.dots)
	assert_float(float(m.get_shader_parameter(&"dot_density"))).is_equal(look.dot_density)
	assert_float(float(m.get_shader_parameter(&"star_drift"))).is_equal(look.star_drift)
	assert_float(FallDef.new().star_drift).is_equal(2.0)
	w.star_refract = 2.0
	assert_float(float(m.get_shader_parameter(&"star_refract"))).is_equal(2.0)
	w.queue_free()


func test_both_bend_the_stars() -> void:
	var m: ShaderMaterial = ShaderMaterial.new()
	(load("res://content/falls/oil.tres") as FallDef).apply(m)
	assert_float(float(m.get_shader_parameter(&"star_refract"))).is_greater(0.0)
	var w: Water = auto_free(Water.new())
	assert_float(w.star_refract).is_greater(1.0)
