extends GdUnitTestSuite
## plans/complete/light.md L0: the line key (AtmosphereDef.line_key), the light step (LightStep), the bench.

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


func test_blend_halfway_between_base_and_night() -> void:
	var base: AtmosphereDef = AtmosphereDef.new()
	var night: AtmosphereDef = load("res://content/atmospheres/night.tres")
	var m: Dictionary = AtmosphereDef.blend(base, night, -300.0, 0.5)
	assert_float(m.brightness).is_equal_approx(lerpf(base.light_brightness, night.light_brightness, 0.5), EPS)
	assert_float(m.shadow).is_equal_approx(lerpf(base.light_shadow, night.light_shadow, 0.5), EPS)
	assert_float(m.saturation).is_equal_approx(lerpf(base.light_saturation, night.light_saturation, 0.5), EPS)
	_same(m.tint, base.light_tint.lerp(night.light_tint, 0.5))


func test_presets_load() -> void:
	for p: String in ["dusk", "night"]:
		var a: AtmosphereDef = load("res://content/atmospheres/%s.tres" % p)
		assert_object(a).is_not_null()
		assert_float(a.sky_top.a).is_equal(1.0)
		assert_object(a.light_gradient).is_not_null()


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
	assert_that(b.sky_colors()).is_equal([b.color, b.color, b.color])  # default air: no sky set
	var night: AtmosphereDef = load("res://content/atmospheres/night.tres")
	area.atmosphere = night
	for i: int in 3:
		_same(b.sky_colors()[i], [night.sky_top, night.sky_middle, night.sky_horizon][i])
	area.show_air(AtmosphereDef.new(), 0.5)  # a zone without a sky, halfway in: halfway to the backdrop's colour
	_same(b.sky_colors()[0], b.color.lerp(night.sky_top, 0.5))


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
	var base: AtmosphereDef = AtmosphereDef.new()
	assert_object(c.look_at(12.0, base)).is_same(base)  # between two base keys: the area's own, unchanged
	assert_bool(AtmosphereDef.neutral(c.look_at(12.0, base).look(0.0))).is_true()
	assert_float(c.look_at(0.0, base).glow).is_greater(0.9)  # night: lamps on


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
	assert_float(area.air().light_brightness).is_equal_approx(DayCycleDef.main().look_at(0.0, own).light_brightness, EPS)
	assert_int(area.air().background_strength).is_equal(roundi(90 * (load("res://content/atmospheres/night.tres") as AtmosphereDef).haze_scale))
	Progress.hour = 12.0  # the clock moves on: the next frame redraws at noon, the area's own day
	area._follow_time()
	assert_object(area.air()).is_same(own)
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


# ---------------- L1b: base, overlays, gradient light, sun, coloured shadows ----------------

func _base() -> AtmosphereDef:
	var b: AtmosphereDef = AtmosphereDef.new()
	b.background = Color(0.9, 0.5, 0.8)
	b.background_strength = 60
	b.foreground_strength = 30
	return b


func _overlay() -> AtmosphereDef:
	var o: AtmosphereDef = AtmosphereDef.new()
	o.light_brightness = 0.5
	o.light_tint = Color(1.0, 0.6, 0.5)
	o.sun_strength = 1.0
	o.sun_direction = 20.0
	o.background = Color(0.1, 0.1, 0.3)
	return o


func _grad(cols: Array[Color]) -> Gradient:
	var g: Gradient = Gradient.new()
	var offs: PackedFloat32Array = []
	for i: int in cols.size():
		offs.append(float(i) / float(cols.size() - 1))
	g.offsets = offs
	g.colors = PackedColorArray(cols)
	return g


func test_overlay_weight_light_and_haze() -> void:
	var base: AtmosphereDef = _base()
	var o: AtmosphereDef = _overlay()
	var w0: AtmosphereDef = AtmosphereDef.overlay(base, o, 0.0)
	assert_float(w0.light_brightness).is_equal(1.0)  # weight 0: the base
	_same(w0.background, base.background)
	assert_float(w0.sun_strength).is_equal(0.0)
	var w1: AtmosphereDef = AtmosphereDef.overlay(base, o, 1.0)
	assert_float(w1.light_brightness).is_equal(0.5)  # weight 1: the overlay's light
	_same(w1.light_tint, o.light_tint)
	assert_float(w1.sun_strength).is_equal(1.0)
	_same(w1.background, base.background)  # haze_pull 0: the base's haze colours
	assert_int(w1.background_strength).is_equal(60)  # haze_scale 1
	o.haze_pull = 1.0
	o.haze_scale = 0.5
	var pulled: AtmosphereDef = AtmosphereDef.overlay(base, o, 1.0)
	_same(pulled.background, o.background)  # haze_pull 1: the overlay's
	assert_int(pulled.background_strength).is_equal(30)  # haze_scale 0.5 halves
	assert_int(pulled.foreground_strength).is_equal(15)
	var half: AtmosphereDef = AtmosphereDef.overlay(base, o, 0.5)
	assert_float(half.light_brightness).is_equal_approx(0.75, EPS)
	assert_int(half.background_strength).is_equal(45)


