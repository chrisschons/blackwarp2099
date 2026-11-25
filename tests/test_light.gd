extends GdUnitTestSuite
## plans/light.md L0: the line key (AtmosphereDef.line_key), the light step (LightStep), the bench.

const NAVY: Color = Color(0.04, 0.06, 0.4)  # a dark fill with colour in it
const EPS: float = 0.0001


func _same(a: Color, b: Color) -> void:
	assert_float(a.r).is_equal_approx(b.r, EPS)
	assert_float(a.g).is_equal_approx(b.g, EPS)
	assert_float(a.b).is_equal_approx(b.b, EPS)
	assert_float(a.a).is_equal_approx(b.a, EPS)


func test_black_is_line_navy_and_white_are_not() -> void:
	assert_float(AtmosphereDef.line_key(Color.BLACK)).is_equal(1.0)
	assert_float(AtmosphereDef.line_key(Color(0.03, 0.03, 0.03))).is_equal(1.0)
	assert_float(AtmosphereDef.line_key(NAVY)).is_less(0.05)
	assert_float(AtmosphereDef.line_key(Color.WHITE)).is_equal(0.0)
	var edge: float = AtmosphereDef.line_key(Color(0.15, 0.15, 0.15))  # an anti-aliased edge
	assert_float(edge).is_between(0.1, 0.9)


func test_a_dark_fill_at_saturation_030_is_untouched() -> void:
	var fill: Color = Color(0.0, 0.0, 0.3)  # saturation exactly 0.30, dark
	assert_float(AtmosphereDef.line_key(fill)).is_equal(0.0)
	var night: LightStep = LightStep.make(Color("#7f8fd6"), 0.45, 0.55, 0.5)
	var out: Color = night.lit(fill, AtmosphereDef.LINE_LUM, AtmosphereDef.LINE_SAT)
	_same(out, night.shade(fill))  # fully lit: the key doesn't hold it back


func test_neutral_step_leaves_colours_unchanged() -> void:
	var neutral: LightStep = LightStep.new()
	for c: Color in [Color.BLACK, Color.WHITE, NAVY, Color(0.8, 0.3, 0.1, 0.5), Color(0.5, 0.5, 0.5)]:
		_same(neutral.shade(c), c)
		_same(neutral.lit(c, AtmosphereDef.LINE_LUM, AtmosphereDef.LINE_SAT), c)


func test_keyed_pixel_skips_the_light() -> void:
	var night: LightStep = LightStep.make(Color(0.3, 0.4, 0.9), 0.4, 0.5, 0.6)
	var ink: Color = Color(0.02, 0.02, 0.02)
	_same(night.lit(Color.BLACK, AtmosphereDef.LINE_LUM, AtmosphereDef.LINE_SAT), Color.BLACK)
	_same(night.lit(ink, AtmosphereDef.LINE_LUM, AtmosphereDef.LINE_SAT), ink)
	var fill: Color = Color(0.8, 0.5, 0.2)
	assert_float(night.lit(fill, AtmosphereDef.LINE_LUM, AtmosphereDef.LINE_SAT).get_luminance()).is_less(fill.get_luminance())


func test_blend_halfway_and_bench_times() -> void:
	var a: LightStep = LightStep.make(Color.WHITE, 1.0, 1.0, 0.0)
	var b: LightStep = LightStep.make(Color.BLACK, 0.0, 0.5, 1.0)
	var m: LightStep = LightStep.blend(a, b, 0.5)
	assert_float(m.brightness).is_equal_approx(0.5, EPS)
	assert_float(m.saturation).is_equal_approx(0.75, EPS)
	assert_float(m.shadow).is_equal_approx(0.5, EPS)
	_same(m.tint, Color(0.5, 0.5, 0.5))
	var bench: LightBenchDef = LightBenchDef.new()
	assert_float(bench.step_at(0.0).brightness).is_equal_approx(bench.day.brightness, EPS)
	assert_float(bench.step_at(1.0).brightness).is_equal_approx(bench.dusk.brightness, EPS)
	assert_float(bench.step_at(2.0).brightness).is_equal_approx(bench.night.brightness, EPS)
	assert_float(bench.step_at(1.5).shadow).is_equal_approx(lerpf(bench.dusk.shadow, bench.night.shadow, 0.5), EPS)


func test_bench_loads_and_shader_has_the_uniforms() -> void:
	assert_object(load("res://content/light/bench.tres") as LightBenchDef).is_not_null()
	var names: Array = (load("res://fx/light_bench.gdshader") as Shader).get_shader_uniform_list().map(
		func(u: Dictionary) -> String: return u.name)
	for n: String in ["view", "line_lum", "line_sat", "tint", "brightness", "saturation", "shadow",
			"light_uv", "light_color", "strength", "radius", "rim_width", "line_dist", "bands", "edge",
			"dot_size", "line_mode", "hold"]:
		assert_bool(names.has(n)).override_failure_message("light_bench.gdshader has no " + n).is_true()
	assert_bool(WorkshopLibrary.kind_of("res://content/light/bench.tres") == &"light").is_true()


func test_fit_rect_keeps_aspect_centred() -> void:
	var bench: Script = load("res://addons/workshop/light_bench.gd")
	var r: Rect2 = bench.call("fit_rect", Vector2(400, 200), Vector2(100, 100))
	assert_that(r).is_equal(Rect2(Vector2(100, 0), Vector2(200, 200)))


func test_zoom_keeps_the_point_under_the_cursor() -> void:
	var bench: Script = load("res://addons/workshop/light_bench.gd")
	var fit: Rect2 = Rect2(Vector2(100, 0), Vector2(200, 200))
	assert_that(bench.call("zoom_rect", fit, 1.0, Vector2.ZERO)).is_equal(fit)
	assert_that(bench.call("zoom_rect", fit, 2.0, Vector2.ZERO)).is_equal(Rect2(Vector2(0, -100), Vector2(400, 400)))
	var at: Vector2 = Vector2(150, 50)  # a quarter in from the fitted picture's top left
	var pan: Vector2 = bench.call("pan_for_zoom", fit, 1.0, Vector2.ZERO, 4.0, at)
	var r: Rect2 = bench.call("zoom_rect", fit, 4.0, pan)
	var uv: Vector2 = (at - r.position) / r.size
	assert_float(uv.x).is_equal_approx(0.25, 0.0001)
	assert_float(uv.y).is_equal_approx(0.25, 0.0001)
