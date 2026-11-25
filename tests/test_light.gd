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


# ---------------- L1: the light step in areas ----------------

const DEPTHS: Array[float] = [-1000.0, -300.0, 0.0, 200.0, 600.0]


func _old_shade(c: Color, l: Dictionary) -> Color:  # the haze alone (before L1)
	return Color(c.lerp(l.color as Color, float(l.amount)), c.a)


func test_neutral_light_equals_the_old_look_at_every_depth() -> void:
	var a: AtmosphereDef = AtmosphereDef.new()
	for d: float in DEPTHS:
		var l: Dictionary = a.look(d)
		assert_bool(AtmosphereDef.neutral(l)).is_true()
		for c: Color in [Color.BLACK, Color.WHITE, NAVY, Color(0.8, 0.3, 0.1, 0.5)]:
			assert_that(AtmosphereDef.shade(c, l)).is_equal(_old_shade(c, l))
		var m: ShaderMaterial = AtmosphereDef.material(l)
		assert_bool(m.get_shader_parameter(&"lit")).is_false()


func test_night_darkens_a_fill_but_not_a_line() -> void:
	var night: AtmosphereDef = load("res://content/atmospheres/night.tres")
	var l: Dictionary = night.look(0.0)  # the play layer: light only, no haze
	assert_bool(AtmosphereDef.neutral(l)).is_false()
	var fill: Color = Color(0.85, 0.55, 0.25)
	assert_float(AtmosphereDef.shade(fill, l).get_luminance()).is_less(fill.get_luminance())
	_same(AtmosphereDef.shade(Color.BLACK, l), Color.BLACK)
	_same(AtmosphereDef.shade(Color(0.02, 0.02, 0.02), l), Color(0.02, 0.02, 0.02))
	assert_bool(AtmosphereDef.material(l).get_shader_parameter(&"lit")).is_true()


func test_blend_halfway_between_day_and_night() -> void:
	var day: AtmosphereDef = load("res://content/atmospheres/day.tres")
	var night: AtmosphereDef = load("res://content/atmospheres/night.tres")
	var m: Dictionary = AtmosphereDef.blend(day, night, -300.0, 0.5)
	assert_float(m.brightness).is_equal_approx(lerpf(day.light_brightness, night.light_brightness, 0.5), EPS)
	assert_float(m.shadow).is_equal_approx(lerpf(day.light_shadow, night.light_shadow, 0.5), EPS)
	assert_float(m.saturation).is_equal_approx(lerpf(day.light_saturation, night.light_saturation, 0.5), EPS)
	_same(m.tint, day.light_tint.lerp(night.light_tint, 0.5))


func test_presets_load() -> void:
	for p: String in ["day", "dusk", "night"]:
		var a: AtmosphereDef = load("res://content/atmospheres/%s.tres" % p)
		assert_object(a).is_not_null()
		assert_float(a.sky_top.a).is_equal(1.0)
	assert_bool(AtmosphereDef.neutral((load("res://content/atmospheres/day.tres") as AtmosphereDef).look(0.0))).is_true()


func test_sky_gradient_reaches_the_backdrop() -> void:
	var area: Area = Area.new()
	area.time = Area.TimeMode.FIXED  # its own atmosphere, not the clock's
	var b: Backdrop = Backdrop.new()
	b.name = Backdrop.NAME
	b.color = Color(0.1, 0.1, 0.1)
	area.add_child(b)
	b.owner = area
	add_child(area)
	auto_free(area)
	assert_that(b.sky_colors()).is_equal([b.color, b.color])  # default air: no sky set
	var night: AtmosphereDef = load("res://content/atmospheres/night.tres")
	area.atmosphere = night
	assert_that(b.sky_colors()).is_equal([night.sky_top, night.sky_horizon])
	area.show_air(load("res://content/atmospheres/day.tres"), 0.5)  # a zone halfway in
	var day: AtmosphereDef = load("res://content/atmospheres/day.tres")
	_same(b.sky_colors()[0], night.sky_top.lerp(day.sky_top, 0.5))


