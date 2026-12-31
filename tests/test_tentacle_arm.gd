extends GdUnitTestSuite
## The live tentacle's maths (TentacleArm): the solver, the wave, the taper and the eyes' places.

const EPS: float = 0.01


func _lengths_hold(j: PackedVector2Array, link: float) -> void:
	for i: int in range(1, j.size()):
		assert_float(j[i].distance_to(j[i - 1])).is_equal_approx(link, EPS)


func test_solve_reaches_a_target_in_reach() -> void:
	var j: PackedVector2Array = TentacleArm.straight(20, 10.0)
	for _i: int in 60:
		j = TentacleArm.solve(j, Vector2(120, 60), 10.0, 2, 0.6)
	assert_vector(j[0]).is_equal_approx(Vector2.ZERO, Vector2(EPS, EPS))
	assert_float(j[20].distance_to(Vector2(120, 60))).is_less(2.0)
	_lengths_hold(j, 10.0)


func test_solve_stretches_toward_one_out_of_reach() -> void:
	var j: PackedVector2Array = TentacleArm.straight(20, 10.0)
	for _i: int in 60:
		j = TentacleArm.solve(j, Vector2(600, 100), 10.0, 2, 0.6)
	assert_float(j[20].length()).is_greater(198.0)
	_lengths_hold(j, 10.0)


func test_solve_never_bends_past_the_limit() -> void:
	var j: PackedVector2Array = TentacleArm.straight(16, 10.0)
	for goal: Vector2 in [Vector2(-80, 20), Vector2(5, 5), Vector2.ZERO, Vector2(0, -150)]:
		for _i: int in 20:
			j = TentacleArm.solve(j, goal, 10.0, 2, 0.3)
		var was: Vector2 = Vector2.RIGHT
		for i: int in range(1, j.size()):
			var d: Vector2 = (j[i] - j[i - 1]).normalized()
			assert_float(absf(was.angle_to(d))).is_less_equal(0.3 + EPS)
			was = d
		_lengths_hold(j, 10.0)


## The most two joints side by side differ in how much they turn: a kink is one that's far off the next.
func _worst_kink(j: PackedVector2Array) -> float:
	var worst: float = 0.0
	for i: int in range(2, j.size() - 1):
		var here: float = (j[i] - j[i - 1]).angle_to(j[i + 1] - j[i])
		var before: float = (j[i - 1] - j[i - 2]).angle_to(j[i] - j[i - 1])
		worst = maxf(worst, absf(here - before))
	return worst


func test_solve_irons_out_a_kink() -> void:
	var j: PackedVector2Array = TentacleArm.straight(24, 10.0)
	for i: int in range(1, j.size()):  # crumpled: every other joint knocked to the other side
		j[i] = Vector2(i * 6.0, 8.0 if i % 2 == 0 else -8.0)
	for _i: int in 30:
		j = TentacleArm.solve(j, Vector2(150, 40), 10.0, 2, 0.4)
	assert_float(_worst_kink(j)).is_less(deg_to_rad(6.0))
	assert_float(j[24].distance_to(Vector2(150, 40))).is_less(2.0)


func test_solve_never_jumps() -> void:
	var j: PackedVector2Array = TentacleArm.straight(24, 10.0)
	var goals: Array[Vector2] = [Vector2(60, 90), Vector2(-120, 30), Vector2(-90, -120), Vector2(200, -60), Vector2(20, 10)]
	for goal: Vector2 in goals:
		for _i: int in 30:
			var was: PackedVector2Array = j
			j = TentacleArm.solve(j, goal, 10.0, 2, 0.4)
			for k: int in j.size():
				assert_float(j[k].distance_to(was[k])).is_less(240.0 * TentacleArm.MOST_STEP * 1.1)


## The same arm at 60, 144 and a bumpy frame rate ends up in the same pose.
func test_the_frame_rate_does_not_change_how_it_moves() -> void:
	var ends: Array[Vector2] = []
	for rates: Array in [[1.0 / 60.0], [1.0 / 144.0], [0.009, 0.024, 0.016]]:
		var a: TentacleArm = auto_free(TentacleArm.new())
		a.def = TentacleDef.new()
		a.after = TentacleArm.After.NOBODY
		var t: float = 0.0
		var i: int = 0
		while t < 3.0:
			a.step(rates[i % rates.size()])
			t += rates[i % rates.size()]
			i += 1
		ends.append(a._shown[a._shown.size() - 1])
	assert_float(ends[0].distance_to(ends[1])).is_less(8.0)
	assert_float(ends[0].distance_to(ends[2])).is_less(8.0)


