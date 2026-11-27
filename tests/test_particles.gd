extends GdUnitTestSuite
## plans/complete/particles.md P1: streaks, bounces off terrain, the caller's count shared between layers.

const EPS: float = 0.0001

var _landed: Array[Dictionary] = []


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
	Fx.step_particle(q, L, 1.0 / 30.0, 0.0, _floor(), _landed)
	assert_int(q.hits).is_equal(1)
	assert_bool(q.rest).is_false()
	assert_float((q.v as Vector2).y).is_equal_approx(-150.0, EPS)
	assert_float((q.p as Vector2).y).is_less(100.0)


func test_used_up_bounces_stops() -> void:
	var L: EffectLayer = _layer(true, 0)
	var q: Dictionary = _particle(L, Vector2(0, 95), Vector2(0, 300))
	Fx.step_particle(q, L, 1.0 / 30.0, 0.0, _floor(), _landed)
	assert_bool(q.rest).is_true()
	assert_vector(q.v).is_equal(Vector2.ZERO)
	var p: Vector2 = q.p
	Fx.step_particle(q, L, 1.0 / 30.0, 0.0, _floor(), _landed)
	assert_vector(q.p).is_equal(p)  # stays put


func test_collide_off_ignores_solids() -> void:
	var L: EffectLayer = _layer(false, 1)
	var q: Dictionary = _particle(L, Vector2(0, 95), Vector2(0, 300))
	Fx.step_particle(q, L, 1.0 / 30.0, 0.0, _floor(), _landed)
	assert_int(q.hits).is_equal(0)
	assert_float((q.p as Vector2).y).is_greater(100.0)


func test_count_share() -> void:
	assert_int(Fx.share(8, 0.25, 0.5)).is_equal(2)
	assert_int(Fx.share(2, 0.25, 0.4)).is_equal(1)  # half a particle: one when the roll is under 0.5
	assert_int(Fx.share(2, 0.25, 0.6)).is_equal(0)
	assert_int(Fx.share(5, 1.0, 0.99)).is_equal(5)


# ---------------- P2: settling, landing, lit effects, shards ----------------

func test_slow_particle_settles_and_fades_after_rest_time() -> void:
	var L: EffectLayer = _layer(true, 3)
	L.bounce = 0.2
	L.rest_speed = 100.0
	L.rest_time = 1.0
	var q: Dictionary = _particle(L, Vector2(0, 95), Vector2(0, 300))
	Fx.step_particle(q, L, 1.0 / 30.0, 0.0, _floor(), _landed)
	assert_bool(q.rest).is_true()  # bounced off at 60, under rest_speed
	assert_vector(q.v).is_equal(Vector2.ZERO)
	for i: int in 30:  # lying there for rest_time
		Fx.step_particle(q, L, 1.0 / 30.0, 0.0, _floor(), _landed)
	assert_float(q.life).is_greater(0.0)
	assert_float(Fx.settle_look(q.rest_age, L.rest_time).x).is_equal_approx(0.0, 0.05)
	for i: int in 20:
		Fx.step_particle(q, L, 1.0 / 30.0, 0.0, _floor(), _landed)
	assert_float(q.life).is_less_equal(0.0)


func test_settle_look_ink_then_out() -> void:
	assert_vector(Fx.settle_look(0.5, 1.0)).is_equal(Vector2(0, 1))
	var mid: Vector2 = Fx.settle_look(1.0 + Fx.SETTLE_FADE * 0.5, 1.0)
	assert_float(mid.x).is_equal_approx(1.0, EPS)  # all ink, still there
	assert_float(mid.y).is_equal_approx(1.0, EPS)
	assert_float(Fx.settle_look(1.0 + Fx.SETTLE_FADE, 1.0).y).is_equal_approx(0.0, EPS)


func test_on_land_once_per_particle_and_capped() -> void:
	var L: EffectLayer = _layer(true, 5)
	L.on_land = EffectDef.new()
	var counter: Dictionary = { "left": 2 }
	var landed: Array[Dictionary] = []
	var one: Dictionary = _particle(L, Vector2(0, 95), Vector2(0, 300))
	one.land = counter
	for i: int in 20:  # it bounces several times; lands once
		one.v = Vector2(0, 300)
		Fx.step_particle(one, L, 1.0 / 30.0, 0.0, _floor(), landed)
	assert_int(landed.size()).is_equal(1)
	for k: int in 3:  # three more: only one is left
		var q: Dictionary = _particle(L, Vector2(k * 10.0, 95), Vector2(0, 300))
		q.land = counter
		Fx.step_particle(q, L, 1.0 / 30.0, 0.0, _floor(), landed)
	assert_int(landed.size()).is_equal(2)
	assert_vector(landed[0].dir).is_equal(Vector2.UP)


func _burst_def(lit: bool) -> EffectDef:
	var d: EffectDef = EffectDef.new()
	d.lit = lit
	var L: EffectLayer = EffectLayer.new()
	L.burst = 3
	d.layers = [L]
	return d


func test_lit_effect_draws_under_lit_node() -> void:
	var fx: Fx = auto_free(Fx.new())
	add_child(fx)
	fx.play(_burst_def(true))
	assert_int((fx._lit.parts as Array).size()).is_equal(3)
	assert_int((fx._over.parts as Array).size()).is_equal(0)
	fx.play(_burst_def(false))
	assert_int((fx._over.parts as Array).size()).is_equal(3)
	assert_int((fx._lit.parts as Array).size()).is_equal(3)


func test_shard_textures_exist_and_differ() -> void:
	assert_int(Fx.SHARDS.size()).is_greater_equal(4)
	var a: PackedByteArray = Fx.SHARDS[0].get_image().get_data()
	var b: PackedByteArray = Fx.SHARDS[1].get_image().get_data()
	assert_bool(a == b).is_false()
