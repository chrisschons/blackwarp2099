extends GdUnitTestSuite
## plans/complete/water.md SW1: the spring surface (SpringRow) and the Water piece's height lookups.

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
	w.feel = _full()
	w.springs.resize(Water.columns_for(width, 8.0))
	return w


## A feel that pushes at full strength with no limits (the pushes' own maths).
func _full() -> WaterFeelDef:
	var fe: WaterFeelDef = WaterFeelDef.new()
	fe.interaction = 1.0
	fe.max_height = 0.0
	fe.max_speed = 0.0
	return fe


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


## (A clear column of air in the test area with water put in at its middle.)
func _wet_area(runner: GdUnitSceneRunner) -> Array:
	var bullets: Bullets = runner.find_child("Bullets")
	var room: Area = bullets._room
	var at: Vector2 = Vector2(-1, -1)
	for y: int in range(100, int(room.size.y) - 100, 20):
		for x: int in range(200, int(room.size.x) - 200, 20):
			var clear: bool = true
			for dy: int in range(-60, 261, 4):
				for dx: int in [-120, 0, 120]:
					if room.solids.has_point_fast(Vector2(x + dx, y + dy)):
						clear = false
				if not clear:
					break
			if clear:
				at = Vector2(x, y)
				break
		if at.x >= 0.0:
			break
	var w: Water = Water.new()
	w.idle_wave = 0.0
	w.right = room.size.x
	w.surface_y = at.y
	room.add_child(w)
	return [bullets, room, at, w]


func test_shots_go_on_under_water_slowed() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tests/scenes/test_area.tscn")
	var got: Array = _wet_area(runner)
	var bullets: Bullets = got[0]
	var room: Area = got[1]
	var at: Vector2 = got[2]
	assert_float(at.x).is_greater_equal(0.0)
	assert_object(room.water_at(at.x)).is_same(got[3])
	var shot: ProjectileDef = ProjectileDef.new()
	shot.life = 5.0
	bullets.clear()
	bullets.add(shot, at - Vector2(0, 20), Vector2(0, 400))  # from the air, heading down
	bullets.add(shot, at + Vector2(0, 40), Vector2(400, 0))  # fired under water
	for k: int in 4:
		bullets._step(0.05)
	assert_int(bullets.count()).is_equal(2)  # both still going
	for k: int in bullets.count():
		assert_float(bullets._wet[k]).is_greater_equal(0.0)
		assert_float(bullets._vel[k].length()).is_less(400.0)  # slowed
	for k: int in 60:  # in the end they're spent, with no blast
		bullets._step(0.05)
	assert_int(bullets.count()).is_equal(0)


func test_a_bomb_sinks_and_never_blows_without_a_hit() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tests/scenes/test_area.tscn")
	var got: Array = _wet_area(runner)
	var bullets: Bullets = got[0]
	var at: Vector2 = got[2]
	var w: Water = got[3]
	var bomb: WeaponDef = load("res://content/weapons/bomb.tres")
	bullets.clear()
	bullets.add(bomb.on_fire[0], at - Vector2(0, 10), Vector2(200, 300), bomb.full_charge)
	for k: int in 20:  # 1 s
		bullets._step(0.05)
	assert_int(bullets.count()).is_equal(1)  # one bomb: not blown (no bomblets)
	assert_float(bullets._vel[0].y).is_equal_approx(w.sink_speed, 15.0)  # sinking at the water's pace
	assert_float(absf(bullets._vel[0].x)).is_less(60.0)
	bullets._life[0] = 0.001
	bullets._step(0.05)
	assert_int(bullets.count()).is_equal(1)  # its life running out doesn't blow it under water
	bullets._pos[0] = Vector2(at.x, at.y + 100000.0)  # gone below the view
	bullets._step(0.05)
	assert_int(bullets.count()).is_equal(0)  # just gone: no blast, no bomblets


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


# ---- SW3: being in the water ----

func test_in_water_top_speed_is_drag_of_normal() -> void:
	var normal: Vector2 = Vector2(380.0, 0.0)
	var t: Vector2 = Water.water_target(normal, 1.0, 0.55, 0.0)
	assert_float(t.x).is_equal_approx(380.0 * 0.55, EPS)
	assert_float(Water.water_target(normal, 1.0, 0.55, 70.0).x).is_equal_approx(380.0 * 0.55, EPS)
	assert_float(Water.water_boost(1.5, 0.4, 1.0)).is_equal_approx(1.2, EPS)  # boost damped
	assert_float(Water.water_boost(1.5, 0.4, 0.0)).is_equal_approx(1.5, EPS)


