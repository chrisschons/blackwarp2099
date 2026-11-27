extends GdUnitTestSuite
## plans/complete/particles.md P5: the sine path, the group shader taking a layer's look, the smoke column
## leaning with the wind.

const EPS: float = 0.0001


func test_wave_offset_zero_at_birth() -> void:
	for phase: float in [0.0, 1.0, 2.5, 4.0]:
		assert_float(Fx.wave_offset(0.0, 5.0, 3.0, 0.7, phase)).is_equal_approx(0.0, EPS)


func test_wave_grows_with_age() -> void:
	var early: float = 0.0
	var late: float = 0.0
	for i: int in 100:
		var k: float = i / 100.0 * 2.0
		early = maxf(early, absf(Fx.wave_offset(k, 0.0, 6.0, 1.0, 0.3)))
		late = maxf(late, absf(Fx.wave_offset(6.0 + k, 0.0, 6.0, 1.0, 0.3)))
	assert_float(late).is_greater(early * 3.0)
	assert_float(Fx.wave_offset(1.3, 0.0, 0.0, 1.0, 0.3)).is_equal_approx(0.0, EPS)  # no amplitude, no sway


func test_group_shader_has_the_look_uniforms() -> void:
	var names: Array = Fx.GROUP_SHADER.get_shader_uniform_list().map(func(u: Dictionary) -> String: return u.name)
	for n: String in ["lit", "tint", "brightness", "saturation", "shadow", "amount", "color", "use_light_tex"]:
		assert_bool(names.has(n)).override_failure_message("missing uniform " + n).is_true()


func test_a_lit_look_reaches_the_group_material() -> void:
	var a: AmbientEffect = auto_free(AmbientEffect.new())
	a.effect = EffectDef.find(&"smoke-column")
	add_child(a)
	var m: ShaderMaterial = a.group_material()
	assert_object(m).is_not_null()
	assert_bool(m.get_shader_parameter(&"use_metaball")).is_true()
	var night: AtmosphereDef = load("res://content/atmospheres/night.tres")
	var look: Dictionary = night.look(-300.0)
	AtmosphereDef.set_look(m, look)
	assert_bool(m.get_shader_parameter(&"lit")).is_equal(look.has("tint") and not AtmosphereDef.neutral(look))
	assert_float(m.get_shader_parameter(&"amount")).is_equal_approx(look.amount, EPS)
	if look.has("tint"):
		assert_object(m.get_shader_parameter(&"tint")).is_equal(look.tint)


func test_smoke_leans_with_the_wind() -> void:
	var L: EffectLayer = EffectDef.find(&"smoke-column").layers[0]
	var calm: Dictionary = { "p": Vector2.ZERO, "v": Vector2(0, -45), "r": 7.0, "life": 4.0, "max": 4.0, "grow": 0.0,
		"L": L, "rot": 0.0, "spin": 0.0, "hits": 0, "rest": false }
	var windy: Dictionary = calm.duplicate()
	var wind: Dictionary = { "direction": 0.0, "strength": 60.0, "gust": 0.0, "scale": 500.0, "speed": 200.0 }
	var none: Array[Dictionary] = []
	for i: int in 60:
		Fx.step_particle(calm, L, 1.0 / 60.0, 0.0, null, none)
		Fx.step_particle(windy, L, 1.0 / 60.0, 0.0, null, none, wind)
	assert_float((windy.p as Vector2).x - (calm.p as Vector2).x).is_equal_approx(60.0, 3.0)  # a second of wind (the flow field differs a little)
	assert_float((windy.p as Vector2).y).is_less(0.0)  # still rising


# ---------------- the smoke in the rain (RainResponse) ----------------

const SMOKE_RAIN: String = "res://content/effects/smoke-rain.tres"


func _puffs(d: EffectDef) -> EffectLayer:
	return d.layers[0]


func test_dry_smoke_looks_the_same() -> void:
	var src: EffectDef = EffectDef.find(&"smoke-column")
	var live: EffectDef = src.duplicate(true)
	var r: RainResponse = load(SMOKE_RAIN)
	r.apply(src, live, 0.8)
	r.apply(src, live, 0.0)
	var a: EffectLayer = _puffs(src)
	var b: EffectLayer = _puffs(live)
	for f: StringName in [&"speed", &"speed_plus", &"gravity", &"life", &"life_plus", &"arc", &"from_radius", &"wind", &"flow_strength"]:
		assert_float(float(b.get(f))).override_failure_message(String(f)).is_equal_approx(float(a.get(f)), EPS)
	assert_array(Array(b.colors.colors)).is_equal(Array(a.colors.colors))


