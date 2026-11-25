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