func test_above_the_blend_zone_is_normal() -> void:
	assert_float(Water.submerged(500.0 - 12.0, 500.0, 24.0)).is_equal(0.0)  # the zone's top
	assert_float(Water.submerged(300.0, 500.0, 24.0)).is_equal(0.0)
	assert_float(Water.submerged(600.0, 500.0, 24.0)).is_equal(1.0)
	var normal: Vector2 = Vector2(200.0, -100.0)
	assert_vector(Water.water_target(normal, 0.0, 0.55, 70.0)).is_equal(normal)


func test_at_rest_under_water_it_drifts_up() -> void:
	var t: Vector2 = Water.water_target(Vector2.ZERO, 1.0, 0.55, 70.0)
	assert_float(t.y).is_equal_approx(-70.0, EPS)
	assert_float(t.x).is_equal(0.0)


func test_the_surface_blend_is_smooth() -> void:
	assert_float(Water.submerged(500.0, 500.0, 24.0)).is_equal_approx(0.5, EPS)  # halfway: at the surface
	assert_float(Water.submerged(506.0, 500.0, 24.0)).is_equal_approx(0.75, EPS)
	var t: Vector2 = Water.water_target(Vector2(400.0, 0.0), 0.5, 0.5, 60.0)
	assert_float(t.x).is_equal_approx(300.0, EPS)  # halfway between 400 and 200
	assert_float(t.y).is_equal_approx(-30.0, EPS)
	var last: float = 0.0
	for i: int in 49:  # no jumps through the zone
		var k: float = Water.submerged(488.0 + i * 0.5, 500.0, 24.0)
		assert_float(k - last).is_less_equal(0.03)
		last = k


func test_muffle_cutoff_opens_and_closes() -> void:
	assert_float(Sfx.muffle_cutoff(0.0)).is_equal_approx(20000.0, 0.01)
	assert_float(Sfx.muffle_cutoff(1.0)).is_equal_approx(Sfx.MUFFLE_HZ, 0.01)
	assert_float(Sfx.muffle_cutoff(0.5)).is_less(20000.0)


func test_a_bubble_pops_at_the_surface() -> void:
	var w: Water = Water.new()
	w.idle_wave = 0.0
	w.right = 400.0
	w.surface_y = 100.0
	add_child(w)
	var waters: Array[Water] = [w]
	var L: EffectLayer = EffectLayer.new()
	L.in_water = true
	L.gravity = -200.0
	var q: Dictionary = { "p": Vector2(50, 140), "v": Vector2(0, -60), "life": 5.0, "max": 5.0, "rest": false,
		"r": 2.0, "grow": 0.0, "spin": 0.0, "rot": 0.0, "hits": 0 }
	var landed: Array[Dictionary] = []
	Fx.step_particle(q, L, 0.05, 0.0, null, landed, {}, waters)
	assert_float(q.life).is_greater(0.0)  # still under
	for i: int in 100:
		if q.life <= 0.0:
			break
		Fx.step_particle(q, L, 0.05, 0.0, null, landed, {}, waters)
	assert_float(q.life).is_less_equal(0.0)
	assert_int(landed.size()).is_equal(1)
	assert_object(landed[0].pop).is_same(w)
	assert_float((landed[0].at as Vector2).y).is_equal_approx(100.0, EPS)
	w.queue_free()


# ---- SW4: life on the water ----

func test_a_floater_rides_the_surface_and_its_slope() -> void:
	var w: Water = _water(400.0)
	w.surface_y = 100.0
	var flat: Vector2 = Floater.pose(w, 200.0, 24.0, 4.0)
	assert_float(flat.x).is_equal_approx(104.0, EPS)  # on the surface, its draft under
	assert_float(flat.y).is_equal_approx(0.0, EPS)
	for i: int in w.columns():  # a slope: 1 px down for every column (8 px) to the right
		w.springs.h[i] = float(i)
	var on: Vector2 = Floater.pose(w, 200.0, 24.0, 4.0)
	assert_float(on.x).is_equal_approx(w.surface_at(200.0) + 4.0, EPS)
	assert_float(on.y).is_equal_approx(atan(1.0 / 8.0), 0.001)  # tilted down to the right
	for i: int in w.columns():  # a bump: up, so it rides higher
		w.springs.h[i] = -10.0
	assert_float(Floater.pose(w, 200.0, 24.0, 4.0).x).is_equal_approx(94.0, EPS)


func test_chop_follows_the_wind_and_its_gusts() -> void:
	assert_float(Water.chop_amount(0.0, 0.3)).is_equal(0.0)  # no wind: still
	assert_float(Water.chop_amount(90.0, 4.0)).is_equal_approx(3.6, EPS)
	var steady: float = 0.0
	var gusty: float = 0.0
	for i: int in 200:
		var p: Vector2 = Vector2(i * 37.0, 800.0)
		steady = maxf(steady, Water.chop_amount(Area.wind_at(p, 3.0, 0.0, 45.0, 0.0, 500.0, 240.0).length(), 0.3))
		gusty = maxf(gusty, Water.chop_amount(Area.wind_at(p, 3.0, 0.0, 45.0, 1.0, 500.0, 240.0).length(), 0.3))
	assert_float(gusty).is_greater(steady * 1.3)  # strong gusts: bigger chop somewhere



