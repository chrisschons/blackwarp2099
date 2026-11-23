extends GdUnitTestSuite
## Milestone A: inked lines in the air (AtmosphereDef's line key and lift, its looks and blends).

const NAVY: Color = Color(0.04, 0.06, 0.4)  # a dark fill with colour in it
const EPS: float = 0.0001


func _old_tint(c: Color, l: Dictionary) -> Color:  # the depth tint before milestone A (no dots)
	var g: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
	var out: Color = c.lerp(Color(g, g, g, c.a), l.grey)
	out = Color(out.r * (1.0 - l.darken), out.g * (1.0 - l.darken), out.b * (1.0 - l.darken), c.a)
	return out.lerp(Color(l.fog, c.a), l.amount)


func _same(a: Color, b: Color) -> void:
	assert_float(a.r).is_equal_approx(b.r, EPS)
	assert_float(a.g).is_equal_approx(b.g, EPS)
	assert_float(a.b).is_equal_approx(b.b, EPS)
	assert_float(a.a).is_equal_approx(b.a, EPS)


func test_defaults_leave_colours_as_before() -> void:
	var air: AtmosphereDef = AtmosphereDef.new()
	air.grey = 0.4
	air.darken = 0.3
	for z: float in [-12.0, 0.0, 4.5, 12.0, 20.0]:
		var l: Dictionary = air.look(z)
		assert_float(l.lift).is_equal(0.0)
		assert_float(l.line_amount).is_equal(0.0)
		for c: Color in [Color.BLACK, Color.WHITE, NAVY, Color(0.8, 0.3, 0.1, 0.5)]:
			_same(air.shade(c, l), _old_tint(c, l))


func test_full_lift_turns_black_into_shadow_and_keeps_white() -> void:
	var shadow: Color = Color(0.2, 0.25, 0.4)
	_same(AtmosphereDef.lift_color(Color.BLACK, shadow, 1.0), shadow)
	_same(AtmosphereDef.lift_color(Color.WHITE, shadow, 1.0), Color.WHITE)
	var mid: Color = AtmosphereDef.lift_color(Color(0.5, 0.5, 0.5), shadow, 1.0)
	assert_float(mid.r).is_equal_approx(0.6, EPS)  # halfway from shadow to white
	_same(AtmosphereDef.lift_color(NAVY, shadow, 0.0), NAVY)


func test_shadow_defaults_to_far_darkened() -> void:
	var air: AtmosphereDef = AtmosphereDef.new()
	_same(air.shadow_color(), Color(air.far.darkened(0.35), 1.0))
	air.shadow = Color(0.3, 0.1, 0.1, 1.0)
	_same(air.shadow_color(), Color(0.3, 0.1, 0.1, 1.0))


func test_black_is_line_navy_is_not() -> void:
	var lum: Vector2 = Vector2(0.05, 0.25)
	var sat: Vector2 = Vector2(0.10, 0.30)
	assert_float(AtmosphereDef.line_key(Color.BLACK, lum, sat)).is_equal(1.0)
	assert_float(AtmosphereDef.line_key(Color(0.03, 0.03, 0.03), lum, sat)).is_equal(1.0)
	assert_float(AtmosphereDef.line_key(NAVY, lum, sat)).is_less(0.05)
	assert_float(AtmosphereDef.line_key(Color.WHITE, lum, sat)).is_equal(0.0)
	var edge: float = AtmosphereDef.line_key(Color(0.15, 0.15, 0.15), lum, sat)  # anti-aliased edge
	assert_float(edge).is_between(0.1, 0.9)


func test_line_recolour_keeps_fills() -> void:
	var air: AtmosphereDef = AtmosphereDef.new()
	air.line = Color(0.6, 0.3, 0.2)
	air.line_amount = 1.0
	air.far_curve = Curve.new()  # empty curve: no fog, so only the recolour shows
	var l: Dictionary = air.look(5.0)
	_same(air.shade(Color.BLACK, l), air.line)
	_same(air.shade(NAVY, l), NAVY)