func test_rain_never_touches_the_original() -> void:
	var src: EffectDef = EffectDef.find(&"smoke-column")
	var speed: float = _puffs(src).speed
	var c0: Color = _puffs(src).colors.colors[0]
	var live: EffectDef = src.duplicate(true)
	(load(SMOKE_RAIN) as RainResponse).apply(src, live, 1.0)
	assert_float(_puffs(src).speed).is_equal(speed)
	assert_object(_puffs(src).colors.colors[0]).is_equal(c0)


func test_the_column_never_drops_below_its_floor() -> void:
	var r: RainResponse = load(SMOKE_RAIN)
	assert_float(r.height(0.0)).is_equal_approx(1.0, EPS)
	assert_float(r.height(1.0)).is_equal_approx(r.height_min, EPS)
	for i: int in 21:
		var k: float = i / 20.0
		assert_float(r.height(k)).is_greater_equal(r.height_min - EPS)
		assert_float(r.rise(k) * r.life(k)).is_equal_approx(r.height(k), EPS)  # reach = rise × life
	var steep: RainResponse = r.duplicate()
	steep.height_curve = Curve.new()
	steep.height_curve.add_point(Vector2(0, 0))
	steep.height_curve.add_point(Vector2(0.3, 1))
	steep.height_curve.add_point(Vector2(1, 1))
	assert_float(steep.height(0.6)).is_equal_approx(steep.height_min, 0.001)


func test_rain_shortens_life_and_spreads_it_out() -> void:
	var r: RainResponse = load(SMOKE_RAIN)
	assert_float(r.life(1.0)).is_less(r.life(0.3))
	assert_float(r.spread(1.0)).is_greater(r.spread(0.3))
	assert_float(r.wind(1.0)).is_greater(1.0)
	var src: EffectDef = EffectDef.find(&"smoke-column")
	var live: EffectDef = src.duplicate(true)
	r.apply(src, live, 1.0)
	assert_float(_puffs(live).life).is_less(_puffs(src).life)
	assert_float(_puffs(live).arc).is_greater(_puffs(src).arc)
	assert_float(_puffs(live).wind).is_greater(_puffs(src).wind)


func test_steam_only_in_heavy_rain_and_strongest_at_the_base() -> void:
	var r: RainResponse = load(SMOKE_RAIN)
	assert_float(r.steam(0.3)).is_equal(0.0)
	assert_float(r.steam(0.5)).is_equal(0.0)
	assert_float(r.steam(1.0)).is_equal_approx(r.steam_max, EPS)
	var src: EffectDef = EffectDef.find(&"smoke-column")
	var live: EffectDef = src.duplicate(true)
	r.apply(src, live, 1.0)
	var g0: Gradient = _puffs(src).colors
	var g1: Gradient = _puffs(live).colors
	var base_shift: float = g1.colors[0].v - g0.colors[0].v
	var top_shift: float = g1.colors[-1].v - g0.colors[-1].v
	assert_float(g1.colors[-1].v).is_greater(g0.colors[-1].v)  # paler
	assert_float(base_shift / maxf(1.0 - g0.colors[0].v, 0.001)).is_greater(top_shift / maxf(1.0 - g0.colors[-1].v, 0.001))


func test_rain_eases_in() -> void:
	var r: RainResponse = load(SMOKE_RAIN)
	var v: float = 0.0
	for i: int in 60:  # one second at 60 fps
		v = RainResponse.eased(v, 1.0, 1.0 / 60.0, r.ease_seconds)
	assert_float(v).is_between(0.1, 0.7)  # partway, not snapped
	for i: int in 60 * 4:
		v = RainResponse.eased(v, 1.0, 1.0 / 60.0, r.ease_seconds)
	assert_float(v).is_greater(0.9)


func test_an_emitter_with_a_response_works_on_a_copy() -> void:
	var a: AmbientEffect = auto_free(AmbientEffect.new())
	a.effect = EffectDef.find(&"smoke-column")
	a.rain_response = load(SMOKE_RAIN)
	add_child(a)
	assert_object(a.effect).is_not_same(EffectDef.find(&"smoke-column"))
	assert_float(_puffs(a.effect).speed).is_equal(_puffs(EffectDef.find(&"smoke-column")).speed)