func test_play_layer_gets_the_light_and_glow_and_own_materials_dont() -> void:
	var area: Area = Area.new()
	area.time = Area.TimeMode.FIXED
	var layers: Node2D = Node2D.new()
	area.add_child(layers)
	var back: DepthLayer = DepthLayer.new()
	back.name = "-300"
	layers.add_child(back)
	var play: DepthLayer = DepthLayer.new()
	play.name = "0 play"
	layers.add_child(play)
	var kit: Node2D = Node2D.new()
	area.add_child(kit)
	var player: Node2D = Node2D.new()
	kit.add_child(player)
	var blob: Sprite2D = Sprite2D.new()
	blob.material = CanvasItemMaterial.new()
	player.add_child(blob)
	var shots: Node2D = Node2D.new()
	shots.add_to_group(Area.GLOW)
	kit.add_child(shots)
	var hud: CanvasLayer = CanvasLayer.new()
	kit.add_child(hud)
	var roots: Array[CanvasItem] = Area.play_roots(area)
	assert_bool(roots.has(play)).is_true()
	assert_bool(roots.has(player)).is_true()
	assert_bool(roots.has(back)).is_false()
	assert_bool(roots.has(shots)).is_false()
	assert_bool(roots.has(kit)).is_false()  # it holds a glow node and a CanvasLayer: searched inside
	assert_int(roots.size()).is_equal(2)
	area.atmosphere = load("res://content/atmospheres/night.tres")
	add_child(area)
	auto_free(area)
	assert_bool(area._play_roots.has(player)).is_true()
	assert_bool(area._play_mat.get_shader_parameter(&"lit")).is_true()
	assert_float(area._play_mat.get_shader_parameter(&"amount")).is_equal(0.0)


# ---------------- L2: the clock and time settings ----------------

func _cycle() -> DayCycleDef:
	var c: DayCycleDef = DayCycleDef.new()
	var a: AtmosphereDef = AtmosphereDef.new()
	a.light_brightness = 0.4
	a.glow = 1.0
	var b: AtmosphereDef = AtmosphereDef.new()
	b.light_brightness = 1.0
	b.glow = 0.0
	c.keys = [DayKey.make(22.0, a), DayKey.make(8.0, b)] as Array[DayKey]
	return c


func test_around_finds_the_keys_and_wraps() -> void:
	var hours: Array[float] = [6.0, 18.0, 21.0]
	assert_array(DayCycleDef.around(hours, 6.0)).is_equal([0, 1, 0.0])
	assert_array(DayCycleDef.around(hours, 12.0)).is_equal([0, 1, 0.5])
	var late: Array = DayCycleDef.around(hours, 23.0)  # past the last key: toward tomorrow's first
	assert_int(late[0]).is_equal(2)
	assert_int(late[1]).is_equal(0)
	assert_float(late[2]).is_equal_approx(2.0 / 9.0, EPS)
	var early: Array = DayCycleDef.around(hours, 1.5)  # before the first key: from yesterday's last
	assert_int(early[0]).is_equal(2)
	assert_float(early[2]).is_equal_approx(4.5 / 9.0, EPS)
	assert_array(DayCycleDef.around(hours, 30.0)).is_equal([0, 1, 0.0])  # 30 h is 6 h


func test_look_at_a_key_halfway_and_past_midnight() -> void:
	var c: DayCycleDef = _cycle()
	assert_float(c.look_at(22.0).light_brightness).is_equal_approx(0.4, EPS)  # at a key: that preset
	assert_float(c.look_at(8.0).light_brightness).is_equal_approx(1.0, EPS)
	assert_float(c.look_at(3.0).light_brightness).is_equal_approx(0.7, EPS)  # halfway 22 → 8, past midnight
	assert_float(c.look_at(3.0).glow).is_equal_approx(0.5, EPS)
	assert_float(c.look_at(27.0).light_brightness).is_equal_approx(0.7, EPS)  # wraps past 24
	assert_float(c.look_at(15.0).light_brightness).is_equal_approx(0.7, EPS)  # halfway 8 → 22


func test_the_games_cycle_loads() -> void:
	var c: DayCycleDef = DayCycleDef.main()
	assert_object(c).is_not_null()
	assert_int(c.keys.size()).is_greater_equal(4)
	var day: AtmosphereDef = load("res://content/atmospheres/day.tres")
	var noon: AtmosphereDef = c.look_at(12.0)
	assert_that(noon.light_tint).is_equal(day.light_tint)
	assert_float(c.look_at(0.0).glow).is_greater(0.9)  # night: lamps on
	assert_float(noon.glow).is_equal(0.0)


func test_mix_lerps_every_field() -> void:
	var a: AtmosphereDef = AtmosphereDef.new()
	var b: AtmosphereDef = AtmosphereDef.new()
	b.background_strength = 100
	a.background_strength = 0
	b.light_shadow = 1.0
	b.sky_top = Color.WHITE
	var m: AtmosphereDef = AtmosphereDef.mix(a, b, 0.5)
	assert_int(m.background_strength).is_equal(50)
	assert_float(m.light_shadow).is_equal_approx(0.5, EPS)
	assert_float(m.sky_top.a).is_equal_approx(0.5, EPS)
	assert_float(m.sky(Color.BLACK)[0].a).is_equal(1.0)  # a half-set sky still draws opaque


