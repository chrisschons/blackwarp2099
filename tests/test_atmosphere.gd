extends GdUnitTestSuite
## Depth layers named by depth and the simplified atmosphere (plans/complete/atmosphere.md).


func test_depth_from_names() -> void:
	assert_float(DepthLayer.depth_from_name("-300")).is_equal(-300.0)
	assert_float(DepthLayer.depth_from_name("-300 hills")).is_equal(-300.0)
	assert_float(DepthLayer.depth_from_name("200 rocks")).is_equal(200.0)
	assert_float(DepthLayer.depth_from_name("0 play")).is_equal(0.0)
	assert_float(DepthLayer.depth_from_name("hills")).is_equal(0.0)
	assert_float(DepthLayer.depth_from_name("hills 300")).is_equal(0.0)  # the number must come first
	assert_bool(DepthLayer.has_depth_name("hills")).is_false()
	assert_bool(DepthLayer.has_depth_name("-1000")).is_true()


func test_unnamed_layer_warns_and_counts_as_play() -> void:
	var l: DepthLayer = auto_free(DepthLayer.new())
	l.name = "hills"
	assert_float(l.depth).is_equal(0.0)
	assert_array(l._get_configuration_warnings()).has_size(1)
	l.name = "-300 hills"
	assert_float(l.depth).is_equal(-300.0)
	assert_array(l._get_configuration_warnings()).is_empty()


func test_parallax_matches_the_old_z() -> void:  # -1000 scales like the old z 20
	assert_float(DepthLayer.z_of(-1000.0)).is_equal(20.0)
	assert_float(DepthLayer.z_of(-100.0)).is_equal(2.0)
	assert_float(DepthLayer.z_of(600.0)).is_equal(-12.0)
	var l: DepthLayer = auto_free(DepthLayer.new())
	l.name = "-1000"
	l.true_depth = true
	assert_float(l.scale_for(540.0)).is_equal_approx(DepthLayer.depth_scale(20.0, 540.0 / DepthLayer.VIEW_PER_Z), 0.0001)


func test_parallax2d_depth_from_name() -> void:
	var p: Parallax2D = auto_free(Parallax2D.new())
	p.name = "-600 Decor"
	assert_float(Area.depth_of(p)).is_equal(-600.0)


func test_amount_behind() -> void:
	var a: AtmosphereDef = _air(100, 100)
	assert_float(a.look(0.0).amount).is_equal(0.0)
	assert_float(a.look(-500.0).amount).is_equal_approx(0.5, 0.0001)
	assert_float(a.look(-1000.0).amount).is_equal_approx(1.0, 0.0001)
	assert_float(a.look(-3000.0).amount).is_equal_approx(1.0, 0.0001)  # beyond full: stays full
	a.background_strength = 50
	assert_float(a.look(-1000.0).amount).is_equal_approx(0.5, 0.0001)
	assert_float(a.look(-500.0).amount).is_equal_approx(0.25, 0.0001)
	assert_object(a.look(-500.0).color).is_equal(a.background)


func test_amount_in_front() -> void:
	var a: AtmosphereDef = _air(100, 40)
	assert_float(a.look(500.0).amount).is_equal_approx(0.2, 0.0001)
	assert_float(a.look(1000.0).amount).is_equal_approx(0.4, 0.0001)
	assert_float(a.look(2500.0).amount).is_equal_approx(0.4, 0.0001)
	assert_object(a.look(500.0).color).is_equal(a.foreground)


func test_strength_0_leaves_colours_alone() -> void:
	var a: AtmosphereDef = _air(0, 0)
	var c: Color = Color(0.3, 0.6, 0.2, 0.8)
	assert_object(AtmosphereDef.shade(c, a.look(-1000.0))).is_equal(c)
	assert_object(AtmosphereDef.shade(c, a.look(1000.0))).is_equal(c)


func test_strength_100_at_full_depth_is_the_background() -> void:
	var a: AtmosphereDef = _air(100, 0)
	var out: Color = AtmosphereDef.shade(Color(0.3, 0.6, 0.2, 0.8), a.look(-1000.0))
	assert_bool(Color(out, 1.0).is_equal_approx(a.background)).is_true()
	assert_float(out.a).is_equal_approx(0.8, 0.0001)  # alpha kept