func test_look_at_base_to_dusk_and_dawn_mirrors_the_sun() -> void:
	var base: AtmosphereDef = _base()
	var dusk: AtmosphereDef = _overlay()
	var c: DayCycleDef = DayCycleDef.new()
	c.keys = [DayKey.make(6.0, dusk, 1.0, true), DayKey.make(9.0, null), DayKey.make(16.0, null),
		DayKey.make(18.0, dusk)] as Array[DayKey]
	var mid: AtmosphereDef = c.look_at(17.0, base)  # halfway base → dusk
	assert_float(mid.light_brightness).is_equal_approx(0.75, EPS)
	assert_float(mid.sun_strength).is_equal_approx(0.5, EPS)
	var at_dusk: AtmosphereDef = c.look_at(18.0, base)
	var at_dawn: AtmosphereDef = c.look_at(6.0, base)
	assert_float(at_dawn.light_brightness).is_equal_approx(at_dusk.light_brightness, EPS)
	assert_float(at_dawn.sun_vector().x).is_equal_approx(-at_dusk.sun_vector().x, EPS)  # the sun from the other side
	assert_float(at_dawn.sun_vector().y).is_equal_approx(at_dusk.sun_vector().y, EPS)
	assert_float(AtmosphereDef.mirrored(15.0)).is_equal_approx(165.0, EPS)


func test_light_gradient_samples_and_light_from_sky() -> void:
	var a: AtmosphereDef = AtmosphereDef.new()
	a.light_gradient = _grad([Color.RED, Color.GREEN, Color.BLUE])
	var g: Gradient = a.light_baked()
	_same(g.sample(0.0), Color.RED)
	_same(g.sample(0.5), Color.GREEN)
	_same(g.sample(1.0), Color.BLUE)
	var l: Dictionary = a.look(0.0)
	assert_bool(AtmosphereDef.neutral(l)).is_false()
	_same(AtmosphereDef.shade(Color.WHITE, l, 0.0), Color.RED)  # white lit by the top of the gradient
	_same(AtmosphereDef.shade(Color.WHITE, l, 1.0), Color.BLUE)
	var s: AtmosphereDef = AtmosphereDef.new()
	s.sky_top = Color(0.2, 0.1, 0.4)
	s.sky_middle = Color(0.9, 0.5, 0.6)
	s.sky_horizon = Color(1.0, 0.6, 0.3)
	s.light_from_sky = 1.0
	var sg: Gradient = s.light_baked()
	_same(sg.sample(0.0), s.sky_top)
	_same(sg.sample(0.5), s.sky_middle)
	_same(sg.sample(1.0), s.sky_horizon)
	assert_object(AtmosphereDef.new().light_baked()).is_null()  # no gradient, no sky: neutral


func test_mixing_gradients_halfway() -> void:
	var a: AtmosphereDef = AtmosphereDef.new()
	var b: AtmosphereDef = AtmosphereDef.new()
	a.light_gradient = _grad([Color.RED, Color.BLUE])
	b.light_gradient = _grad([Color.BLUE, Color.WHITE])
	var m: AtmosphereDef = AtmosphereDef.mix(a, b, 0.5)
	for y: float in [0.0, 0.25, 0.5, 1.0]:
		_same(m.light_gradient.sample(y), a.light_gradient.sample(y).lerp(b.light_gradient.sample(y), 0.5))
	var flat: AtmosphereDef = AtmosphereDef.mix(AtmosphereDef.new(), b, 0.5)  # no gradient counts as white
	_same(flat.light_gradient.sample(0.0), Color.WHITE.lerp(Color.BLUE, 0.5))
	a.background_gradient = _grad([Color.BLACK, Color.WHITE])
	var hz: Dictionary = AtmosphereDef.mix(a, b, 0.5).look(-1000.0)
	_same((hz.haze_grad as Gradient).sample(0.0), Color.BLACK.lerp(b.background, 0.5))