func test_clock_advances_and_held_pauses_it() -> void:
	assert_float(WorldTime.advance(9.0, 60.0, 24.0)).is_equal_approx(10.0, EPS)  # 24 min a day: 1 h a minute
	assert_float(WorldTime.advance(23.5, 60.0, 24.0)).is_equal_approx(0.5, EPS)
	assert_float(WorldTime.advance(9.0, 60.0, 0.0)).is_equal(9.0)  # 0: stopped
	var was: float = Progress.hour
	var town: Object = auto_free(Node.new())
	Progress.hour = 12.0
	WorldTime.hold(town)
	WorldTime.step(600.0)
	assert_float(WorldTime.hour()).is_equal(12.0)  # held: the clock doesn't move
	WorldTime.release(town)
	assert_bool(WorldTime.held()).is_false()
	WorldTime.step(60.0)
	assert_float(WorldTime.hour()).is_equal_approx(advance_from(12.0), EPS)  # resumes from the same time
	Progress.hour = was


func advance_from(h: float) -> float:
	return WorldTime.advance(h, 60.0, Tune.day_minutes)


func test_area_time_live_held_fixed() -> void:
	var was: float = Progress.hour
	var own: AtmosphereDef = AtmosphereDef.new()
	own.background_strength = 90
	own.light_brightness = 0.2
	var area: Area = Area.new()
	area.atmosphere = own
	area.time = Area.TimeMode.FIXED
	Progress.hour = 0.0
	add_child(area)
	auto_free(area)
	assert_float(area.air().light_brightness).is_equal(0.2)  # fixed: its own, whatever the time
	area.time = Area.TimeMode.LIVE
	var night: AtmosphereDef = DayCycleDef.main().look_at(0.0)
	assert_float(area.air().light_brightness).is_equal_approx(night.light_brightness, EPS)
	assert_int(area.air().background_strength).is_equal(90)  # its strengths stay
	Progress.hour = 12.0  # the clock moves on: the next frame redraws at noon
	area._follow_time()
	assert_float(area.air().light_brightness).is_equal_approx(DayCycleDef.main().look_at(12.0).light_brightness, EPS)
	area.queue_free()
	await await_idle_frame()
	var held: Area = Area.new()
	held.time = Area.TimeMode.HELD
	add_child(held)
	assert_bool(WorldTime.held()).is_true()
	held.queue_free()
	await await_idle_frame()
	assert_bool(WorldTime.held()).is_false()  # leaving lets the clock go
	Progress.hour = was


func test_clock_survives_save_and_load() -> void:
	var was: float = Progress.hour
	Progress.hour = 19.25
	var d: Dictionary = JSON.parse_string(JSON.stringify(Progress.to_dict()))
	Progress.hour = 3.0
	Progress.from_dict(d)
	assert_float(Progress.hour).is_equal_approx(19.25, EPS)
	Progress.hour = was


func test_glow_skips_the_light_and_masks_are_kept_up_to_date() -> void:
	var area: Area = Area.new()
	area.time = Area.TimeMode.FIXED
	area.atmosphere = load("res://content/atmospheres/night.tres")
	var layer: DepthLayer = DepthLayer.new()
	layer.name = "-300"
	area.add_child(layer)
	var lamp: LampGlow = LampGlow.new()
	layer.add_child(lamp)
	var window: Sprite2D = Sprite2D.new()
	var wm: ShaderMaterial = ShaderMaterial.new()
	wm.shader = load("res://fx/depth.gdshader")
	wm.set_shader_parameter(&"masked", true)
	window.material = wm
	layer.add_child(window)
	for n: Node in [layer, lamp, window]:
		n.owner = area  # as in a saved area (find_children looks at owned nodes)
	add_child(area)
	auto_free(area)
	assert_bool(lamp.is_in_group(Area.GLOW)).is_true()
	var gm: ShaderMaterial = area._glow_mats[layer][0]
	assert_bool(gm.get_shader_parameter(&"lit")).is_false()  # glow: haze only
	assert_float(gm.get_shader_parameter(&"amount")).is_greater(0.0)
	assert_bool(area._masked.has(window)).is_true()
	assert_float(area._masked[window]).is_equal(-300.0)
	assert_bool(wm.get_shader_parameter(&"lit")).is_true()
	assert_float(wm.get_shader_parameter(&"glow")).is_equal_approx(1.0, EPS)
	assert_float(area.glow_now()).is_equal_approx(1.0, EPS)
	assert_float(LampGlow.dot_radius(0.0, 100.0, 10.0, 1.0)).is_equal(5.0)
	assert_float(LampGlow.dot_radius(50.0, 100.0, 10.0, 0.5)).is_equal(1.25)
	assert_float(LampGlow.dot_radius(120.0, 100.0, 10.0, 1.0)).is_equal(0.0)
