extends GdUnitTestSuite
## The Workshop bench's numbers (WS2): DPS now and overall, time to kill a row, procs.


func test_dps_now_uses_the_last_window() -> void:
	var s: BenchStats = BenchStats.new(0.0)
	s.hit(0.5, 30.0)
	s.hit(9.0, 6.0)
	s.hit(9.5, 6.0)
	assert_float(s.dps_now(10.0)).is_equal_approx(12.0 / BenchStats.WINDOW, 0.001)  # the 0.5 hit fell out
	assert_float(s.dps_all(10.0)).is_equal_approx(4.2, 0.001)


func test_dps_now_early_divides_by_time_so_far() -> void:
	var s: BenchStats = BenchStats.new(1.0)
	s.hit(1.5, 10.0)
	assert_float(s.dps_now(2.0)).is_equal_approx(10.0, 0.001)


func test_rounds_and_ttk() -> void:
	var s: BenchStats = BenchStats.new()
	s.end_round(1.0)  # no round running: ignored
	s.start_round(1.0)
	assert_bool(s.in_round()).is_true()
	s.end_round(3.0)
	s.start_round(4.0)
	s.end_round(8.0)
	assert_int(s.rounds.size()).is_equal(2)
	assert_float(s.ttk_avg()).is_equal_approx(3.0, 0.001)
	assert_float(float(s.summary(8.0).ttk)).is_equal_approx(4.0, 0.001)


func test_procs_count_relic_hits() -> void:
	var s: BenchStats = BenchStats.new()
	s.hit(0.1, 5.0, &"spark")
	s.hit(0.2, 5.0, &"spark")
	s.hit(0.3, 5.0)
	assert_dict(s.procs).is_equal({ &"spark": 2 })
	assert_float(s.damage).is_equal(15.0)