# ---- SW5: calmer, subtler water ----

func _pond(feel_path: String = "res://content/water/calm.tres") -> Water:
	var w: Water = Water.new()
	w.idle_wave = 0.0
	w.right = 800.0
	w.surface_y = 100.0
	w.feel = load(feel_path)
	add_child(w)
	w.set_physics_process(false)  # (the tests step it)
	w.set_process(false)
	return w


func _boat(w: Water, x: float) -> Floater:
	var f: Floater = Floater.new()
	f.width = 60.0
	f.draft = 4.0
	add_child(f)
	f.set_physics_process(false)
	f.global_position = Vector2(x, Floater.pose(w, x, 30.0, 4.0).x)
	f.ride_on(w)
	return f


func test_a_kicked_floater_settles_instead_of_running_away() -> void:
	var w: Water = _pond("res://content/water/goo.tres")  # (the worst case: the jelly)
	var f: Floater = _boat(w, 400.0)
	f.kick(Vector2(0.0, -250.0))
	var peaks: Array[float] = []
	var last: float = 0.0
	var rising: bool = true
	for i: int in 360:  # 6 s, the water stepping too
		w.springs.step()
		f.step(1.0 / 60.0)
		var off: float = absf(f.global_position.y - f._ride)  # its bob on the surface it rides
		if off < last and rising:
			peaks.append(last)
		rising = off >= last
		last = off
	for k: int in range(1, peaks.size()):
		assert_float(peaks[k]).is_less(peaks[k - 1])  # each bob smaller than the last
	assert_float(absf(f.global_position.y - Floater.pose(w, f.global_position.x, 30.0, 4.0).x)).is_less(1.0)  # back at rest
	w.queue_free()
	f.queue_free()


func test_a_floater_never_pushes_the_water_itself() -> void:
	var w: Water = _pond()
	var f: Floater = _boat(w, 400.0)
	var rest: Vector2 = f.global_position
	for i: int in 300:  # on still water it stays put
		f.step(1.0 / 60.0)
	assert_float(f.global_position.distance_to(rest)).is_less(0.01)
	f.global_position.y -= 20.0  # dropped from above: it bobs, the water stays still
	for i: int in 300:
		f.step(1.0 / 60.0)
	assert_float(w.springs.energy()).is_equal(0.0)
	f.kick(Vector2(0.0, 5000.0))  # however hard it's hit, it stays within its cap
	w.springs.settle()
	for i: int in 120:
		f.step(1.0 / 60.0)
		assert_float(absf(f.global_position.y - f._ride)).is_less_equal(f.max_bob + 0.001)
		assert_float(absf(f.vel.y)).is_less_equal(f.max_bob_speed + 0.001)
	w.queue_free()
	f.queue_free()


func test_calm_water_settles_within_two_seconds_of_a_poke() -> void:
	var w: Water = _pond()
	w.disturb(400.0, 24.0, 12.0)
	assert_bool(w.springs.is_calm(Water.CALM)).is_false()
	for i: int in 120:
		w.springs.step()
	assert_bool(w.springs.is_calm(Water.CALM)).is_true()
	w.queue_free()


func test_interaction_scales_every_push() -> void:
	var w: Water = _water(400.0)
	w.feel.interaction = 0.0
	w.disturb(200.0, 64.0, 5.0)
	assert_float(w.springs.energy()).is_equal(0.0)  # 0: nothing moves it
	w.feel.interaction = 0.5
	w.disturb(200.0, 64.0, 5.0)
	assert_float(w.springs.v[25]).is_equal_approx(2.5, EPS)  # 0.5: half


func test_no_column_passes_max_height() -> void:
	var r: SpringRow = SpringRow.new(60)
	r.stiffness = 0.006
	r.damping = 0.0
	r.spread = 0.2
	r.passes = 2
	r.max_h = 12.0
	r.max_v = 3.0
	for k: int in 200:
		r.push_bump(30.0, 6.0, 50.0 if k % 2 == 0 else -50.0)
		r.push(randi() % 60, 80.0)
		r.step()
		for i: int in 60:
			assert_float(absf(r.h[i])).is_less_equal(12.0)
			assert_float(absf(r.v[i])).is_less_equal(3.0)


