extends GdUnitTestSuite
## plans/water.md SW1: the spring surface (SpringRow) and the Water piece's height lookups.

const EPS: float = 0.0001


func _row(n: int, damping: float = 0.02) -> SpringRow:
	var r: SpringRow = SpringRow.new(n)
	r.stiffness = 0.02
	r.damping = damping
	r.spread = 0.2
	r.passes = 4
	return r


func test_still_water_stays_flat() -> void:
	var r: SpringRow = _row(50)
	for i: int in 200:
		r.step()
	for i: int in r.size():
		assert_float(r.h[i]).is_equal(0.0)
	assert_bool(r.is_calm()).is_true()


func test_a_poke_spreads_to_its_neighbours() -> void:
	var r: SpringRow = _row(50)
	r.push(25, 5.0)
	r.step()
	assert_float(r.h[25]).is_greater(0.0)
	assert_float(r.h[24]).is_greater(0.0)
	assert_float(r.h[26]).is_greater(0.0)
	assert_float(r.h[24]).is_equal_approx(r.h[26], EPS)  # both ways alike
	assert_float(r.h[10]).is_equal(0.0)  # not far yet
	for i: int in 20:
		r.step()
	assert_float(absf(r.h[10])).is_greater(0.0)  # later it has travelled


func test_damping_drains_the_energy() -> void:
	var r: SpringRow = _row(80)
	r.push(40, 6.0)
	for i: int in 20:
		r.step()
	var early: float = r.energy()
	for i: int in 300:
		r.step()
	assert_float(r.energy()).is_less(early * 0.1)


func test_waves_bounce_off_the_ends() -> void:
	# The same poke near the end of a short row and in a long one: once the wave has reached the
	# short row's end, the short row keeps it (it bounced back) while the long one lets it travel on.
	var short: SpringRow = _row(120, 0.0)
	var long: SpringRow = _row(400, 0.0)
	short.push(100, 6.0)
	long.push(100, 6.0)
	for i: int in 150:
		short.step()
		long.step()
	assert_float(short.energy(0, 120)).is_greater(long.energy(0, 120) * 1.5)
	# And the reflected wave is back near the poke: the short row has more there.
	assert_float(short.energy(80, 120)).is_greater(long.energy(80, 120))


func test_calm_only_when_every_column_rests() -> void:
	var r: SpringRow = _row(30)
	assert_bool(r.is_calm()).is_true()
	r.push(29, 1.0)  # one column at the very end
	assert_bool(r.is_calm()).is_false()
	assert_bool(r.is_calm(0.05, 0, 29)).is_true()  # a window without it is calm
	for i: int in 2000:
		r.step()
	assert_bool(r.is_calm()).is_true()  # damped back to rest
	r.h[3] = 0.2
	assert_bool(r.is_calm()).is_false()
	r.settle()
	assert_bool(r.is_calm()).is_true()


func test_a_window_steps_only_its_columns() -> void:
	var r: SpringRow = _row(60)
	r.push(30, 5.0)
	r.push(5, 5.0)
	for i: int in 10:
		r.step(20, 40)
	assert_float(r.h[5]).is_equal(0.0)  # outside: untouched
	assert_float(r.h[19]).is_equal(0.0)
	assert_float(absf(r.h[25])).is_greater(0.0)


func test_height_between_columns_is_their_blend() -> void:
	var r: SpringRow = _row(10)
	r.h[2] = 4.0
	r.h[3] = 8.0
	assert_float(r.height_at_column(2.0)).is_equal_approx(4.0, EPS)
	assert_float(r.height_at_column(2.5)).is_equal_approx(6.0, EPS)
	assert_float(r.height_at_column(2.25)).is_equal_approx(5.0, EPS)
	assert_float(r.height_at_column(-3.0)).is_equal_approx(0.0, EPS)  # clamped to the ends
	var w: Water = auto_free(Water.new())
	w.idle_wave = 0.0
	w.right = 80.0
	w.surface_y = 100.0
	w.springs.resize(Water.columns_for(80.0, 8.0))
	assert_int(w.columns()).is_equal(11)
	w.springs.h[2] = 4.0
	w.springs.h[3] = 8.0
	assert_float(w.column_step()).is_equal_approx(8.0, EPS)
	assert_float(w.height_at(20.0)).is_equal_approx(6.0, EPS)
	assert_float(w.surface_at(20.0)).is_equal_approx(106.0, EPS)
	assert_bool(w.covers(40.0)).is_true()
	assert_bool(w.covers(90.0)).is_false()


func test_idle_wave_is_flat_without_amplitude() -> void:
	assert_float(Water.idle_at(123.0, 4.5, 0.0, 200.0, 1.0)).is_equal(0.0)
	var m: float = 0.0
	for i: int in 100:
		m = maxf(m, absf(Water.idle_at(i * 7.0, 1.0, 2.0, 200.0, 1.0)))
	assert_float(m).is_greater(0.5)
	assert_float(m).is_less_equal(2.0 + EPS)


# ---- SW2: things make waves ----

func _water(width: float) -> Water:
	var w: Water = auto_free(Water.new())
	w.idle_wave = 0.0
	w.right = width
	w.springs.resize(Water.columns_for(width, 8.0))
	return w


