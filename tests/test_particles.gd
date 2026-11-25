extends GdUnitTestSuite
## plans/particles.md P1: streaks, bounces off terrain, the caller's count shared between layers.

const EPS: float = 0.0001


## A floor: everything at y >= 100 is solid (not baked, so the exact test).
func _floor() -> Solids:
	var s: Solids = Solids.new()
	s.add(PackedVector2Array([Vector2(-1000, 100), Vector2(1000, 100), Vector2(1000, 1000), Vector2(-1000, 1000)]))
	return s


func _layer(collide: bool, bounces: int) -> EffectLayer:
	var L: EffectLayer = EffectLayer.new()
	L.collide = collide
	L.bounces = bounces
	L.bounce = 0.5
	L.friction = 0.0
	return L


func _particle(L: EffectLayer, p: Vector2, v: Vector2) -> Dictionary:
	return { "p": p, "v": v, "r": 2.0, "life": 1.0, "max": 1.0, "grow": 0.0, "L": L, "rot": 0.0, "spin": 0.0,
		"hits": 0, "rest": false }


func test_streak_length_from_speed() -> void:
	assert_float(Fx.streak_length(200.0, 0.03, 2.0)).is_equal_approx(6.0, EPS)


func test_streak_length_minimum_is_size() -> void:
	assert_float(Fx.streak_length(10.0, 0.03, 2.0)).is_equal_approx(2.0, EPS)
	assert_float(Fx.streak_length(0.0, 0.03, 1.5)).is_equal_approx(1.5, EPS)


func test_bounce_off_flat_floor() -> void:
	var v: Vector2 = Fx.bounce_velocity(Vector2(100, 200), Vector2.UP, 0.4, 0.3)
	assert_float(v.x).is_equal_approx(70.0, EPS)  # 1 - friction along it
	assert_float(v.y).is_equal_approx(-80.0, EPS)  # bounce of the speed into it, back out


func test_bounce_leaving_surface_unchanged() -> void:
	assert_vector(Fx.bounce_velocity(Vector2(10, -50), Vector2.UP, 0.4, 0.3)).is_equal(Vector2(10, -50))


func test_normal_at_floor_is_up() -> void:
	var n: Vector2 = _floor().normal_at(Vector2(0, 102))
	assert_float(n.x).is_equal_approx(0.0, EPS)
	assert_float(n.y).is_equal_approx(-1.0, EPS)


func test_hit_bounces_back_up() -> void:
	var L: EffectLayer = _layer(true, 1)
	var q: Dictionary = _particle(L, Vector2(0, 95), Vector2(0, 300))
	Fx.step_particle(q, L, 1.0 / 30.0, 0.0, _floor())
	assert_int(q.hits).is_equal(1)
	assert_bool(q.rest).is_false()
	assert_float((q.v as Vector2).y).is_equal_approx(-150.0, EPS)
	assert_float((q.p as Vector2).y).is_less(100.0)


func test_used_up_bounces_stops() -> void:
	var L: EffectLayer = _layer(true, 0)
	var q: Dictionary = _particle(L, Vector2(0, 95), Vector2(0, 300))
	Fx.step_particle(q, L, 1.0 / 30.0, 0.0, _floor())
	assert_bool(q.rest).is_true()
	assert_vector(q.v).is_equal(Vector2.ZERO)
	var p: Vector2 = q.p
	Fx.step_particle(q, L, 1.0 / 30.0, 0.0, _floor())
	assert_vector(q.p).is_equal(p)  # stays put


func test_collide_off_ignores_solids() -> void:
	var L: EffectLayer = _layer(false, 1)
	var q: Dictionary = _particle(L, Vector2(0, 95), Vector2(0, 300))
	Fx.step_particle(q, L, 1.0 / 30.0, 0.0, _floor())
	assert_int(q.hits).is_equal(0)
	assert_float((q.p as Vector2).y).is_greater(100.0)


func test_count_share() -> void:
	assert_int(Fx.share(8, 0.25, 0.5)).is_equal(2)
	assert_int(Fx.share(2, 0.25, 0.4)).is_equal(1)  # half a particle: one when the roll is under 0.5
	assert_int(Fx.share(2, 0.25, 0.6)).is_equal(0)
	assert_int(Fx.share(5, 1.0, 0.99)).is_equal(5)