func test_wave_does_not_fold_a_tight_curl() -> void:
	var j: PackedVector2Array = TentacleArm.straight(24, 48.0)
	for _i: int in 60:
		j = TentacleArm.solve(j, Vector2(150, 200), 48.0, 2, 0.384)
	for p: int in 12:
		assert_float(_worst_kink(TentacleArm.waved(j, 52.0, 1.3, p * TAU / 12.0, 48.0))).is_less(deg_to_rad(20.0))


func test_solve_survives_joints_on_one_spot() -> void:
	var j: PackedVector2Array = PackedVector2Array()
	j.resize(12)
	j = TentacleArm.solve(j, Vector2.ZERO, 10.0, 3, 0.5)
	for p: Vector2 in j:
		assert_bool(p.is_finite()).is_true()
	_lengths_hold(j, 10.0)


func test_wave_keeps_the_root_and_the_lengths() -> void:
	var j: PackedVector2Array = TentacleArm.straight(20, 10.0)
	var w: PackedVector2Array = TentacleArm.waved(j, 12.0, 1.5, 0.7, 10.0)
	assert_vector(w[0]).is_equal(Vector2.ZERO)
	_lengths_hold(w, 10.0)
	assert_float(absf(w[10].y)).is_greater(1.0)
	assert_array(Array(TentacleArm.waved(j, 0.0, 1.5, 0.7, 10.0))).is_equal(Array(j))


func test_the_tip_wiggle_changes_direction_and_keeps_the_lengths() -> void:
	var j: PackedVector2Array = TentacleArm.straight(24, 10.0)
	var w: PackedVector2Array = TentacleArm.wiggled(j, deg_to_rad(55.0), 2.3, 0.7)
	assert_vector(w[0]).is_equal(Vector2.ZERO)
	_lengths_hold(w, 10.0)
	assert_float(_worst_kink(w)).is_less(deg_to_rad(20.0))
	var turns: int = 0
	var way: float = 0.0
	for i: int in range(13, 24):  # (the outer half)
		var turn: float = (w[i] - w[i - 1]).cross(w[i + 1] - w[i])
		if turn * way < 0.0:
			turns += 1
		way = turn
	assert_int(turns).is_greater_equal(2)
	assert_array(Array(TentacleArm.wiggled(j, 0.0, 2.3, 0.7))).is_equal(Array(j))


func test_radius_runs_from_root_to_tip() -> void:
	var d: TentacleDef = TentacleDef.new()
	assert_float(TentacleArm.radius_at(0.0, d)).is_equal_approx(d.radius_root, EPS)
	assert_float(TentacleArm.radius_at(1.0, d)).is_equal_approx(d.radius_tip, EPS)
	assert_float(TentacleArm.radius_at(0.5, d)).is_between(d.radius_tip, d.radius_root)


func test_uneven_width_swells_and_pinches() -> void:
	var d: TentacleDef = TentacleDef.new()
	var smooth: TentacleDef = TentacleDef.new()
	d.vary = 0.6
	for s: int in [1, 2, 10]:
		var turns: int = 0
		var way: float = 0.0
		for i: int in range(1, 200):
			var step: float = TentacleArm.radius_at(i / 199.0, d, s) - TentacleArm.radius_at((i - 1) / 199.0, d, s)
			if step * way < 0.0:
				turns += 1
			if step != 0.0:
				way = step
			var k: float = TentacleArm.radius_at(i / 199.0, d, s) / TentacleArm.radius_at(i / 199.0, smooth, s)
			assert_float(k).is_between(0.4 - EPS, 1.6 + EPS)
		assert_int(turns).is_greater(4)  # (a taper has none)


func test_eyes_fill_from_the_tip_and_stop_when_full() -> void:
	var taken: PackedInt32Array = PackedInt32Array()
	while true:
		var at: int = TentacleArm.free_joint(taken, 16, 4)
		if at < 0:
			break
		taken.append(at)
	assert_array(Array(taken)).is_equal([13, 9, 5])
