extends GdUnitTestSuite
## plans/complete/particles.md P4: the area's wind (Area.wind_at) and effects taking it (EffectLayer.wind).

const EPS: float = 0.001


func _wind(strength: float, gust: float, direction: float = 0.0) -> Dictionary:
	return { "direction": direction, "strength": strength, "gust": gust, "scale": 500.0, "speed": 200.0 }


func test_no_gusts_is_the_base_wind_everywhere() -> void:
	for p: Vector2 in [Vector2.ZERO, Vector2(3000, -200), Vector2(-77, 9999)]:
		var w: Vector2 = Area.wind_at(p, 12.5, 90.0, 40.0, 0.0, 500.0, 200.0)
		assert_float(w.x).is_equal_approx(0.0, EPS)
		assert_float(w.y).is_equal_approx(40.0, EPS)


func test_gusts_near_points_alike_far_ones_differ() -> void:
	var near_max: float = 0.0
	var far_max: float = 0.0
	for i: int in 40:
		var p: Vector2 = Vector2(i * 137.0, i * 53.0)
		var a: float = Area.wind_at(p, 3.0, 0.0, 100.0, 0.8, 500.0, 200.0).x
		var b: float = Area.wind_at(p + Vector2(8, 0), 3.0, 0.0, 100.0, 0.8, 500.0, 200.0).x
		var c: float = Area.wind_at(p + Vector2(2000, 700), 3.0, 0.0, 100.0, 0.8, 500.0, 200.0).x
		near_max = maxf(near_max, absf(a - b))
		far_max = maxf(far_max, absf(a - c))
	assert_float(near_max).is_less(8.0)
	assert_float(far_max).is_greater(30.0)


func test_gusts_travel_downwind() -> void:
	# What's at p now is at p + speed × dt (downwind) dt later.
	var p: Vector2 = Vector2(400, 100)
	var now: Vector2 = Area.wind_at(p, 1.0, 0.0, 100.0, 0.8, 500.0, 200.0)
	var later: Vector2 = Area.wind_at(p + Vector2(200, 0), 2.0, 0.0, 100.0, 0.8, 500.0, 200.0)
	assert_float(later.x).is_equal_approx(now.x, EPS)


func _particle(L: EffectLayer) -> Dictionary:
	return { "p": Vector2.ZERO, "v": Vector2.ZERO, "r": 1.0, "life": 1.0, "max": 1.0, "grow": 0.0, "L": L,
		"rot": 0.0, "spin": 0.0, "hits": 0, "rest": false }


func test_layer_without_wind_ignores_it() -> void:
	var L: EffectLayer = EffectLayer.new()
	var q: Dictionary = _particle(L)
	Fx.step_particle(q, L, 0.1, 0.0, null, [], _wind(100.0, 0.0))
	assert_vector(q.p).is_equal(Vector2.ZERO)


func test_full_wind_adds_the_whole_wind() -> void:
	var L: EffectLayer = EffectLayer.new()
	L.wind = 1.0
	var q: Dictionary = _particle(L)
	Fx.step_particle(q, L, 0.1, 0.0, null, [], _wind(100.0, 0.0))
	assert_float((q.p as Vector2).x).is_equal_approx(10.0, EPS)
	L.wind = 0.3
	var r: Dictionary = _particle(L)
	Fx.step_particle(r, L, 0.1, 0.0, null, [], _wind(100.0, 0.0))
	assert_float((r.p as Vector2).x).is_equal_approx(3.0, EPS)


func test_wind_in_a_scaled_space() -> void:
	# An emitter drawn at 2× moves its particles half as far in its own space for the same wind.
	var w: Dictionary = _wind(100.0, 0.0)
	var xf: Transform2D = Transform2D(0.0, Vector2(2, 2), 0.0, Vector2(50, 0))
	w.xf = xf
	w.inv = xf.affine_inverse()
	assert_float(Fx.wind_push(Vector2.ZERO, 1.0, 0.0, w).x).is_equal_approx(50.0, EPS)
