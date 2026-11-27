extends GdUnitTestSuite
## plans/underground.md: UG1 depth looks (DepthKey, Area time Depth), UG2 the player's light and
## light zones.

const EPS: float = 0.0001


func _keys() -> Array[DepthKey]:
	var dim: AtmosphereDef = AtmosphereDef.new()
	dim.light_brightness = 0.5
	dim.glow = 1.0
	var out: Array[DepthKey] = [DepthKey.make(500.0, null), DepthKey.make(1500.0, dim)]
	return out


# UG1: depth instead of time.

func test_between_clamps_above_and_below_the_keys() -> void:
	var ys: Array[float] = [1500.0, 500.0]  # (any order)
	assert_array(DepthKey.between(ys, 0.0)).is_equal([1, 1, 0.0])
	assert_array(DepthKey.between(ys, 9000.0)).is_equal([0, 0, 0.0])
	var mid: Array = DepthKey.between(ys, 1000.0)
	assert_int(mid[0]).is_equal(1)
	assert_int(mid[1]).is_equal(0)
	assert_float(mid[2]).is_equal_approx(0.5, EPS)
	assert_array(DepthKey.between([] as Array[float], 10.0)).is_equal([-1, -1, 0.0])


func test_look_at_is_each_key_at_its_height_and_blends_between() -> void:
	var base: AtmosphereDef = AtmosphereDef.new()
	var keys: Array[DepthKey] = _keys()
	assert_float(DepthKey.look_at(keys, 200.0, base).light_brightness).is_equal_approx(1.0, EPS)
	assert_float(DepthKey.look_at(keys, 1500.0, base).light_brightness).is_equal_approx(0.5, EPS)
	assert_float(DepthKey.look_at(keys, 3000.0, base).light_brightness).is_equal_approx(0.5, EPS)
	var half: AtmosphereDef = DepthKey.look_at(keys, 1000.0, base)
	assert_float(half.light_brightness).is_equal_approx(0.75, EPS)
	assert_float(half.glow).is_equal_approx(0.5, EPS)
	assert_object(DepthKey.look_at([] as Array[DepthKey], 1000.0, base)).is_same(base)


func test_ease_toward_snaps_with_no_ease_and_closes_in_otherwise() -> void:
	assert_float(DepthKey.ease_toward(0.0, 100.0, 0.016, 0.0)).is_equal(100.0)
	assert_float(DepthKey.ease_toward(NAN, 100.0, 0.016, 1.0)).is_equal(100.0)
	var y: float = 0.0
	var last: float = 0.0
	for i: int in 60:
		y = DepthKey.ease_toward(y, 100.0, 1.0 / 60.0, 1.0)
		assert_float(y).is_greater(last)
		assert_float(y).is_less(100.0)
		last = y
	assert_float(y).is_between(55.0, 70.0)  # one time constant: about 63 %


func test_a_depth_area_looks_like_the_key_at_its_height() -> void:
	var a: Area = auto_free(Area.new())
	a.depth_keys = _keys()
	a.time = Area.TimeMode.DEPTH
	a._depth_y = 1500.0
	a._depth_air = null
	assert_float(a.air().light_brightness).is_equal_approx(0.5, EPS)
	a._depth_y = 100.0
	a._depth_air = null
	assert_float(a.air().light_brightness).is_equal_approx(1.0, EPS)
	a._depth_y = 1000.0
	a._depth_air = null
	assert_float(a.air().glow).is_equal_approx(0.5, 0.011)  # (in DEPTH_STEP steps)


func test_a_depth_area_ignores_the_clock() -> void:
	var a: Area = auto_free(Area.new())
	a.depth_keys = _keys()
	a.time = Area.TimeMode.DEPTH
	a._depth_y = 100.0
	a._depth_air = null
	var was: float = WorldTime.hour()
	WorldTime.set_hour(12.0)
	var day: float = a.air().light_brightness
	WorldTime.set_hour(0.0)
	a._depth_air = null
	assert_float(a.air().light_brightness).is_equal(day)
	WorldTime.set_hour(was)