func test_chop_is_drawn_only() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tests/scenes/test_area.tscn")
	var got: Array = _wet_area(runner)
	var room: Area = got[1]
	var w: Water = got[3]
	w.feel = load("res://content/water/calm.tres")
	room.wind_strength = 200.0
	room.gust_strength = 0.5
	await runner.simulate_frames(30)
	assert_float(w.springs.energy()).is_equal(0.0)  # the springs never moved
	var most: float = 0.0
	var at: Vector2 = got[2]
	for i: int in 40:
		most = maxf(most, absf(w.height_at(w.local_x(at.x) + i * 10.0)))
	assert_float(most).is_greater(0.3)  # but the drawn surface ripples


func test_splashes_only_when_crossing() -> void:
	var w: Water = _pond()
	var body: Node2D = Node2D.new()
	add_child(body)
	var seen: Dictionary = {}
	body.global_position = Vector2(100.0, 300.0)  # well below the surface (100)
	for i: int in 120:  # swimming fast along the bottom (300 px/s)
		body.global_position.x += 5.0
		seen = {}
		w._watch_one(body, 16.0, 1.0 / 60.0, seen)
		w._bodies = seen
	assert_int(w.splashes).is_equal(0)
	assert_float(w.springs.energy()).is_equal(0.0)  # no wake from down there
	for i: int in 40:  # up and out through the surface
		body.global_position.y -= 8.0
		seen = {}
		w._watch_one(body, 16.0, 1.0 / 60.0, seen)
		w._bodies = seen
	assert_int(w.splashes).is_equal(1)
	for i: int in 60:  # resting on the surface while it laps up and down 3 px: no more splashes
		body.global_position.y = 100.0 + 3.0 * sin(i * 0.5)
		seen = {}
		w._watch_one(body, 16.0, 1.0 / 60.0, seen)
		w._bodies = seen
	assert_int(w.splashes).is_equal(1)
	body.queue_free()
	w.queue_free()


# ---- effect budget ----

func test_fx_budget_limits_bursts_and_refills() -> void:
	var b: FxBudget = FxBudget.new(8.0, 4.0)
	var played: int = 0
	for i: int in 50:  # a volley all at once: only the burst plays
		if b.take():
			played += 1
	assert_int(played).is_equal(4)
	b.refill(0.25)  # a quarter second: two more
	assert_bool(b.take()).is_true()
	assert_bool(b.take()).is_true()
	assert_bool(b.take()).is_false()
	b.refill(100.0)  # never past the burst
	assert_float(b.tokens).is_equal(4.0)
	assert_bool(b.take(0.5)).is_true()  # (pops cost half)
	assert_float(b.tokens).is_equal_approx(3.5, EPS)


func test_water_effects_draw_on_their_budgets() -> void:
	var w: Water = _water(400.0)
	for i: int in 100:  # a flood of drops: the waves get every push, the effects stop at the budget
		w.particle_hit(Vector2(200.0, 0.0), Vector2(0.0, 300.0))
	assert_float(w.drop_fx.tokens).is_less(1.0)
	assert_float(w.springs.v[25]).is_greater(0.0)


func test_smooth_tone_has_no_flat_bands() -> void:
	# All halftone: between band levels the halftone cell always matters.
	var n: int = 3
	for i: int in range(1, 49):
		var f: float = i / 49.0
		if fmod(f * n, 1.0) < 0.02:
			continue
		assert_float(Water.band_value(f, n, false, 0.0, false)).is_not_equal(Water.band_value(f, n, false, 0.999, false))
	assert_float(Water.band_edge(true, false)).is_equal(0.0)  # cel stays flat


func test_tone_noise_shifts_the_gradient() -> void:
	assert_float(Water.tone(0.4, 0.5, 0.3)).is_equal_approx(0.4, EPS)  # mid noise: plain gradient
	assert_float(Water.tone(0.4, 1.0, 0.3)).is_equal_approx(0.7, EPS)
	assert_float(Water.tone(0.4, 0.0, 0.3)).is_equal_approx(0.1, EPS)
	assert_float(Water.tone(0.9, 1.0, 0.3)).is_equal(1.0)  # clamped
	assert_float(Water.tone(0.4, 0.9, 0.0)).is_equal_approx(0.4, EPS)  # off


func test_depth_tone_is_halfway_at_its_center() -> void:
	for c: float in [0.2, 0.5, 0.8]:
		assert_float(Water.depth_tone(0.0, c)).is_equal_approx(1.0, EPS)
		assert_float(Water.depth_tone(c, c)).is_equal_approx(0.5, EPS)
		assert_float(Water.depth_tone(1.0, c)).is_equal_approx(0.0, EPS)
	assert_float(Water.depth_tone(0.25, 0.5)).is_equal_approx(0.75, EPS)  # 0.5: a plain line
	assert_float(Water.depth_tone(2.0, 0.5)).is_equal(0.0)  # past deep_at
