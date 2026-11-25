extends GdUnitTestSuite
## plans/particles.md P5: the sine path, the group shader taking a layer's look, the smoke column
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
