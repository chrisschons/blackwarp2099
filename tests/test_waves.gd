extends GdUnitTestSuite
## Wave rules: the count curve, the weighted pick, per-tear sizes (the wave's or the entry's own),
## endless vs a set duration, old wave files' field names, recycling and spot checks.


func _entry(weight: float, from: float = 0.0, until: float = 0.0) -> WaveEntry:
	var e: WaveEntry = WaveEntry.new()
	e.enemy = EnemyDef.new()
	e.weight = weight
	e.from = from
	e.until = until
	return e


func test_count_ramps_then_holds() -> void:
	assert_int(WaveDef.target_at(0.0, null, 100.0, 20)).is_equal(0)
	assert_int(WaveDef.target_at(50.0, null, 100.0, 20)).is_equal(10)
	assert_int(WaveDef.target_at(100.0, null, 100.0, 20)).is_equal(20)
	assert_int(WaveDef.target_at(500.0, null, 100.0, 20)).is_equal(20)  # holds after the build-up
	assert_int(WaveDef.target_at(5.0, null, 0.0, 20)).is_equal(20)  # no build-up: straight to the top


func test_pick_is_weighted_and_timed() -> void:
	var a: WaveEntry = _entry(1.0)
	var b: WaveEntry = _entry(3.0)
	var late: WaveEntry = _entry(1.0, 20.0)
	var mix: Array[WaveEntry] = [a, b, late, null]
	assert_object(WaveDef.pick_from(mix, 0.0, 0.1)).is_same(a)  # a is the first quarter
	assert_object(WaveDef.pick_from(mix, 0.0, 0.5)).is_same(b)
	assert_object(WaveDef.pick_from(mix, 0.0, 0.99)).is_same(b)  # late isn't in yet
	assert_object(WaveDef.pick_from(mix, 25.0, 0.99)).is_same(late)
	var none: Array[WaveEntry] = [_entry(1.0, 0.0, 10.0)]
	assert_object(WaveDef.pick_from(none, 10.0, 0.5)).is_null()  # until is exclusive


func test_per_tear_uses_the_entry_when_it_sets_its_own() -> void:
	var e: WaveEntry = _entry(1.0)
	assert_vector(WaveDef.per_tear_for(e, 1, 3)).is_equal(Vector2i(1, 3))
	e.own_per_tear = true
	e.per_tear_min = 8
	e.per_tear_max = 12
	assert_vector(WaveDef.per_tear_for(e, 1, 3)).is_equal(Vector2i(8, 12))
	e.per_tear_max = 2  # max below min: lifted to min
	assert_vector(WaveDef.per_tear_for(e, 1, 3)).is_equal(Vector2i(8, 8))
	assert_vector(WaveDef.per_tear_for(null, 0, 3)).is_equal(Vector2i(1, 3))  # never fewer than one


func test_endless_has_no_length() -> void:
	var w: WaveDef = WaveDef.new()
	assert_bool(w.endless).is_true()
	assert_float(w.length()).is_equal(0.0)
	w.endless = false
	w.duration = 90.0
	assert_float(w.length()).is_equal(90.0)


func test_old_field_names_load() -> void:
	var w: WaveDef = WaveDef.new()
	w.set(&"length", 100.0)
	w.set(&"quiet", 30.0)
	w.set(&"ramp_time", 90.0)
	w.set(&"alive_max", 122)
	w.set(&"gap_min", 0.2)
	w.set(&"gap_max", 0.7)
	w.set(&"group_min", 2)
	w.set(&"group_max", 12)
	assert_bool(w.endless).is_false()
	assert_float(w.duration).is_equal(100.0)
	assert_float(w.start_delay).is_equal(30.0)
	assert_float(w.build_up_time).is_equal(90.0)
	assert_int(w.count_max).is_equal(122)
	assert_float(w.tear_gap_min).is_equal(0.2)
	assert_float(w.tear_gap_max).is_equal(0.7)
	assert_int(w.per_tear_min).is_equal(2)
	assert_int(w.per_tear_max).is_equal(12)
	var e: WaveDef = WaveDef.new()
	e.set(&"length", 0.0)  # the old "0: endless"
	assert_bool(e.endless).is_true()


func test_starter_wave_reads_its_settings() -> void:
	var w: WaveDef = load("res://content/waves/starter.tres") as WaveDef
	assert_object(w).is_not_null()
	assert_bool(w.endless).is_false()
	assert_float(w.duration).is_equal(100.0)
	assert_float(w.start_delay).is_equal(30.0)
	assert_int(w.count_max).is_equal(122)
	assert_int(w.per_tear_max).is_equal(12)
	assert_object(w.count_curve).is_not_null()
	assert_str(w.summary()).contains("Spawns for 100 s")


func test_summary_says_when_the_count_tops_out() -> void:
	var w: WaveDef = WaveDef.new()
	w.build_up_time = 100.0
	w.count_max = 20
	w.endless = false
	w.duration = 50.0
	assert_str(w.summary()).contains("ends before the count tops out (10 of 20)")
	w.duration = 130.0
	assert_str(w.summary()).contains("at the top for the last 30 s")
	w.endless = true
	assert_str(w.summary()).contains("Endless")


func test_recycle_rule() -> void:
	assert_bool(WaveSpawner.should_recycle(6.0, 1000.0, 5.0, 900.0)).is_true()
	assert_bool(WaveSpawner.should_recycle(4.0, 1000.0, 5.0, 900.0)).is_false()  # not away long enough
	assert_bool(WaveSpawner.should_recycle(6.0, 800.0, 5.0, 900.0)).is_false()  # still near
	assert_bool(WaveSpawner.should_recycle(60.0, 9000.0, 0.0, 900.0)).is_false()  # off


func test_spot_rule() -> void:
	var view: Rect2 = Rect2(0, 0, 1280, 720)
	var room: Rect2 = Rect2(-2000, -2000, 6000, 6000)
	var player: Vector2 = Vector2(640, 360)
	assert_bool(WaveSpawner.spot_ok(Vector2(640, 360), 10.0, view, 80.0, room, player, 420.0)).is_false()  # on screen
	assert_bool(WaveSpawner.spot_ok(Vector2(-200, 360), 10.0, view, 80.0, room, player, 420.0)).is_true()
	assert_bool(WaveSpawner.spot_ok(Vector2(-200, 360), 10.0, view, 80.0, room, player, 2000.0)).is_false()  # too near