func test_look_behind_at_zero_and_in_front() -> void:
	var air: AtmosphereDef = AtmosphereDef.new()
	air.lift = 0.8
	air.line_amount = 0.5
	air.near_line = Color.RED
	air.near_line_amount = 0.7
	var near: Dictionary = air.look(2.0)
	var far: Dictionary = air.look(20.0)
	assert_float(near.lift).is_greater(0.0)
	assert_float(near.lift).is_less(0.2)  # near layers barely lifted
	assert_float(far.lift).is_equal_approx(0.8, EPS)  # full lift at full depth
	assert_float(far.line_amount).is_equal_approx(0.5, EPS)  # no line_curve: the same at every depth
	var zero: Dictionary = air.look(0.0)
	assert_float(zero.lift).is_equal(0.0)
	assert_float(zero.line_amount).is_equal(0.0)
	var front: Dictionary = air.look(-8.0)
	assert_float(front.lift).is_equal(0.0)  # no lift in front
	assert_float(front.line_amount).is_equal_approx(0.7, EPS)
	assert_that(front.line).is_equal(Color.RED)


func test_lift_curve_overrides_far_curve() -> void:
	var air: AtmosphereDef = AtmosphereDef.new()
	air.lift = 1.0
	air.lift_curve = Curve.new()
	air.lift_curve.add_point(Vector2(0, 0.5))
	air.lift_curve.add_point(Vector2(1, 0.5))
	assert_float(air.look(2.0).lift).is_equal_approx(0.5, EPS)


func test_blend_carries_the_line_keys() -> void:
	var a: Dictionary = { "fog": Color.RED, "amount": 0.5, "grey": 0.0, "darken": 0.0,
		"lift": 0.0, "shadow": Color.BLACK, "line": Color.BLACK, "line_amount": 0.0 }
	var b: Dictionary = { "fog": Color.BLUE, "amount": 0.5, "grey": 0.0, "darken": 0.0,
		"lift": 0.8, "shadow": Color.WHITE, "line": Color.GREEN, "line_amount": 1.0 }
	assert_that(AtmosphereDef.blend(a, b, 0.0)).is_equal(a)
	assert_that(AtmosphereDef.blend(a, b, 1.0)).is_equal(b)
	var m: Dictionary = AtmosphereDef.blend(a, b, 0.5)
	assert_float(m.lift).is_equal_approx(0.4, EPS)
	assert_float(m.line_amount).is_equal_approx(0.5, EPS)
	assert_that(m.shadow).is_equal(Color.WHITE)  # only b lifts, so its shadow is the one
	assert_that(m.line).is_equal(Color.GREEN)
	var old: Dictionary = { "fog": Color.RED, "amount": 0.5, "grey": 0.0, "darken": 0.0 }  # no line keys
	assert_float(AtmosphereDef.blend(old, b, 0.5).lift).is_equal_approx(0.4, EPS)


func test_starter_air_loads() -> void:
	var air: AtmosphereDef = load("res://content/atmospheres/inked.tres")
	assert_object(air).is_not_null()
	assert_float(air.lift).is_equal_approx(0.8, EPS)


func test_depth_shader_has_the_line_uniforms() -> void:
	var names: Array = (load("res://fx/depth.gdshader") as Shader).get_shader_uniform_list().map(
		func(u: Dictionary) -> String: return u.name)
	for n: String in ["lift", "shadow", "line_amount", "line_color", "line_lum", "line_sat", "fog", "dot_amount"]:
		assert_bool(names.has(n)).override_failure_message("depth.gdshader has no " + n).is_true()
	assert_int((load("res://fx/line_mask.gdshader") as Shader).get_shader_uniform_list().size()).is_equal(2)


func test_air_bench_copies_a_rooms_air() -> void:
	var bench: Script = load("res://addons/workshop/air_bench.gd")
	assert_bool(bench.call("room_paths").has("res://rooms/world/environmental_demo.tscn")).is_true()
	var from: AtmosphereDef = bench.call("room_atmosphere", "res://rooms/world/environmental_demo.tscn")
	assert_object(from).is_not_null()
	var src: AtmosphereDef = AtmosphereDef.new()
	src.lift = 0.6
	src.line_lum = Vector2(0.1, 0.2)
	src.lift_curve = Curve.new()
	var to: AtmosphereDef = AtmosphereDef.new()
	bench.call("copy_air", src, to)
	assert_float(to.lift).is_equal(0.6)
	assert_that(to.line_lum).is_equal(Vector2(0.1, 0.2))
	assert_object(to.lift_curve).is_not_null()
	assert_bool(to.lift_curve == src.lift_curve).is_false()  # copied, not shared