func test_disturb_pushes_most_under_x_and_fades() -> void:
	var w: Water = _water(400.0)
	w.disturb(200.0, 64.0, 5.0)  # column 25, four columns each side
	var v: PackedFloat32Array = w.springs.v
	assert_float(v[25]).is_equal_approx(5.0, EPS)
	assert_float(v[24]).is_less(v[25])
	assert_float(v[22]).is_less(v[24])
	assert_float(v[22]).is_greater(0.0)
	assert_float(v[24]).is_equal_approx(v[26], EPS)
	assert_float(v[21]).is_equal(0.0)  # the bump's edge
	assert_float(v[0]).is_equal(0.0)
	w.disturb(200.0, 64.0, 500.0)  # capped
	assert_float(w.springs.v[25]).is_equal_approx(5.0 + Water.MAX_PUSH, EPS)


func test_crossing_push_follows_vertical_speed() -> void:
	var down: float = Water.crossing_push(400.0, 16.0)
	assert_float(down).is_greater(0.0)  # going in pushes down
	assert_float(Water.crossing_push(-400.0, 16.0)).is_equal_approx(-down, EPS)  # coming out pulls up
	assert_float(Water.crossing_push(800.0, 16.0)).is_equal_approx(down * 2.0, EPS)
	assert_float(Water.crossing_push(400.0, 32.0)).is_greater(down)  # bigger bodies harder
	assert_float(Water.crossing_push(1.0e6, 16.0)).is_equal(Water.MAX_PUSH)
	assert_float(Water.splash_power(20.0, 16.0)).is_equal(0.0)  # a slow dip: no splash
	assert_float(Water.splash_power(900.0, 16.0)).is_greater(Water.splash_power(300.0, 16.0))


func test_skim_only_just_above_the_surface() -> void:
	assert_bool(Water.skims(480.0, 500.0, 50.0)).is_true()
	assert_bool(Water.skims(500.0, 500.0, 50.0)).is_true()
	assert_bool(Water.skims(440.0, 500.0, 50.0)).is_false()  # higher up
	assert_bool(Water.skims(520.0, 500.0, 50.0)).is_false()  # in the water


func test_a_shot_under_the_surface_is_stopped() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tests/scenes/test_area.tscn")
	var bullets: Bullets = runner.find_child("Bullets")
	var room: Area = bullets._room
	var at: Vector2 = Vector2(-1, -1)  # a clear column of air
	for y: int in range(100, int(room.size.y) - 100, 20):
		for x: int in range(100, int(room.size.x) - 100, 20):
			var clear: bool = true
			for dy: int in range(-40, 41, 4):
				if room.solids.has_point_fast(Vector2(x, y + dy)):
					clear = false
					break
			if clear:
				at = Vector2(x, y)
				break
		if at.x >= 0.0:
			break
	assert_float(at.x).is_greater_equal(0.0)
	var w: Water = Water.new()
	w.idle_wave = 0.0
	w.right = room.size.x
	w.surface_y = at.y
	room.add_child(w)
	assert_object(room.water_at(at.x)).is_same(w)
	var shot: ProjectileDef = ProjectileDef.new()
	shot.life = 5.0
	bullets.clear()
	bullets.add(shot, at - Vector2(0, 30), Vector2(0, 300))  # above, heading down
	bullets.add(shot, at - Vector2(0, 30), Vector2(300, 0))  # above, flying level
	bullets._step(0.05)
	assert_int(bullets.count()).is_equal(2)  # not there yet
	bullets._step(0.1)
	assert_int(bullets.count()).is_equal(1)  # through the surface: stopped
	assert_float(bullets._vel[0].y).is_equal(0.0)


func test_a_shard_sinks_and_fades_and_a_spark_ends() -> void:
	var w: Water = Water.new()
	w.idle_wave = 0.0
	w.right = 400.0
	w.surface_y = 100.0
	add_child(w)
	var waters: Array[Water] = [w]
	var shard: EffectLayer = EffectLayer.new()
	shard.particle = EffectLayer.Particle.SHARD
	shard.collide = true
	var q: Dictionary = { "p": Vector2(50, 90), "v": Vector2(40, 400), "life": 2.0, "max": 2.0, "rest": false,
		"r": 3.0, "grow": 0.0, "spin": 4.0, "rot": 0.0, "hits": 0 }
	var landed: Array[Dictionary] = []
	Fx.step_particle(q, shard, 0.05, 0.0, null, landed, {}, waters)
	assert_bool(q.has("sink_age")).is_true()
	assert_int(landed.size()).is_equal(1)
	assert_object(landed[0].water).is_same(w)
	assert_float((landed[0].at as Vector2).y).is_equal_approx(100.0, EPS)  # on the surface
	assert_float((q.v as Vector2).length()).is_less(100.0)  # slowed going in
	var t: float = 0.0
	while q.life > 0.0:
		Fx.step_particle(q, shard, 0.05, 0.0, null, landed, {}, waters)
		t += 0.05
	assert_float((q.p as Vector2).y).is_greater(120.0)  # ended below the surface
	assert_float(Fx.settle_look(q.sink_age, Fx.SINK_HOLD).y).is_equal(0.0)  # faded out
	assert_float(Fx.settle_look(q.sink_age, Fx.SINK_HOLD).x).is_equal(1.0)  # as ink
	assert_int(landed.size()).is_equal(1)  # only the one splash
	var spark: EffectLayer = EffectLayer.new()
	spark.particle = EffectLayer.Particle.STREAK
	spark.collide = true
	var s: Dictionary = { "p": Vector2(60, 95), "v": Vector2(0, 300), "life": 1.0, "max": 1.0, "rest": false,
		"r": 2.0, "grow": 0.0, "spin": 0.0, "rot": 0.0, "hits": 0 }
	Fx.step_particle(s, spark, 0.05, 0.0, null, landed, {}, waters)
	assert_float(s.life).is_less_equal(0.0)  # hissed out
	assert_int(landed.size()).is_equal(2)
	w.queue_free()