func test_the_look_is_only_remade_in_steps() -> void:
	var a: Area = auto_free(Area.new())
	a.depth_keys = _keys()
	var p: Array = a._depth_at(1000.0)
	var q: Array = a._depth_at(1002.0)  # 0.2 % further: the same step
	assert_array(p).is_equal(q)
	assert_array(a._depth_at(1100.0)).is_not_equal(p)


# UG2: light in the dark.

func test_the_player_light_is_strongest_in_the_dark() -> void:
	var l: PlayerLight = auto_free(PlayerLight.new())
	assert_bool(l.always_on).is_false()
	assert_float(Lamps.brightness(l, 0.0)).is_equal(0.0)
	assert_float(Lamps.brightness(l, 0.5)).is_equal_approx(l.strength * 0.5, EPS)
	assert_float(Lamps.brightness(l, 1.0)).is_equal_approx(l.strength, EPS)
	assert_bool(l.shadows).is_false()
	assert_bool(l.halo).is_false()


func test_the_player_light_follows() -> void:
	assert_vector(PlayerLight.followed(Vector2.ZERO, Vector2(100, 0), 0.016, 0.0)).is_equal(Vector2(100, 0))
	var p: Vector2 = PlayerLight.followed(Vector2.ZERO, Vector2(100, 0), 0.016, 0.08)
	assert_float(p.x).is_between(1.0, 99.0)


func test_zone_value_inside_fades_from_the_source_and_falls_off_outside() -> void:
	var r: Rect2 = Rect2(-100, -200, 200, 200)  # the source at the bottom middle
	assert_float(LightZone.zone_value(Vector2(0, -1), r, 50.0, 0.0)).is_equal_approx(1.0, EPS)
	var near: float = LightZone.zone_value(Vector2(0, -10), r, 50.0, 0.6)
	var far: float = LightZone.zone_value(Vector2(0, -190), r, 50.0, 0.6)
	assert_float(near).is_greater(far)
	assert_float(far).is_greater_equal(0.4 - EPS)
	var inside: float = LightZone.zone_value(Vector2(-100, -100), r, 50.0, 0.0)
	assert_float(LightZone.zone_value(Vector2(-125, -100), r, 50.0, 0.0)).is_equal_approx(inside * 0.5, EPS)
	assert_float(LightZone.zone_value(Vector2(-150, -100), r, 50.0, 0.0)).is_equal(0.0)
	assert_float(LightZone.zone_value(Vector2(-400, -100), r, 50.0, 0.0)).is_equal(0.0)
	assert_float(LightZone.zone_value(Vector2(-101, -100), r, 0.0, 0.0)).is_equal(0.0)


func test_a_zone_is_always_on_and_its_kinds_set_a_look() -> void:
	var z: LightZone = auto_free(LightZone.new())
	assert_bool(z.always_on).is_true()
	assert_float(Lamps.brightness(z, 0.0)).is_equal(z.strength)
	z.apply_kind(LightZone.Kind.LAVA)
	assert_float(z.color.r).is_greater(z.color.b)
	assert_int(z.line_mode).is_equal(LampLight.LineMode.HOLD)
	z.apply_kind(LightZone.Kind.CRYSTAL)
	assert_float(z.color.b).is_greater(z.color.r)


func test_a_zone_bakes_its_texture_around_its_rectangle() -> void:
	var z: LightZone = LightZone.new()
	z.size = Vector2(400, 200)
	z.centre = Vector2(0, -100)
	z.spill = 100.0
	add_child(z)
	assert_object(z.texture).is_not_null()
	assert_vector(z.offset).is_equal(Vector2(0, -100))
	var t: Vector2 = Vector2(z.texture.get_width(), z.texture.get_height()) * z.texture_scale
	assert_float(t.x).is_greater_equal(600.0)
	assert_float(t.y).is_greater_equal(400.0)
	z.queue_free()


func test_an_ambient_heat_haze_gets_the_refract_material() -> void:
	var m: ShaderMaterial = AmbientEffect.refract_material(load("res://content/effects/lava-haze.tres"))
	assert_object(m).is_not_null()
	assert_object(m.shader).is_same(Fx.REFRACT_SHADER)
	assert_float(float(m.get_shader_parameter(&"amount"))).is_equal(5.0)
	assert_object(AmbientEffect.refract_material(load("res://content/effects/embers.tres"))).is_null()