func test_shadow_colour() -> void:
	var c: Color = Color(0.3, 0.5, 0.2)
	var plain: LightStep = LightStep.make(Color.WHITE, 1.0, 1.0, 0.6)
	var dark: Color = c * (1.0 - 0.6 * (1.0 - (c.r * 0.299 + c.g * 0.587 + c.b * 0.114)))
	_same(plain.shade(c), Color(dark, c.a))  # alpha 0: the old shadow step, toward black
	var purple: LightStep = LightStep.make(Color.WHITE, 1.0, 1.0, 0.6, Color(0.3, 0.1, 0.5, 1.0))
	assert_float(purple.shade(c).b).is_greater(plain.shade(c).b)  # deepens toward purple, not black
	_same(purple.lit(Color.BLACK, AtmosphereDef.LINE_LUM, AtmosphereDef.LINE_SAT), Color.BLACK)  # lines skip it


func test_sun_rim_maths() -> void:
	var img: Image = Image.create(20, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.fill_rect(Rect2i(5, 5, 10, 10), Color(0.8, 0.5, 0.3, 1.0))  # an opaque square
	var to_sun: Vector2 = Vector2.LEFT  # the sun on the left, light travelling right
	assert_float(AtmosphereDef.sun_rim_at(img, Vector2i(5, 10), to_sun, 3.0)).is_equal(1.0)  # the left edge: lit
	assert_float(AtmosphereDef.sun_rim_at(img, Vector2i(14, 10), to_sun, 3.0)).is_equal(0.0)  # the right edge: facing away
	assert_float(AtmosphereDef.sun_rim_at(img, Vector2i(10, 10), to_sun, 3.0)).is_equal(0.0)  # inside
	var a: AtmosphereDef = AtmosphereDef.new()
	a.sun_direction = 0.0
	assert_that(a.look(0.0).sun_dir).is_equal(Vector2.LEFT)  # the shader gets the way to the sun
	var m: ShaderMaterial = AtmosphereDef.material(a.look(0.0))  # strength 0: no sun on the material
	assert_float(m.get_shader_parameter(&"sun_strength")).is_equal(0.0)
	_same(AtmosphereDef.shade(Color(0.4, 0.6, 0.2), a.look(0.0)), Color(0.4, 0.6, 0.2))


func test_day_and_dawn_presets_are_gone() -> void:
	for p: String in ["res://content/atmospheres/day.tres", "res://content/atmospheres/dawn.tres"]:
		assert_bool(FileAccess.file_exists(p)).override_failure_message(p + " still exists").is_false()
	var hits: Array[String] = []
	for dir: String in ["res://areas", "res://content", "res://tests", "res://defs", "res://game"]:
		_find_refs(dir, hits)
	assert_array(hits).is_empty()


func _find_refs(dir: String, hits: Array[String]) -> void:
	for f: String in DirAccess.get_files_at(dir):
		if f.get_extension() in ["tres", "tscn", "gd"] and f != "test_light.gd":
			var text: String = FileAccess.get_file_as_string(dir.path_join(f))
			if text.contains("atmospheres/day.tres") or text.contains("atmospheres/dawn.tres"):
				hits.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		_find_refs(dir.path_join(d), hits)


func test_sun_rims_by_depth() -> void:
	var a: AtmosphereDef = AtmosphereDef.new()
	a.sun_strength = 1.0
	assert_float(a.look(0.0).sun_strength).is_equal(1.0)
	assert_float(a.look(-300.0).sun_strength).is_equal(1.0)  # near (the default)
	assert_float(a.look(-1000.0).sun_strength).is_equal(0.0)  # far: no rims
	a.sun_rims = AtmosphereDef.SunRims.PLAY
	assert_float(a.look(-100.0).sun_strength).is_equal(0.0)
	a.sun_rims = AtmosphereDef.SunRims.ALL
	assert_float(a.look(-1000.0).sun_strength).is_equal(1.0)


# ---------------- L3: light sources ----------------

func test_lamp_bands_at_the_right_distances() -> void:
	# 2 bands, hard edges: full inside half the radius, half out to the radius, nothing beyond
	assert_float(LampLight.banded(LampLight.falloff(10.0, 100.0), 2.0, 0.0, 0.5)).is_equal(1.0)
	assert_float(LampLight.banded(LampLight.falloff(49.0, 100.0), 2.0, 0.0, 0.5)).is_equal(1.0)
	assert_float(LampLight.banded(LampLight.falloff(51.0, 100.0), 2.0, 0.0, 0.5)).is_equal(0.5)
	assert_float(LampLight.banded(LampLight.falloff(99.0, 100.0), 2.0, 0.0, 0.5)).is_equal(0.5)
	assert_float(LampLight.banded(LampLight.falloff(101.0, 100.0), 2.0, 0.0, 0.5)).is_equal(0.0)
	# 3 bands: edges at a third and two thirds of the radius
	assert_float(LampLight.banded(LampLight.falloff(30.0, 90.0), 3.0, 0.0, 0.5)).is_equal_approx(2.0 / 3.0, EPS)
	assert_float(LampLight.banded(LampLight.falloff(65.0, 90.0), 3.0, 0.0, 0.5)).is_equal_approx(1.0 / 3.0, EPS)
	# a halftone fringe: just inside a band's outer edge, the dot's centre is in, its corner out
	var f: float = LampLight.falloff(49.0, 100.0)  # the inner band's outer edge, in its fringe
	assert_float(LampLight.banded(f, 2.0, 0.5, 0.0)).is_equal(1.0)
	assert_float(LampLight.banded(f, 2.0, 0.5, 0.99)).is_equal(0.5)


func test_lamp_rims_face_the_lamp() -> void:
	var img: Image = Image.create(20, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.fill_rect(Rect2i(5, 5, 10, 10), Color(0.8, 0.5, 0.3, 1.0))
	var lamp: Vector2 = Vector2(-50, 10)  # to the left
	var to_lamp: Vector2 = (lamp - Vector2(5, 10)).normalized()
	assert_float(AtmosphereDef.sun_rim_at(img, Vector2i(5, 10), to_lamp, 3.0)).is_equal(1.0)  # facing it, within the rim width
	assert_float(AtmosphereDef.sun_rim_at(img, Vector2i(9, 10), to_lamp, 3.0)).is_equal(0.0)  # 4 px in: past the rim width
	assert_float(AtmosphereDef.sun_rim_at(img, Vector2i(14, 10), (lamp - Vector2(14, 10)).normalized(), 3.0)).is_equal(0.0)  # facing away


func test_lamp_line_treatment() -> void:
	var lc: Color = Color(1.0, 0.8, 0.5)
	var ink: Color = Color(0.02, 0.02, 0.02)
	var k: float = AtmosphereDef.line_key(ink)
	var none: Color = LampLight.added(ink, k, lc, 1.0, 1.0, LampLight.LineMode.BLACK, 0.4, ink)
	_same(none, Color(0, 0, 0, 0))  # black: a keyed line gets nothing
	var fill: Color = Color(0.6, 0.4, 0.3)
	var lit: Color = LampLight.added(fill, AtmosphereDef.line_key(fill), lc, 1.0, 1.0, LampLight.LineMode.BLACK, 0.4, fill)
	_same(lit, Color(fill.r * lc.r, fill.g * lc.g, fill.b * lc.b, 0.0))  # a fill brought back in the lamp's colour
	var bleed: Color = LampLight.added(ink, k, lc, 1.0, 1.0, LampLight.LineMode.BLEED, 0.4, ink)
	assert_float(bleed.r).is_greater(0.0)
	var held: Color = LampLight.added(ink, k, lc, 1.0, 1.0, LampLight.LineMode.HOLD, 0.4, ink)
	_same(Color(ink.r + held.r, ink.g + held.g, ink.b + held.b), Color(lc.r * 0.4, lc.g * 0.4, lc.b * 0.4))  # takes the lamp's colour, darkened


func test_shadow_shapes() -> void:
	var box: PackedVector2Array = [Vector2(100, -10), Vector2(120, -10), Vector2(120, 10), Vector2(100, 10)]
	var light: Vector2 = Vector2.ZERO
	assert_bool(Lamps.in_shadow(Vector2(200, 0), box, light, 400.0)).is_true()  # behind the box
	assert_bool(Lamps.in_shadow(Vector2(50, 0), box, light, 400.0)).is_false()  # between the lamp and the box
	assert_bool(Lamps.in_shadow(Vector2(200, 100), box, light, 400.0)).is_false()  # off to the side
	assert_int(Lamps.shadow_quads(box, light, 400.0).size()).is_equal(4)
	var faces: Array[PackedVector2Array] = Lamps.shadow_faces(box, light, 400.0)
	assert_int(faces.size()).is_equal(3)  # the far edge and the two sides; not the edge facing the lamp
	for q: PackedVector2Array in faces:
		assert_bool(q[0].x > 100.0 or q[1].x > 100.0).is_true()
	var flipped: PackedVector2Array = box.duplicate()
	flipped.reverse()
	assert_int(Lamps.shadow_faces(flipped, light, 400.0).size()).is_equal(3)  # either winding
	assert_bool(Lamps.near(box, light, 150.0)).is_true()
	assert_bool(Lamps.near(box, light, 50.0)).is_false()


func test_lamp_brightness_follows_glow() -> void:
	var l: LampLight = auto_free(LampLight.new())
	l.strength = 0.8
	assert_float(Lamps.brightness(l, 0.0)).is_equal(0.0)  # by day: off
	assert_float(Lamps.brightness(l, 1.0)).is_equal_approx(0.8, EPS)
	l.always_on = true
	assert_float(Lamps.brightness(l, 0.0)).is_equal_approx(0.8, EPS)


func test_lamps_fill_the_table() -> void:
	var area: Area = Area.new()
	area.time = Area.TimeMode.FIXED
	area.atmosphere = load("res://content/atmospheres/night.tres")
	var play: DepthLayer = DepthLayer.new()
	play.name = "0 play"
	area.add_child(play)
	var far: DepthLayer = DepthLayer.new()
	far.name = "-1000"
	area.add_child(far)
	var a: LampLight = LampLight.new()
	a.halo = false
	var b: LampLight = LampLight.new()
	b.halo = false
	b.bands = 3
	play.add_child(a)
	play.add_child(b)
	for n: Node in [play, far, a, b]:
		n.owner = area
	add_child(area)
	auto_free(area)
	await await_idle_frame()
	var lamps: Lamps = area.get_node_or_null(Lamps.NAME)
	assert_object(lamps).is_not_null()
	lamps._process(1.0)
	assert_float(a.energy).is_equal(1.0)  # row 1
	assert_float(b.energy).is_equal(2.0)  # row 2
	var mats: Array[ShaderMaterial] = lamps.lit_materials()
	assert_bool(mats.has(area._play_mat)).is_true()
	assert_bool(mats.has(area._air_mats[far])).is_false()  # far layers aren't lamp-lit
	var bands: PackedFloat32Array = area._play_mat.get_shader_parameter(&"lamp_bands")
	assert_float(bands[1]).is_equal(3.0)
	var strength: PackedFloat32Array = area._play_mat.get_shader_parameter(&"lamp_strength")
	assert_float(strength[0]).is_equal_approx(a.strength, EPS)  # night: glow 1


func test_shadow_closeness_by_corner() -> void:
	var q: PackedVector2Array = [Vector2(100, 0), Vector2(100, 10), Vector2(400, 40), Vector2(400, 0)]
	var c: PackedColorArray = Lamps.closeness(q, Vector2.ZERO, 400.0)
	assert_float(c[0].a).is_equal_approx(0.75, EPS)  # 100 of 400 away
	assert_float(c[3].a).is_equal(0.0)  # at the reach
	assert_float(c[2].a).is_equal(0.0)  # past it
	assert_float(c[0].r).is_equal(1.0)  # the shadow starts at the edge's corners
	assert_float(c[1].r).is_equal(1.0)
	assert_float(c[2].r).is_equal(0.0)  # and ends at the far ones
	assert_float(c[3].r).is_equal(0.0)


# ---------------- L4: the day and night town ----------------

func test_active_when_windows() -> void:
	var night: Vector2 = ActiveWhen.window(ActiveWhen.When.NIGHT)
	assert_bool(ActiveWhen.inside(22.0, night)).is_true()
	assert_bool(ActiveWhen.inside(2.0, night)).is_true()  # past midnight
	assert_bool(ActiveWhen.inside(6.9, night)).is_true()
	assert_bool(ActiveWhen.inside(7.0, night)).is_false()  # the window's end isn't in it
	assert_bool(ActiveWhen.inside(12.0, night)).is_false()
	assert_bool(ActiveWhen.inside(21.0, night)).is_true()  # its start is
	var day: Vector2 = ActiveWhen.window(ActiveWhen.When.DAY)
	assert_bool(ActiveWhen.inside(12.0, day)).is_true()
	assert_bool(ActiveWhen.inside(19.0, day)).is_false()
	assert_bool(ActiveWhen.inside(19.0, ActiveWhen.window(ActiveWhen.When.DUSK))).is_true()
	assert_bool(ActiveWhen.inside(30.0, day)).is_false()  # 30 h is 6 h
	var hours: Vector2 = ActiveWhen.window(ActiveWhen.When.HOURS, 22.0, 4.0)
	assert_bool(ActiveWhen.inside(23.0, hours)).is_true()
	assert_bool(ActiveWhen.inside(3.0, hours)).is_true()
	assert_bool(ActiveWhen.inside(5.0, hours)).is_false()
	assert_bool(ActiveWhen.inside(5.0, ActiveWhen.window(ActiveWhen.When.ALWAYS))).is_true()


func _held_area_with_npcs() -> Array:
	var area: Area = Area.new()
	area.time = Area.TimeMode.HELD
	var night_npc: Npc = Npc.new()
	var nw: ActiveWhen = ActiveWhen.new()
	night_npc.add_child(nw)
	var day_npc: Npc = Npc.new()
	var dw: ActiveWhen = ActiveWhen.new()
	dw.when = ActiveWhen.When.NOT_NIGHT
	day_npc.add_child(dw)
	area.add_child(night_npc)
	area.add_child(day_npc)
	return [area, night_npc, day_npc]


func test_a_held_areas_nodes_follow_its_entry_time() -> void:
	var was: float = Progress.hour
	Progress.hour = 22.0
	var a: Array = _held_area_with_npcs()
	add_child(a[0])
	auto_free(a[0])
	var night_npc: Npc = a[1]
	var day_npc: Npc = a[2]
	assert_bool(night_npc.visible).is_true()
	assert_bool(night_npc.is_in_group(&"npc")).is_true()
	assert_bool(day_npc.visible).is_false()  # shut by night
	assert_bool(day_npc.is_in_group(&"npc")).is_false()  # can't be talked to
	assert_int(day_npc.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	WorldTime.step(3600.0)  # held: the clock doesn't move, nothing changes
	assert_bool(day_npc.visible).is_false()
	Progress.hour = 12.0
	var b: Array = _held_area_with_npcs()
	add_child(b[0])
	auto_free(b[0])
	assert_bool((b[1] as Npc).visible).is_false()
	assert_bool((b[2] as Npc).visible).is_true()
	assert_bool((b[2] as Npc).is_in_group(&"npc")).is_true()
	Progress.hour = was


func test_a_locked_door_stays_drawn() -> void:
	var was: float = Progress.hour
	Progress.hour = 23.0
	var area: Area = Area.new()
	var door: Exit = Exit.new()
	var w: ActiveWhen = ActiveWhen.new()
	w.when = ActiveWhen.When.NOT_NIGHT
	w.hide = false
	door.add_child(w)
	area.add_child(door)
	add_child(area)
	auto_free(area)
	assert_bool(door.visible).is_true()
	assert_bool(door.is_in_group(&"exit")).is_false()  # can't be used
	w.set_active(true, true)
	assert_bool(door.is_in_group(&"exit")).is_true()
	Progress.hour = was


func test_rest_and_night_rules() -> void:
	assert_float(RestSpot.wake_at(12.0)).is_equal(RestSpot.NIGHT)  # by day: rest until night
	assert_float(RestSpot.wake_at(19.0)).is_equal(RestSpot.MORNING)  # dusk: until morning
	assert_float(RestSpot.wake_at(2.0)).is_equal(RestSpot.MORNING)
	assert_int(TimeRules.category_for(true, true, true)).is_equal(Area.Category.NORMAL)  # a peaceful town at night: fight
	assert_int(TimeRules.category_for(true, true, false)).is_equal(Area.Category.PEACEFUL)
	assert_int(TimeRules.category_for(true, false, true)).is_equal(Area.Category.PEACEFUL)
	assert_int(TimeRules.category_for(false, true, false)).is_equal(Area.Category.NORMAL)


func test_the_town_has_its_night() -> void:
	var town: PackedScene = load("res://areas/town.tscn")
	var st: SceneState = town.get_state()
	var names: PackedStringArray = []
	for i: int in st.get_node_count():
		names.append(st.get_node_name(i))
	for n: String in ["TimeRules", "Npc_night_watch", "Rest_inn", "Entrance_inn", "Prowler0", "Lamp0", "Window0", "ClosedSign"]:
		assert_bool(names.has(n)).override_failure_message("town has no " + n).is_true()