func test_zone_blend() -> void:
	var a: AtmosphereDef = _air(100, 0)
	var b: AtmosphereDef = _air(0, 0)
	a.background = Color.RED
	b.background = Color.BLUE
	assert_that(AtmosphereDef.blend(a, b, -1000.0, 0.0)).is_equal(a.look(-1000.0))
	assert_that(AtmosphereDef.blend(a, b, -1000.0, 1.0)).is_equal(b.look(-1000.0))
	var m: Dictionary = AtmosphereDef.blend(a, b, -1000.0, 0.5)
	assert_float(m.amount).is_equal_approx(0.5, 0.0001)
	assert_float((m.color as Color).r).is_equal_approx(0.5, 0.0001)
	assert_float((m.color as Color).b).is_equal_approx(0.5, 0.0001)


func test_defaults_are_subtle() -> void:
	var a: AtmosphereDef = AtmosphereDef.new()
	assert_int(a.background_strength).is_equal(60)
	assert_int(a.foreground_strength).is_equal(30)


func test_changing_a_field_tells_the_area() -> void:  # what makes the editor update live
	var a: AtmosphereDef = AtmosphereDef.new()
	var hits: Array[int] = [0]
	a.changed.connect(func() -> void: hits[0] += 1)
	a.background_strength = 80
	a.foreground = Color.BLACK
	assert_int(hits[0]).is_equal(2)


func test_shader_has_the_haze_and_the_light() -> void:
	var names: Array = (load("res://fx/depth.gdshader") as Shader).get_shader_uniform_list().map(
		func(u: Dictionary) -> String: return u.name)
	assert_array(names).contains_exactly_in_any_order(["color", "amount", "use_haze_tex", "haze_tex",
		"lit", "tint", "use_light_tex", "light_tex", "brightness", "saturation", "shadow", "shadow_color",
		"line_lum", "line_sat", "sun_strength", "sun_dir", "sun_color", "sun_rim", "glow", "masked",
		"glow_mask", "glow_boost", "screen_band", "lamp_strength", "lamp_bands", "lamp_edge", "lamp_dot",
		"lamp_rim", "lamp_line_dist", "lamp_line_mode", "lamp_hold", "grid_origin", "grid_scale",
		"occ_on", "occ_holes", "occ_dot", "occ_angle"])


func test_backdrop_depth_from_name() -> void:
	var b: Backdrop = auto_free(Backdrop.new())
	b.name = "-1000 sky"
	assert_float(Area.depth_of(b)).is_equal(-1000.0)
	b.name = "-700 sky"
	assert_float(Area.depth_of(b)).is_equal(-700.0)
	b.name = "Backdrop"
	assert_float(Area.depth_of(b)).is_equal(-1000.0)  # no number: full background
	b.name = "0 sky"
	assert_float(Area.depth_of(b)).is_equal(0.0)  # named 0: the play layer, untinted


func test_backdrop_sky_through_its_look() -> void:
	var b: Backdrop = auto_free(Backdrop.new())
	b.name = "Backdrop"
	b.color = Color(0.1, 0.2, 0.9)
	var a: AtmosphereDef = _air(100, 0)
	a.background = Color(0.9, 0.8, 0.1)
	assert_bool(AtmosphereDef.shade(b.color, a.look(Area.depth_of(b))).is_equal_approx(a.background)).is_true()
	a.background_strength = 0
	assert_object(AtmosphereDef.shade(b.color, a.look(Area.depth_of(b)))).is_equal(b.color)
	a.background_strength = 50
	var half: Color = AtmosphereDef.shade(b.color, a.look(Area.depth_of(b)))
	assert_bool(half.is_equal_approx(b.color.lerp(a.background, 0.5))).is_true()


func test_area_tints_the_backdrop_and_zones_reach_it() -> void:
	var area: Area = Area.new()
	area.time = Area.TimeMode.FIXED  # its own atmosphere, not the clock's
	var b: Backdrop = Backdrop.new()
	b.name = Backdrop.NAME
	area.add_child(b)
	b.owner = area  # as in a saved area (find_children looks at owned nodes)
	area.atmosphere = _air(100, 0)
	add_child(area)
	auto_free(area)
	var m: ShaderMaterial = area._air_mats.get(b)
	assert_object(m).is_not_null()
	assert_object(b._fill.material).is_same(m)
	assert_object(b._pic.material).is_same(m)
	assert_float(m.get_shader_parameter(&"amount")).is_equal_approx(1.0, 0.0001)
	area.show_air(_air(0, 0), 0.5)  # a zone halfway in
	assert_float(m.get_shader_parameter(&"amount")).is_equal_approx(0.5, 0.0001)
	area.atmosphere = null  # re-applying swaps the material
	assert_object(b._fill.material).is_same(area._air_mats.get(b))
	assert_object(b._fill.material).is_not_same(m)


func _air(back: int, front: int) -> AtmosphereDef:
	var a: AtmosphereDef = AtmosphereDef.new()
	a.background_strength = back
	a.foreground_strength = front
	return a
